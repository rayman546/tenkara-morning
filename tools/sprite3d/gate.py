"""Acceptance gate for a built character folder. gate(out_dir, spec, manifest) -> {"pass": bool, "failures": [...], "checked": n}
Checks: every frame file exists and is not blank; figure height and foot row are in range (feet on the ground line); the foot row does not
jitter between frames of one animation; each sheet passes sprite_check against the CHARACTER standard (64x64 cells, palette cap, hard alpha, transparent bg)."""
import os, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, ".."))
import sprite_check as SC
VIEWS = ("front", "back", "side")

def gate(out, spec, manifest):
    std = {**SC.standard(), **SC.standard()["character"]}; hmin, hmax = std["height_px"]; flo, fhi = std["foot_row"]; fails = []; checked = 0
    for anim, info in manifest["anims"].items():
        for v in VIEWS:
            feet = []
            for f in range(info["frames"]):
                p = f"{out}/{anim}_{v}_{f}.png"
                if not os.path.exists(p): fails.append(f"missing {anim}_{v}_{f}.png"); continue
                a = np.array(Image.open(p).convert("RGBA"))[..., 3] > 0; checked += 1
                if not a.any(): fails.append(f"blank {anim}_{v}_{f}.png"); continue
                ys = np.where(a.any(axis=1))[0]; h = ys.max() - ys.min() + 1
                if not hmin <= h <= hmax: fails.append(f"height {h}px out of {hmin}-{hmax} in {anim}_{v}_{f}.png")
                if not flo <= ys.max() <= fhi: fails.append(f"foot_row {ys.max()} out of {flo}-{fhi} in {anim}_{v}_{f}.png")
                feet.append(int(ys.max()))
            lim = std.get("foot_jitter_by_anim", {}).get(anim, std["foot_jitter_max"])
            if feet and max(feet) - min(feet) > lim: fails.append(f"foot jitter {max(feet) - min(feet)}px in {anim}_{v}")
        sp = f"{out}/{anim}.png"
        if os.path.exists(sp):
            r = SC.check(sp, None, std)
            if not r["pass"]: fails += [f"sheet {anim}.png: {x}" for x in r["failures"]]
        else: fails.append(f"missing sheet {anim}.png")
    return {"pass": not fails, "failures": fails, "checked": checked}
