// ECHOLIVITY - IR conditioning + partition-spectrum builder for gen~ ech_conv.
// Mirrors reference/engine.py prepare_ir(): resample -> decay/damping envelope
// -> energy normalisation -> head FIR + mid/tail partition spectra (zero latency).
//
// [js ech_ir_loader.js ---echIR ---echH]
// inlet messages:  sr <hz>          host sample rate (dspstate~)
//                  irsr <hz>        sample rate of the loaded IR file (info~)
//                  decay <s>        damping <0..1>   (debounced recompute)
//                  load             IR buffer has been (re)filled
//                  clear            unload IR
// outlet 0: messages for gen~ (bsize, nparts, have_ir)
// outlet 1: status text for the UI

autowatch = 1;
inlets = 1;
outlets = 2;

var irName = jsarguments[1] || "echIR";
var hName = jsarguments[2] || "echH";
var SR = 48000, IRSR = 48000, DECAY = 2.5, DAMP = 0.35;
var MAX_S = 4.0, MAX_PARTS = 400;
var loaded = false;
var task = new Task(rebuild, this);
var rest = new Task(buildRest, this);      // the other sample rates, shortly after the host rate plays
var pending = null;
var cache = null, cacheKey = "";            // resampled IR per rate, reused for decay/damping edits

function sr(x) { if (x > 0 && x !== SR) { SR = x; if (RATES.indexOf(x) < 0) schedule(); } }   // standard rates already have a slot
function irsr(x) { if (x > 0) IRSR = x; }
function decay(x) { DECAY = x; schedule(); }
function damping(x) { DAMP = x; schedule(); }
function load() { loaded = true; cache = null; cacheKey = ""; rebuild(); }
function clear() {
	loaded = false;
	outlet(0, "nparts", -1);
	outlet(0, "have_ir", 0);
	outlet(1, "set", "no IR loaded");
}
function schedule() { if (loaded) { task.cancel(); rest.cancel(); task.schedule(250); } }

// ---------------------------------------------------------------- helpers
function fft(re, im, n, sgn) {
	var i, j = 0, m, len, half, step, k, wr, wi, ang, vr, vi, ur, ui, t;
	for (i = 0; i < n - 1; i++) {
		if (i < j) {
			t = re[i]; re[i] = re[j]; re[j] = t;
			t = im[i]; im[i] = im[j]; im[j] = t;
		}
		m = n >> 1;
		while (m >= 1 && j >= m) { j -= m; m >>= 1; }
		j += m;
	}
	for (len = 2; len <= n; len <<= 1) {
		half = len >> 1;
		ang = sgn * 2 * Math.PI / len;
		for (k = 0; k < half; k++) {
			wr = Math.cos(ang * k); wi = Math.sin(ang * k);
			for (i = 0; i < n; i += len) {
				vr = re[i + k + half] * wr - im[i + k + half] * wi;
				vi = re[i + k + half] * wi + im[i + k + half] * wr;
				ur = re[i + k]; ui = im[i + k];
				re[i + k] = ur + vr; im[i + k] = ui + vi;
				re[i + k + half] = ur - vr; im[i + k + half] = ui - vi;
			}
		}
	}
}

function zeros(n) { var a = new Array(n); for (var i = 0; i < n; i++) a[i] = 0; return a; }

function gcd(a, b) { while (b) { var t = a % b; a = b; b = t; } return a; }

// Lanczos-8 resampler. Between whole-number rates the fractional positions repeat with period
// P = outSR / gcd, so the normalised weights are built once per phase (same values as computing
// them per sample, without millions of Math.sin calls).
function lanczosResample(x, ratio, inSR, outSR) {   // ratio = outSR / inSR
	var a = 8, n = Math.floor(x.length * ratio), y = new Array(n);
	var scale = Math.min(1, ratio);             // low-pass when downsampling
	var P = (inSR && outSR && inSR === Math.floor(inSR) && outSR === Math.floor(outSR)) ?
		outSR / gcd(outSR, inSR) : 0;
	var table = null, ph, i, k, c, t, d, L, s, w;
	if (P > 0 && P <= 4096) {
		table = [];
		for (ph = 0; ph < P; ph++) {
			t = ph / ratio; c = Math.floor(t);
			var wts = new Array(2 * a), sum = 0;
			for (k = c - a + 1; k <= c + a; k++) {
				d = (t - k) * scale;
				if (d === 0) L = 1;
				else if (Math.abs(d) >= a) L = 0;
				else L = a * Math.sin(Math.PI * d) * Math.sin(Math.PI * d / a) / (Math.PI * Math.PI * d * d);
				wts[k - (c - a + 1)] = L;
			}
			table.push({ off: c, w: wts });
		}
	}
	for (i = 0; i < n; i++) {
		t = i / ratio; c = Math.floor(t); s = 0; w = 0;
		if (table) {
			var e = table[i % P], shift = c - e.off;   // same fractional phase, whole-sample shift
			for (k = 0; k < 2 * a; k++) {
				var idx = e.off + shift - a + 1 + k;
				if (idx < 0 || idx >= x.length) continue;
				s += x[idx] * e.w[k]; w += e.w[k];
			}
		} else {
			for (k = c - a + 1; k <= c + a; k++) {
				if (k < 0 || k >= x.length) continue;
				d = (t - k) * scale;
				if (d === 0) L = 1;
				else if (Math.abs(d) >= a) L = 0;
				else L = a * Math.sin(Math.PI * d) * Math.sin(Math.PI * d / a) / (Math.PI * Math.PI * d * d);
				s += x[k] * L; w += L;
			}
		}
		y[i] = w !== 0 ? s / w : 0;
	}
	return y;
}

function rt60(x, sr) {                          // Schroeder T20, as estimate_rt60()
	var n = x.length, e = new Array(n), acc = 0, i;
	for (i = n - 1; i >= 0; i--) { acc += x[i] * x[i]; e[i] = acc; }
	if (acc <= 0) return 0;
	var i5 = -1, i25 = -1;
	for (i = 0; i < n; i++) {
		var db = 10 * Math.log(e[i] / e[0] + 1e-30) / Math.LN10;
		if (i5 < 0 && db <= -5) i5 = i;
		if (i25 < 0 && db <= -25) { i25 = i; break; }
	}
	if (i5 < 0 || i25 <= i5) return n / sr;
	var sx = 0, sy = 0, sxx = 0, sxy = 0, m = i25 - i5;
	for (i = i5; i < i25; i++) {
		var tt = i / sr, yy = 10 * Math.log(e[i] / e[0] + 1e-30) / Math.LN10;
		sx += tt; sy += yy; sxx += tt * tt; sxy += tt * yy;
	}
	var slope = (m * sxy - sx * sy) / (m * sxx - sx * sx);
	return slope < 0 ? -60 / slope : 1e9;
}

function fbOnePole(x, c) {                      // zero-phase one-pole low-pass
	var n = x.length, y = new Array(n), s = 0, i;
	for (i = 0; i < n; i++) { s += c * (x[i] - s); y[i] = s; }
	s = 0;
	for (i = n - 1; i >= 0; i--) { s += c * (y[i] - s); y[i] = s; }
	return y;
}

// ---------------------------------------------------------------- main
// H buffer layout (read by ech_conv.genexpr), one SLOT per sample rate so an offline export at
// another rate finds its IR at once (no rebuild mid-render):
//   [0] version 2   [1] slot count
//   [2 + 6s ..]     slot s: rate, base, B, K1, K2, 0
//   slot data at base:
//     [0, 128)                     head FIR taps h[0..128)
//     [128, offT)                  mid: 64-sample partitions of h[128..4B), FFT 128
//     [offT, offF)                 tail: B-sample partitions of h[4B..32B), FFT 2B   (K1 <= 28)
//     [offF, offF + K2*(8B+1)*2)   far: 8B-sample partitions of h[32B..), FFT 16B
//   B = 1024 above 50 kHz, else 512. Each stage starts where its own latency ends (zero latency).
var RATES = [44100, 48000, 88200, 96000];
var HDR = 2 + 6 * 5;

function slotRates() {
	var r = RATES.slice(0);
	if (r.indexOf(SR) < 0) r.push(SR);
	r.sort(function (a, b) { return (a === SR ? -1 : 0) - (b === SR ? -1 : 0); });   // host rate first
	return r;
}

function slotLen(rate, frames) {                // samples of IR at this rate (mirrors prepare())
	var raw = Math.min(frames, Math.ceil(MAX_S * IRSR) + 8);
	var len = IRSR !== rate ? Math.floor(raw * rate / IRSR) : raw;
	return Math.min(len, Math.floor(MAX_S * rate));
}

function layoutFor(rate, n) {
	var B = rate > 50000 ? 1024 : 512, B2 = 8 * B, T0 = 4 * B, T1 = 4 * B2, F = 128, BM = 64;
	var KM = (T0 - F) / BM, offT = F + KM * (BM + 1) * 2;
	var K1 = Math.max(0, Math.min(Math.ceil((Math.min(n, T1) - T0) / B), (T1 - T0) / B));
	var K2 = n > T1 ? Math.min(Math.ceil((n - T1) / B2), MAX_PARTS) : 0;
	var offF = offT + K1 * (B + 1) * 2;
	return { B: B, B2: B2, T0: T0, T1: T1, F: F, BM: BM, KM: KM, offT: offT, K1: K1, K2: K2, offF: offF,
		size: offF + K2 * (B2 + 1) * 2 };
}

function prepare(ib, frames, chans, rate) {     // resample -> cap/fade -> decay/damping -> energy norm
	var key = rate + "/" + IRSR + "/" + frames, c, i;
	if (!cache || cacheKey !== String(frames)) { cache = {}; cacheKey = String(frames); }
	if (!cache[key]) {
		var res = [];
		for (c = 0; c < chans; c++) {
			var raw = ib.peek(c + 1, 0, frames);
			if (typeof raw === "number") raw = [raw];
			if (raw.length > MAX_S * IRSR + 8) raw = raw.slice(0, Math.ceil(MAX_S * IRSR) + 8);
			if (IRSR !== rate) raw = lanczosResample(raw, rate / IRSR, IRSR, rate);
			res.push(raw);
		}
		if (chans === 1) res.push(res[0]);
		cache[key] = res;
	}
	var ch = [cache[key][0].slice(0), cache[key][1].slice(0)];
	var n = Math.min(ch[0].length, Math.floor(MAX_S * rate));
	var fade = Math.floor(0.05 * rate);
	for (c = 0; c < 2; c++) {
		ch[c].length = n;
		if (ch[0].length >= MAX_S * rate - 1)
			for (i = 0; i < fade; i++) ch[c][n - 1 - i] *= i / fade;
	}
	var mono = new Array(n);
	for (i = 0; i < n; i++) mono[i] = 0.5 * (ch[0][i] + ch[1][i]);
	var rtIr = rt60(mono, rate);
	var extra = Math.max(0, 6.91 * (1 / DECAY - 1 / Math.max(rtIr, 1e-3)));
	var hiExtra = extra + DAMP * 6.91 / 0.6;
	var cs = 1 - Math.exp(-2 * Math.PI * 2000 / rate);
	var energy = 0;
	for (c = 0; c < 2; c++) {
		var lo = fbOnePole(ch[c], cs);
		for (i = 0; i < n; i++) {
			var t = i / rate;
			var v = lo[i] * Math.exp(-extra * t) + (ch[c][i] - lo[i]) * Math.exp(-hiExtra * t);
			ch[c][i] = v;
			energy += v * v;
		}
	}
	var g = 1 / (Math.sqrt(energy / 2) + 1e-12);
	for (c = 0; c < 2; c++) for (i = 0; i < n; i++) ch[c][i] *= g;
	return { ch: ch, n: n, rt: rtIr };
}

function writeSlot(hb, base, L, P) {
	var re, im, out, c, i, k, idx;
	function spectrum(c, start, len, nfft, at) {
		re = zeros(nfft); im = zeros(nfft);
		for (i = 0; i < len; i++) {
			idx = start + i;
			re[i] = idx < P.n ? P.ch[c][idx] : 0;
		}
		fft(re, im, nfft, -1);
		out = new Array(nfft + 2);
		for (i = 0; i <= nfft / 2; i++) { out[2 * i] = re[i]; out[2 * i + 1] = im[i]; }
		hb.poke(c + 1, base + at, out);
	}
	for (c = 0; c < 2; c++) {
		out = new Array(L.F);
		for (i = 0; i < L.F; i++) out[i] = i < P.n ? P.ch[c][i] : 0;
		hb.poke(c + 1, base, out);
		for (k = 0; k < L.KM; k++) spectrum(c, L.F + k * L.BM, L.BM, 2 * L.BM, L.F + k * (L.BM + 1) * 2);
		for (k = 0; k < L.K1; k++) spectrum(c, L.T0 + k * L.B, L.B, 2 * L.B, L.offT + k * (L.B + 1) * 2);
		for (k = 0; k < L.K2; k++) spectrum(c, L.T1 + k * L.B2, L.B2, 2 * L.B2, L.offF + k * (L.B2 + 1) * 2);
	}
}

function rebuild() {
	if (!loaded) return;
	var ib = new Buffer(irName);
	var frames = ib.framecount(), chans = Math.min(ib.channelcount(), 2);
	if (frames < 2) { clear(); outlet(1, "set", "IR empty"); return; }
	outlet(0, "nparts", -1);                    // mute convolver while rewriting H

	var rates = slotRates(), lay = [], base = HDR, s;
	for (s = 0; s < rates.length; s++) {
		lay.push(layoutFor(rates[s], slotLen(rates[s], frames)));
		lay[s].base = base;
		base += lay[s].size;
	}
	var hb = new Buffer(hName);
	hb.send("sizeinsamps", base);
	var hdr = zeros(HDR);
	hdr[0] = 2; hdr[1] = rates.length;
	for (s = 0; s < rates.length; s++) {
		hdr[2 + 6 * s] = rates[s]; hdr[3 + 6 * s] = lay[s].base;
		hdr[4 + 6 * s] = lay[s].B; hdr[5 + 6 * s] = lay[s].K1; hdr[6 + 6 * s] = lay[s].K2;
	}
	hb.poke(1, 0, hdr); hb.poke(2, 0, hdr);
	// host rate first, then unmute; the other rates are written while it plays
	var P = prepare(ib, frames, chans, rates[0]);
	writeSlot(hb, lay[0].base, lay[0], P);
	outlet(0, "bsize", lay[0].B);
	outlet(0, "nparts", lay[0].K1 + lay[0].K2);
	outlet(0, "have_ir", 1);
	outlet(1, "set", "IR " + chans + "ch " + IRSR + "Hz  RT60 " + P.rt.toFixed(2) + "s  " +
		(P.n / rates[0]).toFixed(2) + "s");
	// other rates a moment later, so turning Decay/Damping only rebuilds the rate being heard
	pending = { rates: rates, lay: lay, frames: frames, chans: chans, next: 1 };
	rest.cancel(); rest.schedule(500);
}

function buildRest() {
	if (!pending || !loaded) return;
	var ib = new Buffer(irName), hb = new Buffer(hName), p = pending, s;
	for (s = p.next; s < p.rates.length; s++) writeSlot(hb, p.lay[s].base, p.lay[s], prepare(ib, p.frames, p.chans, p.rates[s]));
	pending = null;
}
