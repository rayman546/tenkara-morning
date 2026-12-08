"""Sprite acceptance test. check(path, ref=None) -> {file, pass, failures[]}; check_path(path_or_dir, ref=None) -> list.
Standard comes from data/sprite_standard.json (cell size, palette limit, silhouette IoU)."""
import json, os
import numpy as np
from PIL import Image

STD_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "sprite_standard.json")

def standard():
    with open(STD_PATH) as f: return json.load(f)

def check(path, ref=None, std=None):
    std = std or standard()
    cw, ch = std["cell"]; fails = []
    im = Image.open(path).convert("RGBA"); a = np.array(im); h, w = a.shape[:2]
    if w % cw or h % ch: fails.append("size_not_cell_multiple")
    alpha = a[..., 3]
    if np.any((alpha != 0) & (alpha != 255)): fails.append("soft_alpha")
    opaque = a[alpha == 255][:, :3]
    if len(opaque) and len(np.unique(opaque, axis=0)) > std["palette_max"]: fails.append("palette_exceeds_%d" % std["palette_max"])
    corners = [alpha[0, 0], alpha[0, -1], alpha[-1, 0], alpha[-1, -1]]
    if any(c != 0 for c in corners): fails.append("background_not_transparent")
    if ref:
        r = Image.open(ref).convert("RGBA")
        if r.size != im.size: r = r.resize(im.size, Image.NEAREST)
        m1 = alpha > 0; m2 = np.array(r)[..., 3] > 0
        union = np.logical_or(m1, m2).sum()
        iou = (np.logical_and(m1, m2).sum() / union) if union else 0.0
        if iou < std["silhouette_iou_min"]: fails.append("silhouette_mismatch")
    return {"file": os.path.basename(path), "pass": not fails, "failures": fails}

def check_path(p, ref=None):
    if os.path.isdir(p):
        return [check(os.path.join(p, f), ref) for f in sorted(os.listdir(p)) if f.lower().endswith(".png")]
    return [check(p, ref)]
