"""Helpers for the Live QA steps that are judged from a bounce (docs/QA_PROTOCOL.md).

  python tools/qa_live.py make-inputs [--sr 48000] -> qa/inputs/qa_user_ir.wav (step 8), qa/inputs/sine_220.wav (step 7)
  python tools/qa_live.py latency WET.wav [--ir ID] [--dry DRY.wav]               (step 9)
  python tools/qa_live.py clicks BOUNCE.wav [--ref REF.wav]                       (step 7)

Step 8: load qa_user_ir.wav as the User IR. It is a 1.2 s mono IR that no library IR resembles, so after
reopening the Set the status line must read "User: qa_user_ir.wav" and its RT60 must match the value this
command prints.

Step 9: on an audio track put qa/inputs/impulse.wav (impulse at 0.100 s), Echolivity with Mix 100 %,
Engine = IR, Pre-Dly 0, and export the track. Without --dry the impulse time is taken as 0.100 s.
The first arrival in the bounce must sit where the IR has it (the IR's own onset after the impulse),
not about 21 ms later. Default IR: SYN_K10Spec_2S, which is what the device loads when the
third-party Fisher K-10 IR is not installed.

Step 7: record sweeps of every dial, Engine Mode and IR menu on a steady input (qa/inputs/sine_220.wav,
30 s of 220 Hz at -12 dBFS),
export, and run `clicks`. It flags samples whose second difference stands out from the local level of
the signal. With --ref (the same automation on the reference engine or a known-good bounce) it reports
only events that the reference does not have.
"""
import argparse, os, sys
import numpy as np
import soundfile as sf

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
from reference.irlib import load  # noqa

IMPULSE_T = 0.100


def onset(x, sr, rel_db=-40.0):
    """First sample whose magnitude exceeds rel_db below the peak, refined to the local maximum within 0.5 ms."""
    a = np.abs(x if x.ndim == 1 else x.max(axis=1))
    thr = a.max() * 10 ** (rel_db / 20)
    i = int(np.argmax(a > thr))
    w = a[i:i + max(1, int(0.0005 * sr))]
    return i + int(np.argmax(w))


def cmd_make_inputs(a):
    sr = a.sr
    n = int(1.2 * sr)
    rng = np.random.default_rng(20261204)
    t = np.arange(n) / sr
    rt60 = 0.9
    ir = rng.standard_normal(n) * np.exp(-6.9078 * t / rt60)      # -60 dB at rt60
    ir[:int(0.012 * sr)] = 0                                         # 12 ms pre-gap: easy to see
    ir = ir / np.max(np.abs(ir)) * 0.9
    d = os.path.join(ROOT, "qa", "inputs"); os.makedirs(d, exist_ok=True)
    p = os.path.join(d, "qa_user_ir.wav")
    sf.write(p, ir.astype(np.float32), sr, subtype="FLOAT")
    print(f"wrote {p}: 1 ch, {sr} Hz, {n / sr:.2f} s, designed RT60 {rt60:.2f} s, onset 12 ms")
    t = np.arange(30 * sr) / sr
    sine = 10 ** (-12 / 20) * np.sin(2 * np.pi * 220 * t)
    sine[:int(0.01 * sr)] *= np.linspace(0, 1, int(0.01 * sr))          # 10 ms fades: no click of its own
    sine[-int(0.01 * sr):] *= np.linspace(1, 0, int(0.01 * sr))
    p = os.path.join(d, "sine_220.wav")
    sf.write(p, np.stack([sine, sine], 1).astype(np.float32), sr, subtype="FLOAT")
    print(f"wrote {p}: 2 ch, {sr} Hz, 30 s, 220 Hz at -12 dBFS")


def cmd_latency(a):
    wet, sr = sf.read(a.wet, always_2d=True)
    t_imp = IMPULSE_T
    if a.dry:
        dry, sr2 = sf.read(a.dry, always_2d=True)
        assert sr2 == sr, "dry and wet sample rates differ"
        t_imp = onset(dry, sr) / sr
    ir, isr = load(a.ir)
    ir_onset = onset(ir, isr) / isr
    got = onset(wet[int(t_imp * sr) - int(0.002 * sr):], sr) / sr - 0.002
    err_ms = (got - ir_onset) * 1000
    ok = abs(err_ms) <= 1.0
    print(f"impulse at {t_imp * 1000:.2f} ms; IR '{a.ir}' onset {ir_onset * 1000:.2f} ms; "
          f"bounce first arrival {got * 1000:.2f} ms after the impulse -> {err_ms:+.2f} ms "
          f"({'PASS' if ok else 'FAIL'}: within 1 ms; ~21 ms late would mean a latency bug)")
    return 0 if ok else 1


def events(x, sr, k):
    """Indices where the 2nd difference exceeds k x its local RMS (10 ms window), merged within 5 ms."""
    m = x.mean(axis=1) if x.ndim > 1 else x
    d2 = np.abs(np.diff(m, 2))
    w = max(8, int(0.010 * sr))
    loc = np.sqrt(np.convolve(d2 ** 2, np.ones(w) / w, mode="same")) + 1e-9
    floor = np.sqrt(np.mean(d2 ** 2)) * 0.05 + 1e-9
    hit = np.nonzero(d2 > k * np.maximum(loc, floor))[0]
    out, last = [], -10 ** 9
    for i in hit:
        if i - last > int(0.005 * sr):
            out.append(i)
        last = i
    return np.array(out, dtype=int)


def cmd_clicks(a):
    x, sr = sf.read(a.bounce, always_2d=True)
    ev = events(x, sr, a.k)
    if a.ref:
        r, sr2 = sf.read(a.ref, always_2d=True)
        assert sr2 == sr
        rev = events(r, sr, a.k)
        tol = int(0.005 * sr)
        ev = np.array([i for i in ev if not np.any(np.abs(rev - i) <= tol)], dtype=int)
    print(f"{len(ev)} click candidate(s){' not in the reference' if a.ref else ''} (threshold {a.k} x local level)")
    for i in ev[:50]:
        print(f"  {i / sr:9.4f} s")
    return 0 if len(ev) == 0 else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest="cmd", required=True)
    p = sp.add_parser("make-inputs"); p.add_argument("--sr", type=int, default=48000)
    p = sp.add_parser("latency"); p.add_argument("wet"); p.add_argument("--dry"); p.add_argument("--ir", default="SYN_K10Spec_2S")
    p = sp.add_parser("clicks"); p.add_argument("bounce"); p.add_argument("--ref"); p.add_argument("--k", type=float, default=12.0)
    a = ap.parse_args()
    return {"make-inputs": cmd_make_inputs, "latency": cmd_latency, "clicks": cmd_clicks}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
