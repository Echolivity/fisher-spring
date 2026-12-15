![Fisher Spring — Echolivity Tools](assets/fisher-spring-banner.svg)

<div align="center">

# FISHER SPRING

### A hybrid spring reverb for Ableton Live.

**Real tank responses. A physical spring model. Five ways to combine them.**

A characterful spring processor built around two complementary engines: zero-latency convolution from spring impulse responses, and a dispersive physical model voiced against the Fisher K-10 service documentation.

[Features](#the-sound-of-a-spring) · [How it works](#two-engines-one-instrument) · [Install](#install) · [Controls](#controls) · [Presets](#factory-presets) · [Validation](#validation--honest-status)

![Ableton Live 12](https://img.shields.io/badge/Ableton-Live%2012-ff764d)
![Max for Live](https://img.shields.io/badge/Max%20for%20Live-required-cb8b4b)
![Status](https://img.shields.io/badge/Live%2012-owner%20tested-6f9a52)
[![Tests](https://github.com/Echolivity/fisher-spring/actions/workflows/tests.yml/badge.svg)](https://github.com/Echolivity/fisher-spring/actions/workflows/tests.yml)

</div>

<blockquote>
<strong>Current status:</strong> The device has been opened and tested by its owner in Ableton Live 12 (28 November 2026). On 4 December 2026 it was checked against the reference engine inside Live 12 / Max 9: it compiles cleanly, the bundled IRs load, a missing third-party IR falls back to Synthetic K-10 Spec, and every factory preset (except the two Model&gt;IR presets, excluded by design) matches the reference at 44.1, 48, 88.2 and 96 kHz, including a live sample-rate change. See <a href="reports/LIVE_QA.md">reports/LIVE_QA.md</a>. CPU, automation, preset recall, latency, the long run and portability (QA steps 5–11) are still open, and so is musical listening validation.
</blockquote>

**Requirements:** Ableton Live 12 Suite, or Live 12 Standard with the Max for Live add-on. The device uses Max 9.

---

## The sound of a spring

A spring reverb is not just a room with a long tail. It bends transients into metallic chirps, rattles, splashes and unstable resonances. Fisher Spring gives you two ways to make that happen — and lets you connect them.

- **Boing and splash** for the unmistakable spring response.
- **KICK the tank:** a button (MIDI-mappable) that hits the spring can, like slamming a real reverb unit, from a medium knock to a thunderous slam.
- **Dispersive reflections** with the downward chirp that gives a spring its “pew”.
- **Mechanical movement** through slow drift, stiffness wobble and occasional jolts.
- **Drive** with pre-emphasis, so the high frequencies saturate first.
- **Tone, damping and decay** to shape the tail without burying the character.
- **10 factory presets** covering reference, dub, texture and percussion.

## Two engines, one instrument

<figure>
<img src="assets/fisher-spring-signal-flow.svg" alt="Fisher Spring signal flow showing the IR convolution engine, physical spring model and hybrid routing" width="100%">
<figcaption><em>Two independent engines, connected in parallel or in series.</em></figcaption>
</figure>

**IR engine** — partitioned convolution using spring impulse responses. Its path is zero-latency: the response arrives where the IR places it, without an added convolution delay.

**Physical model** — two dispersive springs, coupled loops, resonant modes, splash, collision and mechanical drift. Its timing and circuit filtering are voiced from the Fisher K-10 service manual and Sams Photofact schematic.

**Five engine modes:**

| Mode | Signal path | Character |
|---|---|---|
| IR | Convolution only | The captured tank response |
| Model | Physical model only | Adjustable, animated spring behaviour |
| Parallel | IR + Model | Blend captured body with modelled movement |
| IR → Model | IR feeds Model | Add sway and instability to a real tank response |
| Model → IR | Model feeds IR | Excite a captured tank with the model |

### Built for live use: zero latency

Fisher Spring adds **no latency** in IR, Model and Parallel modes, so it is safe on a live vocal, a guitar or a drum bus, and it never makes Live delay other tracks to stay in sync. The device reports 0 samples of latency to Live.

Zero latency has a cost. A low-CPU convolution reverb hides its work behind a delay of 10–40 ms. Fisher Spring does every part of the convolution in the same sample, so the IR modes use more CPU than a delayed reverb would:

| Mode | CPU per instance (Live 12, 44.1 kHz, 64-sample buffer, 3.5 s IR) |
|---|---|
| IR / Parallel / IR → Model, while audio is playing | about 16 % |
| Model only | about 1–2 % |
| Any mode, input silent for a few seconds | about 0 % (the convolver switches itself off) |

Tips for live sets: use one Fisher Spring on a return track rather than one per channel; use **Model** mode when CPU is tight; shorter IRs cost less.

At the default **Tension = 0.44**, the model's spring arrivals match the K-10 documentation's 29 / 37 / 87 / 111 ms timings within 2 ms.

### Under the hood

![Dispersion spectrogram](docs/img/dispersion_spectrogram.png)

<sub>Reference-engine impulse response: each reflection carries the downward chirp associated with spring dispersion.</sub>

![IR path latency](docs/img/ir_latency.png)

<sub>IR path timing: the current convolution path adds no extra latency. The dashed trace shows the previous 21 ms implementation.</sub>

<sub>These plots are generated from the Python reference engine. They are simulations, not recordings of the device running in Live.</sub>

## Install

1. Copy the **entire repository folder** somewhere permanent, for example `~/Music/Ableton/User Library/Echolivity/`. Keep the folder structure intact; the device locates its IR library relative to itself.
2. In Live 12, drag [`device/Echolivity.amxd`](device/Echolivity.amxd) onto an audio track or return track.
3. For a send effect, put it on a return track, set **Mix to 100%**, and send rimshots, snares, skanks or chords to it. For dub regeneration ideas, see [the dub workflow guide](docs/DUB_WORKFLOW.md).

**If the device does not load:** save your Live set first, then follow step 1 of the [QA protocol](docs/QA_PROTOCOL.md). It includes a diagnostic ladder and a fallback method for loading the patch in Max.

**Important:** the device embeds its JavaScript using Max 9's `v8.codebox`. The IR library must remain at the expected relative location, or you can drag your own WAV onto the IR drop zone.

## Controls

| Section | Control | What it does |
|---|---|---|
| Core | Drive | Pre-emphasised input saturation; highs saturate first |
| Core | Decay | Model RT60 from 0.3–8 s; on IRs, shortens the natural tail |
| Core | Tone | ±6 dB wet-signal tilt EQ around 900 Hz |
| Core | Damping | Makes high frequencies decay faster than lows |
| Core | Mix / Output | Equal-power dry/wet and output level (−24 to +6 dB) |
| Spring | Boing | Transient-driven pitch sway, splash and collision |
| Spring | Tension | Spring length and resonant-mode tuning; 0.44 is the K-10 reference |
| Spring | Dispersion | Strength of the characteristic spring chirp |
| Spring | Resonance | Emphasises the spring's main ringing mode |
| Spring | Movement | Random drift, stiffness wobble and occasional jolts |
| Hybrid | IR Level / Model Level | Sets the level of each engine |
| Hybrid | Hybrid Blend | Crossfades engines in Parallel or blends dry/serial paths in series modes |
| Advanced | IR menu / User IR | Selects a library response or loads a mono/stereo WAV |
| Advanced | Pre-delay | 0–250 ms before both engines |
| Advanced | Width | Wet mid/side width from 0–200% |
| Advanced | Modulation | Slow periodic spring-length modulation, separate from random Movement |
| Kick | KICK | Hits the tank. The hit rings through the active engine(s), so Decay, Tension, Damping, Tone, the IR and Blend all shape it. MIDI-map it to a pad, or automate it |
| Kick | Kick Strength | How hard KICK hits: about 50% is a medium knock, 100% a full slam |

User IRs are resampled by the device and capped at 4 seconds. The preset menu loads the associated factory settings; Live's native `.adv` presets also work.

## Factory presets

| # | Preset | Focus |
|---|---|---|
| 1 | Fisher Reference | K-10 reference response, natural decay |
| 2 | Vintage Splash | Bright parallel hybrid with extra boing and drip |
| 3 | Deep Dub Spring | Long, warm send spring |
| 4 | Metallic Resonance | Model-led, singing metallic resonance |
| 5 | Heavy Pressure | Driven, thick dub spring |
| 6 | Dark Chamber | Smooth, dark synthetic tank |
| 7 | Long Dub Tail | 8-second parallel wash for throws |
| 8 | Broken Spring | Jolts, pitch lurches and clatter |
| 9 | Short Percussion Spring | Tight, bright response for hats and percussion |
| 10 | Experimental Mechanical | Model → IR grinding textures |

**IR availability note:** five synthetic IRs are included. Several presets refer to third-party tank captures (including the Fisher K-10, Fender Deluxe and 70s Stereo Spring) that are not bundled because their licences are unconfirmed. Those responses must be added locally; see [third-party IR provenance and instructions](ir/originals/third_party/README.md). Do not redistribute them.

## Validation & honest status

| Area | Evidence / status |
|---|---|
| Reference DSP engine | Automated technical validation covers convolution, decay, damping, sample rates, denormals, long-duration stability and presets |
| Max device port | gen~ and JavaScript output matches the reference engine outside Max (correlation 0.99999; convolution error approximately 1e−15) |
| Ableton Live 12 | Owner-tested 28 Nov 2026: device loads; IR playback at 128/256 buffer sizes; all five modes; live IR changes; all 10 presets; one- and two-instance CPU checks |
| Remaining Live QA | Automation, long-duration runs and sample-rate switching remain on the [QA protocol](docs/QA_PROTOCOL.md) |
| Fisher reference | Model timing and spectrum are matched against published K-10 documentation and a third-party K-10 IR; no in-house hardware capture yet |
| Musical validation | **Outstanding.** No formal listening tests have been completed |

### Known limitations

- IR playback is capped at 4 seconds.
- Zero latency costs CPU: about 16 % per instance in the IR modes (see *Built for live use* above).
- Decay can shorten an IR but cannot extend its natural response.
- **Model → IR** introduces a one-Live-audio-buffer delay in the spring-to-convolver send. The standalone IR, Model and Parallel paths do not have this added path latency.
- Third-party IR licences are unconfirmed; those files are not included.

For the full engineering record, see [Known Limitations](KNOWN_LIMITATIONS.md), [Development Register](DEVELOPMENT_REGISTER.md), [Technical Validation](reports/TECHNICAL_VALIDATION.md) and the [QA Protocol](docs/QA_PROTOCOL.md).

## For developers

The Python reference engine is the DSP specification. Make DSP changes there first, port them to `device/gen/*.genexpr`, then run the port checks.

```bash
pip install numpy scipy numba soundfile pytest
python tools/synth_ir.py
python tools/ir_catalogue.py
python tools/build_presets.py
python tools/build_device.py
python tests/validate.py
python tests/port_check/check_conv_port.py
python tests/port_check/check_gen_port.py
python tools/make_report.py
python tools/render_demos.py
python tools/make_readme_plots.py
```

Repository map: `device/` contains the Max for Live device and DSP; `reference/` contains the Python engine; `ir/` contains the included synthetic IRs and provenance records; `presets/` contains factory presets; `tests/` and `tools/` contain validation and build scripts; `docs/` and `reports/` contain the engineering and workflow documentation.

---

<div align="center">

**ECHOLIVITY TOOLS** · Sound first. Engineering second. Hype last.

</div>

## Project identity & licensing

Fisher Spring is a **character model voiced from published K-10 documentation, not a hardware clone**. It is not affiliated with or endorsed by Fisher or its successors; the name identifies the historical reference only.

[MIT License](LICENSE) applies to the code, device and included synthetic IRs. Third-party IRs and reference documents are not included and are not covered by that licence.
