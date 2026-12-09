"""Character spec: what an NPC (or the angler) looks like, as a small JSON file. Pure python (no Blender), shared by npc-sprite, the Blender
builder and the painter.  validate(spec) -> (clean_spec_with_defaults, [error strings]).  ramp(hex) -> (shadow, base, light) RGB tuples."""
import os, re

MPFB_DATA = os.path.expanduser("~/.config/blender/5.3/extensions/.user/user_default/mpfb/data")
# name: (frames, fps, loops)
ANIMS = {"idle": (4, 4, True), "walk": (6, 8, True), "run": (6, 12, True), "wade": (6, 6, True), "cast": (12, 10, False),
         "hookset": (4, 12, False), "fight": (6, 8, True), "net": (6, 8, False)}
VIEWS = ("front", "front34", "side", "back34", "back")   # rendered views; the game mirrors them for the right-facing half (8 directions)
VIEW_YAW = {"front": 0, "front34": -45, "side": -90, "back34": -135, "back": 180}   # art faces screen-LEFT in side/3-4 views
HATS = ("none", "straw", "cap", "beanie")
SHIRTS = ("toigo_fisherman_sweater", "namuhekam_male_polo_shirt", "elvs_crude_t-shirt_male", "joepal_crude_t-shirt_female", "toigo_basic_tucked_t-shirt", "toigo_turtleneck_halter_top")
PANTS = ("cortu_cargo_pants", "cortu_jeans_shorts", "toigo_harem_pants", "toigo_wool_pants")
BOOTS = ("culturalibre_male_boots", "culturalibre_hero_boots_1", "culturalibre_hero_boots_2", "culturalibre_hero_boots_3", "culturalibre_hero_boots_4", "culturalibre_hero_boots_5",
         "culturalibre_heroine_boots_1", "culturalibre_heroine_boots_2", "toigo_ankle_boots_male", "toigo_ankle_boots_female", "shoes01", "shoes02", "shoes03")
COLOR_KEYS = ("skin", "hair", "hat", "band", "shirt", "vest", "pants", "boots", "rod", "net")
DEFAULT = {"name": None, "assets": {"hair": "short02", "shirt": "toigo_fisherman_sweater", "pants": "cortu_cargo_pants", "boots": "culturalibre_male_boots"},
           "hat": "straw", "vest": True, "scale": 1.0, "props": {"rod": True, "net": False}, "anims": ["idle", "walk"],
           "colors": {"skin": "#e8b48c", "hair": "#5a382c", "hat": "#d2a65a", "band": "#963c38", "shirt": "#ece0c4", "vest": "#566e40",
                      "pants": "#6a7846", "boots": "#5c3828", "rod": "#7a5030", "net": "#b8905a"}}
TOP_KEYS = ("name", "assets", "hat", "vest", "scale", "props", "anims", "colors")

def installed_hair():
    d = os.path.join(MPFB_DATA, "hair")
    return sorted(os.listdir(d)) if os.path.isdir(d) else ["short02"]
def choices():
    return {"hair": installed_hair(), "shirt": list(SHIRTS), "pants": list(PANTS), "boots": list(BOOTS), "hat": list(HATS), "anims": list(ANIMS), "colour_keys": list(COLOR_KEYS)}

def validate(spec):
    errs = []; c = {k: (dict(v) if isinstance(v, dict) else list(v) if isinstance(v, list) else v) for k, v in DEFAULT.items()}
    c["assets"] = dict(DEFAULT["assets"]); c["colors"] = dict(DEFAULT["colors"]); c["props"] = dict(DEFAULT["props"]); c["anims"] = list(DEFAULT["anims"])
    if not isinstance(spec, dict): return c, ["spec must be a JSON object"]
    for k in spec:
        if k not in TOP_KEYS: errs.append(f"unknown key '{k}' (allowed: {', '.join(TOP_KEYS)})")
    n = spec.get("name")
    if not isinstance(n, str) or not re.fullmatch(r"[a-z][a-z0-9_]{0,39}", n or ""): errs.append("name must be lowercase letters/digits/underscore, start with a letter, max 40 chars")
    else: c["name"] = n
    lists = {"hair": installed_hair(), "shirt": SHIRTS, "pants": PANTS, "boots": BOOTS}
    a = spec.get("assets", {})
    if not isinstance(a, dict): errs.append("assets must be an object")
    else:
        for slot, v in a.items():
            if slot not in lists: errs.append(f"unknown asset slot '{slot}' (slots: hair, shirt, pants, boots)")
            elif v not in lists[slot]: errs.append(f"{slot} '{v}' is not allowed; choose one of: {', '.join(lists[slot])}")
            else: c["assets"][slot] = v
    if "hat" in spec:
        if spec["hat"] not in HATS: errs.append(f"hat must be one of {', '.join(HATS)}")
        else: c["hat"] = spec["hat"]
    if "vest" in spec:
        if not isinstance(spec["vest"], bool): errs.append("vest must be true or false")
        else: c["vest"] = spec["vest"]
    if "scale" in spec:
        s = spec["scale"]
        if isinstance(s, bool) or not isinstance(s, (int, float)) or not 0.9 <= s <= 1.08: errs.append("scale must be a number between 0.9 and 1.08")
        else: c["scale"] = float(s)
    if "props" in spec:
        p = spec["props"]
        if not isinstance(p, dict) or any(k not in ("rod", "net") or not isinstance(v, bool) for k, v in p.items()): errs.append("props must be an object with boolean 'rod' and/or 'net'")
        else: c["props"].update(p)
    if "anims" in spec:
        an = spec["anims"]
        if not isinstance(an, list) or not an or any(x not in ANIMS for x in an): errs.append(f"anims must be a non-empty list of: {', '.join(ANIMS)}")
        else: c["anims"] = list(dict.fromkeys(an))
    if "colors" in spec:
        co = spec["colors"]
        if not isinstance(co, dict): errs.append("colors must be an object")
        else:
            for k, v in co.items():
                if k not in COLOR_KEYS: errs.append(f"unknown colour key '{k}' (keys: {', '.join(COLOR_KEYS)})")
                elif not isinstance(v, str) or not re.fullmatch(r"#[0-9a-fA-F]{6}", v): errs.append(f"colour '{k}' must look like #a1b2c3")
                else: c["colors"][k] = v.lower()
    return c, errs

def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
def ramp(hexcol):
    """(shadow, base, light): shadows cooler and darker, lights warmer and lighter (the hue-shifted pixel-art ramp)."""
    r, g, b = rgb(hexcol)
    sh = (int(r * 0.60), int(g * 0.62), min(255, int(b * 0.66) + 18))
    li = tuple(min(255, int(v + (t - v) * 0.30)) for v, t in zip((r, g, b), (255, 238, 190)))
    return sh, (r, g, b), li
def outline(hexcol): return tuple(int(v * 0.72) for v in ramp(hexcol)[0])      # darker own-colour line; not near-black, so 2-3 px limbs keep their colour
