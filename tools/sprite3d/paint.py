"""Pixel pass: raw id/light renders (4x) -> 64x64 pixel-art cells with hue-shifted 3-tone ramps and a dark own-colour outline.
paint_character(spec, rawdir, outdir) writes cells <anim>_<view>_<f>.png, sheets <anim>.png (3 view rows), preview GIFs and manifest.json."""
import json, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spec as SP

def _srgb(v): return 255 * (12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055)
IDC = {"skin": (1, 0, 0), "hair": (0, 1, 0), "hat": (0, 0, 1), "shirt": (1, 1, 0), "vest": (0, 1, 1), "pants": (1, 0, 1), "boots": (.5, .5, .5), "rod": (1, .5, 0), "band": (1, .5, .5), "net": (.5, 1, 1)}
NAMES = list(IDC)
REF = np.array([[_srgb(c) for c in IDC[n]] for n in NAMES])

def paint(ids_p, light_p, ramps, outl, W=64, H=64, k=4):
    ids = np.array(Image.open(ids_p).convert("RGBA")).astype(float); lt = np.array(Image.open(light_p).convert("RGBA"))[..., :3].astype(float).mean(2)
    solid = ids[..., 3] > 128; lab = np.argmin(((ids[..., None, :3] - REF[None, None]) ** 2).sum(3), axis=2)
    lab_out = np.full((H, W), -1); band = np.zeros((H, W), int)
    for y in range(H):
        for x in range(W):
            s = solid[y * k:(y + 1) * k, x * k:(x + 1) * k]
            if s.sum() < k * k * 0.45: continue
            l = lab[y * k:(y + 1) * k, x * k:(x + 1) * k][s]; lab_out[y, x] = np.bincount(l, minlength=len(NAMES)).argmax()
            v = lt[y * k:(y + 1) * k, x * k:(x + 1) * k][s].mean(); band[y, x] = 0 if v < 120 else (1 if v < 200 else 2)
    img = np.zeros((H, W, 4), np.uint8); sol = lab_out >= 0
    for y in range(H):
        for x in range(W):
            if not sol[y, x]: continue
            n = NAMES[lab_out[y, x]]; edge = False
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                yy, xx = y + dy, x + dx
                if not (0 <= yy < H and 0 <= xx < W) or not sol[yy, xx]: edge = True; break
            img[y, x] = (*(outl[n] if edge else ramps[n][band[y, x]]), 255)
    return Image.fromarray(img)

def paint_character(spec, raw, out):
    os.makedirs(out, exist_ok=True); col = spec["colors"]
    ramps = {n: SP.ramp(col[n if n in col else "hat"]) for n in NAMES}; outl = {n: SP.outline(col[n if n in col else "hat"]) for n in NAMES}
    manifest = {"name": spec["name"], "cell": [64, 64], "anchor": [32, 62], "ppu": 32, "views": list(SP.VIEWS), "mirror_side_for": "the opposite horizontal direction", "anims": {}}
    bg = (70, 105, 80, 255)
    for anim in spec["anims"]:
        n, fps, loop = SP.ANIMS[anim]; manifest["anims"][anim] = {"frames": n, "fps": fps, "loop": loop}
        sheet = Image.new("RGBA", (64 * n, 64 * len(SP.VIEWS)), (0, 0, 0, 0))
        for r, d in enumerate(SP.VIEWS):
            gif = []
            for f in range(n):
                im = paint(f"{raw}/ids_{anim}_{d}_{f}.png", f"{raw}/light_{anim}_{d}_{f}.png", ramps, outl)
                im.save(f"{out}/{anim}_{d}_{f}.png"); sheet.alpha_composite(im, (64 * f, 64 * r))
                c = Image.new("RGBA", (64, 64), bg); c.alpha_composite(im); gif.append(c.resize((384, 384), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
            os.makedirs(f"{out}/preview", exist_ok=True)
            gif[0].save(f"{out}/preview/{anim}_{d}.gif", save_all=True, append_images=gif[1:], duration=int(1000 / fps), loop=0, disposal=2)
        sheet.save(f"{out}/{anim}.png")
    if os.path.exists(f"{raw}/hands.json"):
        manifest["hand_r"] = json.load(open(f"{raw}/hands.json"))
        manifest["hand_r_note"] = "rod hand per [anim][view][frame] as [x, y] metres from the feet anchor in sprite space (x = screen right as drawn, y = up); negate x when the sprite is flipped"
    json.dump(manifest, open(f"{out}/manifest.json", "w"), indent=1)
    return manifest
