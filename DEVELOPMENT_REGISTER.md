# Central development register

**Statuses (four only):**
- **Implemented:** the code exists and runs.
- **Technically validated:** passes a reproducible automated check, with evidence.
- **Musically validated:** signed off by the Dub Producer and Dub Organiser.
- **Open:** unresolved, or not yet checked.

**Scope column:**
- **REF:** the Python reference engine. Its checks run here.
- **MAX:** the device code. Its "validation" here is limited to running the actual GenExpr and js outside Max and matching them against the reference.

Anything that needs Max or Live running is **Open** until `docs/QA_PROTOCOL.md` has been run.

Evidence: `reports/TECHNICAL_VALIDATION.md` (check names below), `reports/port_check_*.json`, `docs/FISHER_K10.md`.

| Feature | Owner | Scope | Status | Evidence | Known limitations / outstanding |
|---|---|---|---|---|---|
| Partitioned convolution | DSP | REF | Technically validated | `partitioned_convolution_exact` (error ~1e-16), `ir_reproduction_through_device` at 44.1–96 kHz | — |
| Convolution in gen~ (zero latency: FIR head + 64-sample mid + pipelined tail) + js IR builder | DSP / M4L | MAX | Implemented. Port matched. | `port_check_conv` (27 Nov 2026): the actual `ech_conv.genexpr` against direct convolution with **no delay**, error ~1e-15 at 44.1/48/96 kHz and with a 20 ms IR; js IR matches the reference to 1e-14 at the same SR, 0.3% when resampling | Compiles in Max 9 / Live 12 (QA step 1, 4 Dec 2026: no gen~ errors). IR menu: the 5 bundled IRs load and report channels, RT60 and length; a missing third-party IR falls back with a note (QA step 2). IR-only and Parallel presets match the reference in Live at 44.1 kHz (QA step 3). **Open:** CPU in Max (QA step 5), zero latency in Live (QA step 9), the third-party IRs in Live |
| Mono/stereo IRs, user IRs, SR conversion, pre-delay, level, normalisation | DSP / M4L | REF + MAX | Technically validated (REF) | `ir_reproduction_through_device`, `sample_rate_consistency` | The IR is capped at 4 s. Latency of 21–23 ms is not reported to Live. |
| Spring kick: KICK button + Kick Strength (hit the tank) | DSP / M4L | REF + MAX | Technically validated (REF). Port matched. | `spring_kick` (silent unless pressed, every mode bounded and decaying, Strength and the other controls shape it, deterministic, SR-independent, voiced within 5.6 dB per band of the owner's recordings of real tank hits); `port_check_gen` cases `kick_model`, `kick_parallel_ir` (exact); `test_kick_button_reaches_both_gens` | **Open:** QA in Live: press KICK and MIDI-map it, check the sound by ear |
| Physical spring model (dispersion, coupled loops, damping, modes, instability, splash/collision, nonlinearity, decay) | DSP | REF | Technically validated | `decay_accuracy_model`, `damping_frequency_dependent`, `sample_rate_consistency`, `denormal_protection`, `every_control_audible` | Decay accuracy is about ±17% at extreme Tension and Dispersion |
| K-10 geometry and voicing in the model | DSP | REF + MAX | Technically validated (timing, spectrum) | `k10_geometry_and_ir_evidence`: model 29.2 / 37.2 / 86.8 / 110.7 ms against the manual's 29 / 37 / 87 / 111 ms. `k10_spectrum_match`: 2.1 dB RMS against the K-10 IR (circuit from both schematics, tank part fitted). 17 Nov: corrected the recovery stage after finding its feedback loop in the Photofact. | **Open:** whether it sounds authentic; Drive calibrated in volts; +7 dB excess at 63 Hz |
| Spring model in gen~ | DSP / M4L | MAX | Implemented. Port matched. | `port_check_gen`: correlation 0.99999…, error ≤ 1e-6 against the reference, 3 cases; gen~ defaults are checked against params.py | Compiles in Max 9 / Live 12 (QA step 1, 4 Dec 2026). **Matches the reference in Live at 44.1, 48, 88.2 and 96 kHz** (QA steps 3–4, 4 Dec 2026): correlation ≥ 0.996 and level within 0.12 dB for all 8 non-Model>IR presets at every rate; 1.0000 wherever pre-delay is a whole number of samples (`reports/LIVE_QA.md`). This needed a fix: gen~ `Delay.read(t)` before the write is one sample shorter than the port translator assumed, so every spring loop was one sample short (correlation 0.78 on preset 04); the reads now use `+ 2` and the translator models real gen~. **Open:** CPU. |
| Hybrid modes (Parallel, IR>Model, Model>IR), blend, levels | DSP | REF | Technically validated | `hybrid_phase_interaction` (power sum within 2 dB, distinct from either engine), `engine_mode_switching` | **Open:** whether hybrid is audibly better (Dub Producer) |
| Nonlinear stages (input drive, pre-emphasis, hard knee, output colour, loop saturation) | DSP | REF | Technically validated | `drive_nonlinearity` (THD rises with drive, H2 present, 3 kHz distorts more than 200 Hz), `dc_offset` | **Open:** whether it responds musically |
| Dub feedback, guard, limiter, Self-Osc gain control | DSP | — | **Removed 27 Nov 2026** (owner decision) | — | Regeneration is done with a delay return instead (`docs/DUB_WORKFLOW.md`, R3) |
| Parameters: 17 dials + 2 menus, automation | M4L | REF | Technically validated (REF) | `parameter_automation_smooth`, `extreme_and_fuzzed_parameters` | **Open:** automation in Live (QA step 7) |
| Device UI and patch | M4L | MAX | Implemented | Patch lint: 0 broken connections, 19 unique parameters (4 Push banks) | The `.amxd` loads in Live 12 (4 Dec 2026). If the default third-party IR is missing, the device now falls back to Synthetic K-10 Spec and says so (was: `buffer~ can't open` ×2); checked in Live. **Open:** the UI, the `---` naming, pattrstorage recall of the User IR |
| Factory presets (10) | Producer / Sound Designer / Organiser | REF | Technically validated (gain, determinism, distinctness) | `preset_library` | **Open:** musical approval |
| IR library (13) and audit | Dub Organiser | — | Technically validated (audit) | `ir_library_audit`; `ir/CATALOGUE.md`; 1 duplicate and 6 non-spring/non-IR files rejected | **Open:** licenses for all 8 third-party IRs, a capture of our own (`docs/IR_CAPTURE.md`), the BF "Bird-Verb" naming |
| Fisher authenticity | DSP / Organiser | — | Open | `docs/FISHER_K10.md`: the third-party IR matches the manual (timing within 6%, spectrum within about 2 dB) | Not `HARDWARE-VERIFIED`: needs our own capture and an A/B |
| Sample rates 44.1 / 48 / 88.2 / 96 kHz | QA | REF + MAX | Technically validated; **validated in Live** | `sample_rate_consistency`, `ir_reproduction_through_device`; Live QA steps 3–4 (4 Dec 2026, `reports/LIVE_QA.md`) | Rate changed 48 → 88.2 → 96 kHz with the device running: the IR is rebuilt and every eligible preset matches the reference at each rate |
| Long-duration stability | QA | REF | Technically validated | `long_duration_stability` (10 min model + feedback, 2 min parallel) | **Open:** the 2-hour Live run |
| CPU / memory | QA | REF only | Open | `cpu_reference_engine` (Python numbers only, informational) | **Open:** Max CPU, multiple instances |
| Routing templates and dub workflows | Dub Organiser | — | Implemented (as docs) | `docs/DUB_WORKFLOW.md` | **Open:** `.als` templates, session testing |
| Musical validation | Dub Producer / Organiser | — | Open | `reports/MUSICAL_VALIDATION.md`, `renders/` | No listening has taken place yet |
| Production usability | Dub Organiser | — | Open | `reports/PRODUCTION_USABILITY.md` (desk review only) | Needs session testing |

## Stage gates
| Stage | State |
|---|---|
| A: research and architecture | Done (`docs/DSP_ARCHITECTURE.md`, `docs/FISHER_K10.md`) |
| B: independent engines | Technically validated (REF); the Max port is matched outside Max. **Gate open** until QA steps 1–3 pass in Live. |
| C: hybrid integration | Technically validated (REF). The audible advantage is **open**. |
| D: dub feedback | Technically validated (REF). **Open** for live playing. |
| E: musical refinement | **Open**: presets are curated but not approved by ear. |
| F: release validation | **Open**: depends on Live QA, the licenses and musical sign-off. |
