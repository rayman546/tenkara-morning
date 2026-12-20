"""CLI and logic for tools/part-masks."""
from __future__ import annotations

import argparse
import json
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

PALETTE = [(230, 60, 50), (50, 140, 230), (60, 190, 90), (240, 190, 40), (180, 90, 215), (40, 200, 200), (240, 130, 50), (150, 150, 150)]


def key_background(rgb: np.ndarray, lum_min: float = 178, sat_max: float = 26) -> np.ndarray:
    """Border flood fill over bright low-saturation pixels. Returns True where background."""
    a = rgb.astype(int)
    h, w, _ = a.shape
    cand = ((a.max(2) - a.min(2)) < sat_max) & (a.mean(2) > lum_min)
    bg = np.zeros((h, w), bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and cand[ny, nx] and not bg[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))
    return bg


def grow(mask: np.ndarray, n: int) -> np.ndarray:
    for _ in range(n):
        mask = mask | np.roll(mask, 1, 0) | np.roll(mask, -1, 0) | np.roll(mask, 1, 1) | np.roll(mask, -1, 1)
    return mask


def _shape(clause: dict[str, Any], h: int, w: int) -> np.ndarray:
    yy, xx = np.mgrid[0:h, 0:w]
    if "rect" in clause:
        x0, y0, x1, y1 = clause["rect"]
        return (xx >= x0) & (xx <= x1) & (yy >= y0) & (yy <= y1)
    if "polygon" in clause:
        im = Image.new("L", (w, h), 0)
        ImageDraw.Draw(im).polygon([tuple(p) for p in clause["polygon"]], fill=1)
        return np.asarray(im).astype(bool)
    if "strip" in clause:
        s = clause["strip"]
        cx = s["x0"] - s["slope"] * (yy - s["y0"])
        m = np.abs(xx - cx) <= s["half_width"]
        if "y_range" in s:
            m &= (yy >= s["y_range"][0]) & (yy <= s["y_range"][1])
        return m
    return np.ones((h, w), bool)


def _one_color(c: dict[str, Any], rgb: np.ndarray) -> np.ndarray:
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    m = np.ones(r.shape, bool)
    for chan, arr in (("r", r), ("g", g), ("b", b)):
        if chan in c:
            m &= (arr >= c[chan][0]) & (arr <= c[chan][1])
    if "rb_min" in c:
        m &= (r - b) >= c["rb_min"]
    if "gb_min" in c:
        m &= (g - b) >= c["gb_min"]
    if "rg_absmax" in c:
        m &= np.abs(r - g) <= c["rg_absmax"]
    return m


def _color(clause: dict[str, Any], rgb: np.ndarray) -> np.ndarray:
    """clause["color"]: one rule (dict, all conditions ANDed) or a list of rules (ORed)."""
    c = clause.get("color")
    if not c:
        return np.ones(rgb.shape[:2], bool)
    rules = c if isinstance(c, list) else [c]
    m = np.zeros(rgb.shape[:2], bool)
    for rule in rules:
        m |= _one_color(rule, rgb)
    if clause.get("grow_color"):
        m = grow(m, int(clause["grow_color"]))
    return m


def build(spec: dict[str, Any], base_dir: Path) -> tuple[np.ndarray, np.ndarray, np.ndarray, dict[str, int]]:
    """Returns (rgb uint8, foreground bool, labels uint8, counts by part name)."""
    rgb = np.asarray(Image.open(base_dir / spec["image"]).convert("RGB"))
    h, w, _ = rgb.shape
    bgspec = spec.get("background", {})
    bg = key_background(rgb, bgspec.get("lum_min", 178), bgspec.get("sat_max", 26))
    pk = bgspec.get("pockets")
    if pk:
        a = rgb.astype(int)
        pocket = ((a.max(2) - a.min(2)) < pk.get("sat_max", 40)) & (a.mean(2) > pk.get("lum_min", 150))
        yy, xx = np.mgrid[0:h, 0:w]
        for x0, y0, x1, y1 in pk.get("keep_rects", []):
            pocket &= ~((xx >= x0) & (xx <= x1) & (yy >= y0) & (yy <= y1))
        bg |= pocket
    fg = ~bg
    labels = np.zeros((h, w), np.uint8)
    base_id = None
    for part in spec["parts"]:
        if part.get("base"):
            base_id = part["id"]
            continue
        m = np.zeros((h, w), bool)
        for clause in part.get("where", []):
            cm = _shape(clause, h, w) & _color(clause, rgb)
            if clause.get("grow"):
                cm = grow(cm, int(clause["grow"]))
            m |= cm
        labels[m & fg] = part["id"]
    if base_id is not None:
        labels[fg & (labels == 0)] = base_id
    counts = {p["name"]: int((labels == p["id"]).sum()) for p in spec["parts"]}
    return rgb, fg, labels, counts


def run(spec_path: Path, out_dir: Path | None) -> int:
    spec = json.loads(spec_path.read_text(encoding="utf-8"))
    ids = [p["id"] for p in spec["parts"]]
    if len(set(ids)) != len(ids) or any((not isinstance(i, int)) or i < 1 or i > 255 for i in ids):
        print("FAIL part ids must be unique integers in 1..255")
        return 1
    rgb, fg, labels, counts = build(spec, spec_path.parent)
    out = out_dir or spec_path.parent / "masks"
    out.mkdir(parents=True, exist_ok=True)
    name = spec["name"]
    Image.fromarray(np.dstack([rgb, (fg * 255).astype(np.uint8)]), "RGBA").save(out / f"{name}_rgba.png")
    Image.fromarray(labels).save(out / f"{name}_labels.png")
    prev = rgb.copy().astype(float)
    for p in spec["parts"]:
        col = np.array(PALETTE[(p["id"] - 1) % len(PALETTE)], float)
        sel = labels == p["id"]
        prev[sel] = prev[sel] * 0.35 + col * 0.65
    prev[~fg] = (40, 40, 40)
    Image.fromarray(prev.astype(np.uint8)).save(out / f"{name}_labels_preview.png")
    empty = [n for n, c in counts.items() if c == 0]
    report = {"ok": not empty, "name": name, "counts": counts, "empty_parts": empty, "size": [rgb.shape[1], rgb.shape[0]]}
    (out / f"{name}_masks.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("PART-MASKS " + json.dumps(report))
    return 0 if report["ok"] else 1


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(prog="part-masks", description=__doc__)
    ap.add_argument("spec")
    ap.add_argument("--out")
    a = ap.parse_args(argv)
    try:
        return run(Path(a.spec).resolve(), Path(a.out).resolve() if a.out else None)
    except (KeyError, FileNotFoundError, json.JSONDecodeError) as exc:
        print(f"FAIL {type(exc).__name__}: {exc}")
        return 1
