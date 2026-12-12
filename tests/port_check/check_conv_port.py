"""Port check for the Max convolution path (no Max needed):

1. Runs device/code/ech_ir_loader.js under Node (mocked Max API) and compares its
   conditioned IR (head taps + mid/tail partition spectra) with reference prepare_ir().
2. Runs the actual device/gen/ech_conv.genexpr, translated line by line to Python
   (genexpr_py), fed with the js-built H buffer, and compares it with direct
   convolution at zero latency.

This verifies the algorithms and data layout of the Max port. It does NOT prove
the GenExpr compiles in Max or what it costs there - that stays open until run in Live.
"""
import json, math, os, subprocess, sys, tempfile
import numpy as np
import soundfile as sf
from scipy.signal import fftconvolve

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, ROOT)
from reference.engine import prepare_ir  # noqa


def run_js(ir, irsr, hostsr, decay, damping):
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, "ir.f32"); o = os.path.join(d, "out.json")
        ir.astype(np.float32).tofile(p)
        subprocess.run(["node", os.path.join(HERE, "js_harness.js"), p, str(ir.shape[1]), str(irsr),
                        str(hostsr), str(decay), str(damping), o], check=True)
        return json.load(open(o))


def slot(H, rate):
    """Header written by ech_ir_loader.js: [0] version, [1] slots, slot s at 2+6s: rate, base, B, K1, K2."""
    h = np.asarray(H[0])
    assert int(h[0]) == 2, "H layout version"
    for s in range(int(h[1])):
        r, base, B, K1, K2 = h[2 + 6 * s: 7 + 6 * s]
        if r == rate:
            return int(base), int(B), int(K1), int(K2)
    raise KeyError(rate)


def layout(B):
    """Offsets inside one slot (see ech_conv.genexpr)."""
    F, BM, T0 = 128, 64, 4 * B
    KM = (T0 - F) // BM
    return F, BM, T0, KM, F + KM * (BM + 1) * 2


def rebuild_ir(H, rate):
    """Inverse of what the loader wrote for this rate: head taps + mid, tail and far partitions."""
    base, B, K1, K2 = slot(H, rate)
    F, BM, T0, KM, offT = layout(B)
    B2 = 8 * B
    offF = offT + K1 * (B + 1) * 2
    out = []
    for ch in range(2):
        h = np.asarray(H[ch])[base:]
        seg = [h[:F]]
        for k in range(KM):
            X = h[F + k * (BM + 1) * 2:F + (k + 1) * (BM + 1) * 2]
            seg.append(np.fft.irfft(X[0::2] + 1j * X[1::2], 2 * BM)[:BM])
        for k in range(K1):
            X = h[offT + k * (B + 1) * 2:offT + (k + 1) * (B + 1) * 2]
            seg.append(np.fft.irfft(X[0::2] + 1j * X[1::2], 2 * B)[:B])
        for k in range(K2):
            X = h[offF + k * (B2 + 1) * 2:offF + (k + 1) * (B2 + 1) * 2]
            seg.append(np.fft.irfft(X[0::2] + 1j * X[1::2], 2 * B2)[:B2])
        out.append(np.concatenate(seg))
    return np.stack(out, 1)


def run_gen_conv(H, nparts, x, sr, switch=None):
    """The actual ech_conv.genexpr, translated line by line (genexpr_py).
    switch: (sample, new input gain) to cut the input to silence mid-stream (Model mode)."""
    sys.path.insert(0, HERE)
    from genexpr_py import load
    Conv, _, _ = load(os.path.join(ROOT, "device/gen/ech_conv.genexpr"), "Conv")
    g = Conv(sr, np.random.default_rng(0))
    g.H.a = np.stack([np.asarray(H[0], float), np.asarray(H[1], float)], 1)
    g.nparts = float(nparts)
    out = np.zeros((len(x), 2))
    g.max_zrun = 0.0
    for n, v in enumerate(x):
        out[n] = g.tick(v)[:2]
        g.max_zrun = max(g.max_zrun, g.zrun)
    return out, g


def main():
    res = {}
    ok = True
    ir_full, irsr = sf.read(os.path.join(ROOT, "ir", "originals", "synthetic", "SYN_ShortTank3S_B.wav"), always_2d=True)
    mono_full, msr = sf.read(os.path.join(ROOT, "ir", "originals", "synthetic", "SYN_SplashTank1S_D.wav"), always_2d=True)
    # (IR, seconds, host rate the loader is told, rate the convolver runs at, decay, damping)
    cases = [("short", 0.5, 48000, 48000, 8.0, 0.0), ("short", 0.5, 44100, 44100, 1.0, 0.6),
             ("short", 0.5, 96000, 96000, 2.0, 0.3),
             ("short", 0.02, 48000, 48000, 2.0, 0.3),       # 20 ms IR: shorter than the tail offset, head + mid only
             ("short", 0.6, 48000, 48000, 8.0, 0.0),        # 0.6 s: reaches the FAR stage (from 16384 samples)
             ("mono", 0.6, 48000, 48000, 2.0, 0.8),         # mono IR at its native rate (Splash, 1 channel)
             ("short", 0.6, 44100, 96000, 8.0, 0.0)]        # loader told 44.1 kHz, convolver at 96 kHz: export at another rate
    for irname, secs, hostsr, runsr, decay, damping in cases:
        src, ssr = (ir_full, irsr) if irname == "short" else (mono_full, msr)
        ir = src[: int(secs * ssr)]                # keep the Python transliteration quick
        js = run_js(ir, ssr, hostsr, decay, damping)
        msgs = {m[1]: m[2] for m in js["outs"] if m[0] == 0}
        H = [np.array(js["H"][0]), np.array(js["H"][1])]
        base, B, K1, K2 = slot(H, runsr)
        ref, _ = prepare_ir(ir, ssr, runsr, decay, damping)
        if ref.shape[1] == 1:
            ref = np.repeat(ref, 2, 1)
        rec = rebuild_ir(H, runsr)
        n = min(len(rec), len(ref))
        err_ir = float(np.max(np.abs(rec[:n] - ref[:n])) / np.max(np.abs(ref)))
        covered = len(rec) >= len(ref) and float(np.max(np.abs(rec[n:]), initial=0)) < 1e-12 * float(np.max(np.abs(ref)))
        rng = np.random.default_rng(0)
        idle_after = (max(K2, 0) + 6) * 8 * B + 4 * B + 256     # ech_conv.genexpr: busy while zrun < this
        burst = len(ref) // 2 + 4 * B
        # noise, silence long enough to go idle, noise again: the tail must ring out exactly,
        # the convolver must go idle, and it must resume exactly from the all-zero state
        x = np.concatenate([rng.standard_normal(burst) * 0.1, np.zeros(idle_after + 3 * B),
                            rng.standard_normal(burst) * 0.1, np.zeros(len(ref) + 8 * 8 * B)])
        y, g = run_gen_conv(H, msgs["nparts"], x, runsr)
        dref = np.stack([fftconvolve(x, rec[:, c])[:len(x)] for c in range(2)], 1)
        err_conv = float(np.max(np.abs(y - dref)) / np.max(np.abs(dref)))
        went_idle = bool(g.max_zrun >= idle_after)
        imp = np.zeros(len(ref) + 8 * B); imp[0] = 1.0
        yi = run_gen_conv(H, msgs["nparts"], imp, runsr)[0] if secs < 0.1 else None
        lat = int(np.argmax(np.abs(yi[:, 0])) - np.argmax(np.abs(rec[:, 0]))) if yi is not None else None
        r = {"ir": irname, "run_sr": runsr, "B": B, "K_tail": K1, "K_far": K2, "js_ms": js["ms"],
             "ir_vs_reference_max_rel_err": err_ir, "ir_fully_covered": covered,
             "gen_conv_vs_direct_max_rel_err": err_conv, "went_idle_and_resumed_exactly": went_idle,
             "impulse_peak_lag_samples": lat,
             "note": "error is against convolution with NO delay, so it also proves zero latency"}
        res[f"{irname}_{hostsr}to{runsr}Hz_{secs}s_decay{decay}_damp{damping}"] = r
        # resampler differs (Lanczos-8 in js vs polyphase in scipy) -> tolerance when resampling
        tol_ir = 1e-4 if runsr == ssr else 3e-2
        ok &= err_ir < tol_ir and covered and err_conv < 1e-9 and lat in (0, None) and went_idle in (True, None)
        print(irname, hostsr, runsr, r, flush=True)
    os.makedirs(os.path.join(ROOT, "reports"), exist_ok=True)
    json.dump({"passed": bool(ok), "results": res}, open(os.path.join(ROOT, "reports", "port_check_conv.json"), "w"), indent=2)
    print("PASS" if ok else "FAIL")
    return ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
