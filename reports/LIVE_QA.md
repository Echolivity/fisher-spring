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

Live 12.4.15, Windows, 44.1 kHz, 48-sample buffer. Device `v2/Fisher Spring v2.amxd` (main as of 10 Dec).

### Step 1 again: load: PASS
The graphite panel draws as designed and KICK is present. With the third-party IR missing, the status line reads "Fisher K-10 not installed: using Synthetic K-10 Spec". There were no Max errors in Live's log.

### Step 5: CPU: FAIL against the target (measured)
Live's CPU meter read 44 % with one Fisher Spring (Parallel, Synthetic K-10 Spec, 3.5 s IR) and one DubFilter running, and 13 % with Fisher Spring switched off. One instance therefore costs about **31 % of Live's audio budget** at a 48-sample buffer. The target is under 5 % per instance. For comparison, DubFilter costs about 1 % (44 % → 43 % with it off). The offline estimate for the spring model alone is about 3.7 % of a core, so most of this is very likely the IR convolution, which still needs measuring by engine mode. Engine-mode readings were not taken, because the Engine menu cannot be driven through remote control.

### Step 6: multiple instances: not run
Step 6 was not run because of step 5: eight instances at this cost would not fit at this buffer.

### Step 8: preset recall: PASS for dials; User IR not yet tested
Decay, Tension, Width and Kick Strength were changed, the Set was saved and reopened, and all four came back as set (6.36 s, 16.4 %, 43.3 %, 28.3 %). Live's Set was not dirty after reopening, so nothing moved during the load. All 21 parameters are stored by name in the `.als`. The User IR path (drag a WAV onto the drop zone) and `.adv` presets still need a check by hand.

### Still open
Steps 6, 7 (automation), 9 (zero latency: needs Engine = IR), 10, 11, plus the User IR part of step 8. Steps 7 and 9 need the Engine and IR menus, which only respond to a person at the computer. `tools/qa_live.py` prepares the inputs for steps 7–8 and checks the bounces of steps 7 and 9.
