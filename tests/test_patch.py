"""Static checks on the built Max patch (device/Echolivity.maxpat). No Max needed.

Added 19 Nov 2026 after "plugin~ 2" (= right input only) silenced the device in Live.
Run: python -m pytest tests/test_patch.py -q
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P = json.load(open(os.path.join(ROOT, "device", "Echolivity.maxpat")))["patcher"]
BOXES = {b["box"]["id"]: b["box"] for b in P["boxes"]}


def by_first_word(word):
    return [b for b in BOXES.values() if b.get("text", "").split(" ")[0] == word]


def outgoing(box_id):
    return [l["patchline"] for l in P["lines"] if l["patchline"]["source"][0] == box_id]


def test_audio_io_uses_both_channels():
    for name in ("plugin~", "plugout~"):
        found = by_first_word(name)
        assert len(found) == 1, f"expected one {name}"
        args = found[0]["text"].split()[1:]
        # no args = channels 1 and 2; explicit "1 2" is also fine; anything else drops a channel
        assert args in ([], ["1", "2"]), f"{name} {' '.join(args)} does not carry both channels"


def test_both_inputs_reach_the_dsp():
    pin = by_first_word("plugin~")[0]["id"]
    used = {l["source"][1] for l in outgoing(pin)}
    assert used == {0, 1}, f"plugin~ outlets used: {sorted(used)}"


def test_both_outputs_are_fed():
    pout = by_first_word("plugout~")[0]["id"]
    fed = {l["patchline"]["destination"][1] for l in P["lines"] if l["patchline"]["destination"][0] == pout}
    assert fed == {0, 1}, f"plugout~ inlets fed: {sorted(fed)}"


def test_ir_sample_rate_comes_from_info_left_outlet():
    info = by_first_word("info~")[0]["id"]
    to_irsr = [l for l in outgoing(info)
               if BOXES[l["destination"][0]].get("text", "").startswith("prepend irsr")]
    assert to_irsr and all(l["source"][1] == 0 for l in to_irsr)


def test_every_connection_in_range():
    for l in P["lines"]:
        (s, so), (d, di) = l["patchline"]["source"], l["patchline"]["destination"]
        assert s in BOXES and d in BOXES
        assert so < BOXES[s]["numoutlets"] and di < BOXES[d]["numinlets"], (BOXES[s].get("text"), so, BOXES[d].get("text"), di)


def test_ir_loader_receives_load_and_sample_rates():
    loader = [b for b in BOXES.values() if b.get("varname") == "ech_ir_loader"][0]["id"]
    feeds = {BOXES[l["patchline"]["source"][0]].get("text", "") for l in P["lines"]
             if l["patchline"]["destination"][0] == loader}
    for needed in ("load", "prepend irsr", "prepend sr", "prepend decay", "prepend damping",
                   "names ---echIR ---echH"):
        assert needed in feeds, f"IR loader gets nothing from '{needed}'"


def test_scripts_are_embedded():
    """No [js file.js] boxes: Live could not find the files (19 Nov)."""
    assert not by_first_word("js")
    codeboxes = [b for b in BOXES.values() if b["maxclass"] == "v8.codebox"]
    assert len(codeboxes) == 2 and all(len(b.get("code", "")) > 500 for b in codeboxes)
    assert all("jsarguments" not in b["code"] for b in codeboxes)


def test_gen_functions_come_first():
    """gen~: 'function definitions must precede all statements' (Max console, 19 Nov)."""
    import re
    for f in ("ech_front", "ech_back", "ech_conv"):
        src = re.sub(r"//[^\n]*", "", open(os.path.join(ROOT, "device", "gen", f + ".genexpr")).read())
        lines = [l for l in src.split("\n") if l.strip()]
        first_stmt = next((i for i, l in enumerate(lines) if not re.match(r"^\w+\s*\([\w\s,]*\)\s*\{$", l)
                           and not l.startswith(("\t", "}"))), 0)
        later_funcs = [l for l in lines[first_stmt:] if re.match(r"^\w+\s*\([\w\s,]*\)\s*\{$", l)]
        assert not later_funcs, f"{f}: function defined after a statement: {later_funcs}"


def test_dials_reach_dsp_in_dsp_units():
    """Percent dials run x100 and must pass a [* 0.01] before their 'prepend <param>'."""
    import sys
    sys.path.insert(0, ROOT)
    from reference.params import PARAMS
    gen = {"mix": "drywet"}
    for b in BOXES.values():
        v = b.get("saved_attribute_attributes", {}).get("valueof", {})
        if b["maxclass"] != "live.dial":
            continue
        key = next(k for k in PARAMS if v["parameter_longname"] in (k,) or b["varname"] == {
            "drive": "Drive", "decay": "Decay", "tone": "Tone", "damping": "Damping", "mix": "Mix", "output": "Output",
            "boing": "Boing", "tension": "Tension", "dispersion": "Dispersion", "resonance": "Resonance",
            "movement": "Movement", "ir_level": "IR Level", "model_level": "Model Level", "blend": "Hybrid Blend",
            "predelay": "Pre-delay", "width": "Width", "modulation": "Modulation",
            "kick_strength": "Kick Strength"}.get(k))
        factor = 1.0
        targets = [BOXES[l["destination"][0]] for l in outgoing(b["id"])]
        if len(targets) == 1 and targets[0].get("text") == "* 0.01":
            factor = 0.01
            targets = [BOXES[l["destination"][0]] for l in outgoing(targets[0]["id"])]
        texts = [t.get("text") for t in targets]
        assert f"prepend {gen.get(key, key)}" in texts, (key, texts)
        lo, hi = PARAMS[key][:2]
        assert abs(v["parameter_mmin"] * factor - lo) < 1e-9 and abs(v["parameter_mmax"] * factor - hi) < 1e-9, key


def test_panel_layout_fits_and_does_not_overlap():
    W = P["devicewidth"]
    items = [b for b in BOXES.values() if b.get("presentation") and b["maxclass"] != "panel"]
    for b in items:
        x, y, w, h = b["presentation_rect"]
        assert x >= 0 and y >= 0 and x + w <= W and y + h <= 169, (b.get("varname") or b.get("text"), b["presentation_rect"])
    for i, a in enumerate(items):
        for c in items[i + 1:]:
            ax, ay, aw, ah = a["presentation_rect"]; cx, cy, cw, ch = c["presentation_rect"]
            overlap = ax < cx + cw and cx < ax + aw and ay < cy + ch and cy < ay + ah
            assert not overlap, (a.get("varname") or a.get("text"), c.get("varname") or c.get("text"))


def test_preset_menu_entries_match_selector():
    um = [b for b in BOXES.values() if b["maxclass"] == "umenu"][0]
    n_entries = um["items"].count(",") + 1
    sel = [b for b in BOXES.values() if b.get("text", "").startswith("sel ")][0]
    picks = [int(t) for t in sel["text"].split()[1:]]
    assert picks == list(range(1, n_entries)), (n_entries, picks)   # entry 0 is the header


def test_kick_button_reaches_both_gens():
    """KICK: live.text button -> select 1 -> counter (f / + 1) -> prepend kick -> FRONT and BACK."""
    btn = [b for b in BOXES.values() if b["maxclass"] == "live.text" and b.get("varname") == "Kick"]
    assert len(btn) == 1 and btn[0]["mode"] == 0
    sel = [BOXES[l["destination"][0]] for l in outgoing(btn[0]["id"])]
    assert [b.get("text") for b in sel] == ["select 1"]
    cnt = [BOXES[l["destination"][0]] for l in outgoing(sel[0]["id"]) if l["source"][1] == 0]
    assert [b.get("text") for b in cnt] == ["f"]
    after = {BOXES[l["destination"][0]].get("text") for l in outgoing(cnt[0]["id"])}
    assert {"+ 1", "prepend kick"} <= after
    pre = [b for b in BOXES.values() if b.get("text") == "prepend kick"][0]
    gens = {BOXES[l["destination"][0]].get("varname") for l in outgoing(pre["id"])}
    assert gens == {"ech_front", "ech_back"}
