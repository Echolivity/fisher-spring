# Live QA results

Steps from `docs/QA_PROTOCOL.md`, run in Ableton Live 12 Suite / Max 9 on Windows. Raw evidence (bounces, JSON) is kept locally under `qa/results/` and `qa/bounced/` (gitignored).

## 4 Dec 2026

### Step 1: load and compile: PASS
`device/Echolivity.amxd` loads; all three gen~ compile with no errors in the Max Console.

Found and fixed: the default IR (Fisher K-10) is a third-party file that is not bundled, so a fresh install logged `buffer~ … can't open` twice. The device now loads Synthetic K-10 Spec instead and says so (PR #2).

### Step 2: IR menu: PASS (bundled IRs)

| IR | Status line |
|---|---|
| Synthetic K-10 Spec | IR 2ch 48000Hz RT60 1.66s 3.50s |
| Synthetic Dark Tank | IR 2ch 48000Hz RT60 2.06s 3.50s |
| Synthetic Long Tank | IR 2ch 48000Hz RT60 2.36s 4.00s |
| Synthetic Short Tank | IR 2ch 48000Hz RT60 1.25s 2.50s |
| Synthetic Splash | IR 1ch 48000Hz RT60 1.93s 3.00s |
| Bird-Verb Deluxe (not installed) | Bird-Verb Deluxe not installed: using Synthetic K-10 Spec |

The 8 third-party IRs were not tested in Live (not installed on the test machine).

### Step 3: render match against the reference, 44.1 kHz: PASS (8 of 8 eligible presets)

Impulse through each factory preset, Motion = Boing = Mod = 0, 32-bit export, compared with `tools/compare_render.py --sr 44100`. Presets that use a third-party IR ran on the Synthetic K-10 Spec fallback, and were compared against the reference with that IR.

| Preset | Engine | IR | Correlation | Level (dB) | Result |
|---|---|---|---|---|---|
| 01 Fisher Reference | IR | K-10 Spec (fallback) | 1.00000 | 0.00 | PASS |
| 02 Vintage Splash | Parallel | K-10 Spec (fallback) | 0.99999 | 0.00 | PASS |
| 03 Deep Dub Spring | Parallel | K-10 Spec (fallback) | 0.99680 | −0.12 | PASS |
| 04 Metallic Resonance | Model | Short Tank | 0.99999 | 0.00 | PASS |
| 05 Heavy Pressure | Model>IR | Dark Tank | 0.56194 | −0.02 | excluded (Model>IR) |
| 06 Dark Chamber | Parallel | Dark Tank | 0.99839 | −0.01 | PASS |
| 07 Long Dub Tail | Parallel | K-10 Spec (fallback) | 0.99999 | 0.00 | PASS |
| 08 Broken Spring | IR>Model | Splash | 1.00000 | 0.00 | PASS |
| 09 Short Percussion Spring | Parallel | K-10 Spec (fallback) | 0.99999 | 0.00 | PASS |
| 10 Experimental Mechanical | Model>IR | Dark Tank | 0.64809 | −0.01 | excluded (Model>IR) |

Notes:
- **Fixed during this step: spring loop one sample short.** Before the fix, preset 04 correlated only 0.78, with the level matching to 0.01 dB. The bounce drifted steadily ahead of the reference (36 samples per second). Re-running the actual GenExpr with the delay read shifted by exactly one sample reproduced the bounce (correlation 1.0000). So in gen~, `Delay.read(t)` before the write gives a delay of t − 1, one less than the port translator assumed. `ech_back.genexpr` now reads `+ 2` instead of `+ 1`, the translator models the measured behaviour, and the port check still passes (correlation 0.9999999).
- **Mod must be 0 for this test.** Its LFO free-runs, so its phase at export time is arbitrary. The protocol and the tool now set it.
- 03 and 06 are the only presets with pre-delay (12 ms, 25 ms). The reference rounds pre-delay to whole samples, while gen~ interpolates the fraction. A whole-sample offset made the match worse, so the read-after-write pre-delay is not off by one.
- Model>IR is excluded by the protocol: in Live the spring→IR send is one buffer late. Levels still match within 0.02 dB.

### Steps 3–4: render match at 48, 88.2 and 96 kHz, rate changed live: PASS (8 of 8 eligible presets at every rate)

The same test as above at each rate, with the inputs regenerated per rate (`compare_render.py --make-inputs --sr …`) and the export at the project rate. The project rate was changed 48 → 88.2 → 96 kHz in Live's settings while the device stayed loaded (step 4); the IR was rebuilt each time with no reload.

| Preset | Engine | 44.1 kHz | 48 kHz | 88.2 kHz | 96 kHz |
|---|---|---|---|---|---|
| 01 REF - Fisher Reference | IR | 1.00000 / -0.00 dB | 1.00000 / +0.00 dB | 1.00000 / -0.00 dB | 1.00000 / -0.00 dB |
| 02 REF - Vintage Splash | Parallel | 0.99999 / -0.00 dB | 0.99999 / -0.00 dB | 1.00000 / +0.00 dB | 1.00000 / +0.00 dB |
| 03 DUB - Deep Dub Spring | Parallel | 0.99680 / -0.12 dB | 1.00000 / -0.00 dB | 0.99680 / -0.04 dB | 1.00000 / -0.00 dB |
| 04 TEX - Metallic Resonance | Model | 0.99999 / +0.00 dB | 0.99999 / +0.00 dB | 1.00000 / +0.00 dB | 1.00000 / +0.00 dB |
| 05 DUB - Heavy Pressure | Model>IR | 0.56194 / -0.02 dB (excl.) | 0.56772 / +0.03 dB (excl.) | 0.53518 / -0.01 dB (excl.) | 0.53832 / -0.03 dB (excl.) |
| 06 REF - Dark Chamber | Parallel | 0.99839 / -0.01 dB | 1.00000 / +0.00 dB | 1.00000 / +0.00 dB | 1.00000 / +0.00 dB |
| 07 DUB - Long Dub Tail | Parallel | 0.99999 / -0.00 dB | 1.00000 / +0.00 dB | 1.00000 / +0.00 dB | 1.00000 / +0.00 dB |
| 08 TEX - Broken Spring | IR>Model | 1.00000 / -0.00 dB | 1.00000 / -0.00 dB | 1.00000 / -0.00 dB | 1.00000 / +0.00 dB |
| 09 PERC - Short Percussion Spring | Parallel | 0.99999 / -0.00 dB | 0.99999 / -0.00 dB | 1.00000 / +0.00 dB | 1.00000 / +0.00 dB |
| 10 TEX - Experimental Mechanical | Model>IR | 0.64809 / -0.01 dB (excl.) | 0.62103 / -0.05 dB (excl.) | 0.40679 / +0.08 dB (excl.) | 0.42511 / -0.08 dB (excl.) |

Cells are correlation / level difference. *excl.* marks the Model>IR presets, which the protocol excludes.

Notes:
- Every eligible preset reads at least 0.99999 wherever its pre-delay is a whole number of samples. The only lower values are presets 03 and 06, the two with pre-delay, at rates where it falls between samples: 03 (12 ms) at 44.1 and 88.2 kHz reads 0.9968, and 06 (25 ms) at 44.1 kHz reads 0.9984. At the other rates both read 1.00000. That confirms the small difference is the reference rounding pre-delay to whole samples, not a device error.
- Model>IR still differs by design. At 88.2 and 96 kHz the spring→IR send arrives 32 samples late (0 at 44.1/48), and levels still match within 0.08 dB.

### Step 12: port drift: PASS (8 Dec 2026)
`python tests/port_check/check_gen_port.py` on `main` (with the spring-loop fix): all 5 cases at correlation 0.9999999…, maximum relative error 6.6e-7.

## 12 Dec 2026: Fisher Spring v2 (graphite + KICK)

Live 12.4.15, Windows, 44.1 kHz, 64-sample buffer. Device `v2/Fisher Spring v2.amxd` (main as of 10 Dec).

### Step 1 again: load: PASS
The graphite panel draws as designed and KICK is present. With the third-party IR missing, the status line reads "Fisher K-10 not installed: using Synthetic K-10 Spec". There were no Max errors in Live's log.

### Step 5: CPU: FAIL against the target (measured)
Live's CPU meter read 44 % with one Fisher Spring (Parallel, Synthetic K-10 Spec, 3.5 s IR) and one DubFilter running, and 13 % with Fisher Spring switched off. One instance therefore costs about **31 % of Live's audio budget** at a 64-sample buffer. The target is under 5 % per instance. For comparison, DubFilter costs about 1 % (44 % → 43 % with it off). The offline estimate for the spring model alone is about 3.7 % of a core, so most of this is very likely the IR convolution, which still needs measuring by engine mode. Engine-mode readings were not taken, because the Engine menu cannot be driven through remote control.

### Step 6: multiple instances: not run
Step 6 was not run because of step 5: eight instances at this cost would not fit at this buffer.

### Step 8: preset recall: PASS for dials; User IR not yet tested
Decay, Tension, Width and Kick Strength were changed, the Set was saved and reopened, and all four came back as set (6.36 s, 16.4 %, 43.3 %, 28.3 %). Live's Set was not dirty after reopening, so nothing moved during the load. All 21 parameters are stored by name in the `.als`. The User IR path (drag a WAV onto the drop zone) and `.adv` presets still need a check by hand.

### Afternoon session (12 Dec): menus reachable, more results
The menus had not responded because a Process Lasso window was covering the screen. With it out of the way, Live's menus and dialogs worked.

**Step 5: CPU by engine mode and IR length.** Live's CPU meter (44.1 kHz, 64-sample buffer), Fisher Spring's share against the device switched off:

| IR (length) | IR | Model | Parallel | IR>Model | Model>IR |
|---|---|---|---|---|---|
| Synthetic Short Tank (2.5 s) | ≈23 % | ≈22 % | ≈22 % | ≈23 % | ≈23 % |
| Synthetic Splash (3.0 s) | ≈27 % (Model) | | | | |
| Synthetic K-10 Spec (3.5 s) | ≈31 % (Parallel) | | | | |

The cost is the same in every engine mode, Model included. It grows by about 8 % per second of IR. So the convolver runs at full cost even when the mode does not use it, and its cost is linear in IR length. These are the two things to fix: skip the convolver when it is not heard, and make the long tail cheaper.

**Step 8: preset recall, menus: PASS.** Engine = IR and IR = Synthetic Splash were saved and reopened. Both came back, and the IR reloaded (status line shows its details). Mix 100 % and Kick Strength 28.3 % also came back. The User IR drop could not be done remotely, because a drag onto the drop zone highlights it but no drop event reaches the device. That part still needs a person.

**Step 9: zero latency: PASS.** The 44.1 kHz bounce of an impulse (Engine IR, Mix 100 %, Pre-Dly 0, Synthetic Splash) puts the first arrival at 19.52 ms after the impulse, against the IR's own 19.54 ms (−0.02 ms). It also matches the reference engine exactly: correlation 1.0, lag 0, 0.0 dB. At 48 kHz the first arrival is also exact (+0.00 ms).

**Finding: exporting at a rate other than the project's loses the reverb.** Exporting a 44.1 kHz project at 96 kHz ("Project will be rendered at 96000 Hz") gave a bounce with only about 50 ms of the wet signal. A 3 s tail was expected. The likely cause is that the device restarts at the export rate and the IR is not rebuilt before the render. A realtime rate change is fine (step 3–4 on 4 Dec, and 44.1 → 48 kHz here).

**Finding: at 48 kHz the first ~0.3 s of the IR path is hot (corrected 12 Dec evening; it is not mono-specific).** The earlier mono/Splash explanation was wrong. With a native 48 kHz impulse (no resampling), Fisher Spring v3 differs from the reference for the mono Splash IR (correlation 0.90) and the stereo Long Tank IR (0.93) alike. From 0.4 s on, the bounce is identical to the reference (0.00 dB). In the first ~0.3 s it is 3–5 dB louder, with comb-like ripple across the spectrum, as if the early IR were summed twice with a 1–2 sample offset. The far stage is exact, so the early stages (head, mid, tail) are what differ. Run offline, the whole device (all three gen~ codeboxes plus the JS loader) matches the reference at 48 kHz (0.9998), and 44.1 kHz is exact in Live, so the fault is specific to Max at 48 kHz. It was there in v2 too. Next step: record the convolver's output on its own inside Max at 48 kHz.

**Sample-rate change with the device running: PASS.** 44.1 → 48 → 44.1 kHz with no Max errors, and the IR reloaded at 48 kHz.

## 12 Dec evening: v3 convolver (far-tail stage, idle, one IR slot per rate)

Same Live and buffer. One instance playing pink noise, Synthetic K-10 Spec (3.5 s), Fisher Spring's share against the device switched off:

| Engine | v2 | v3 |
|---|---|---|
| Parallel / IR | 31 % | **20 %** |
| Model | 31 % | **1–2 %** (the convolver goes idle) |
| Silent input | 31 % | ~0 % convolver (idle) |

**Export at 96 kHz from a 44.1 kHz project: fixed.** The bounce now carries the full tail (−46 dB at 0.2 s, −115 dB at 2 s). v2 had only ~50 ms of it.

### Still open
Steps 6 (multiple instances: 20 % per instance in the IR modes is still above the 5 % target), 7 (automation), 10, 11, the User IR part of step 8, the two findings above, and KICK by ear (MIDI-mapping KICK to a pad).

## IR-mode CPU, convolver v4 (15 Dec 2026)

Live 12.4.15, 44.1 kHz, 64-sample buffer, pink noise looped, Parallel mode, Synthetic K-10 Spec (3.5 s). The set with no device read 8 %.

| Build | Live CPU | Device share |
|---|---|---|
| v3 (main before this change) | 30–31 % | 22.5 % |
| v3, one stage disabled per build: far / tail / mid / head | 22.5 / 24 / 26 / 26.5 % | stage cost 8 / 6.5 / 4.5 / 4 % |
| + bin-major MAC, wrap-free head | 28 % | 20 % |
| + butterfly index tables | 26 % | 18 % |
| + half-size real-input forward FFT | 26 % | 18 % (no measurable gain, kept: it is exact) |
| + head taps in Data | 24–25 % | about 16 % |

An extra variant that read every partition spectrum from a Data copy (not Buffer) gave no further gain and was dropped. The rest is the cost of per-sample gen~ code; the user chose to stay in gen~ rather than move the convolver to a native external. Port check: PASS, errors ≤ 1e-15, still zero latency.
