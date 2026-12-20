"""Gamma-lift GLB base-colour textures so their mean luminance matches a target (normally the source image's).

Image-to-3D bakes come out darker than their source (TRELLIS ~1/3, OmniPart up to 40%), unseen faces worst. One POOLED
gamma is solved over every texel of every image and applied to all of them, so a multi-part GLB (OmniPart: one image per
part) keeps its internal contrast (iron stays darker than wood). Pure black atlas padding is left alone.
2026-12-19: the first version lifted images[0] only, which brightened an OmniPart rack's frame and left its rods dark.
"""
from __future__ import annotations

from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

from . import glbio


def source_mean(cutout: Path) -> float:
    """Mean luminance of the opaque pixels of an RGBA cutout (or of a plain RGB image)."""
    im = np.asarray(Image.open(cutout).convert("RGBA")).astype(np.float64) / 255.0
    sel = im[..., 3] > 0.5
    if not sel.any():
        raise ValueError(f"{cutout}: no opaque pixels")
    return float(im[..., :3].mean(2)[sel].mean())


def solve_gamma(textures: list[np.ndarray], target: float) -> float:
    lum = np.concatenate([t.mean(2).ravel() for t in textures])
    used = lum[lum > 0.02]
    if used.size == 0:
        return 1.0
    lo, hi = 0.2, 1.0       # gamma <= 1 brightens; never darken (gamma > 1) a texture that is already bright enough
    if (used ** 1.0).mean() >= target:
        return 1.0
    for _ in range(40):
        g = (lo + hi) / 2
        if (used ** g).mean() > target:
            lo = g
        else:
            hi = g
    return round((lo + hi) / 2, 4)


def lift_glb(src: Path, dst: Path, *, target_mean: float | None = None, gamma: float | None = None) -> dict[str, Any]:
    """Write dst with every image lifted. Give target_mean (solve a pooled gamma) or an explicit gamma."""
    j, binc = glbio.read_glb(src)
    tex = glbio.load_textures(j, binc)
    before = glbio.texture_stats(tex)
    if gamma is None:
        gamma = solve_gamma(tex, target_mean) if target_mean is not None else 1.0
    if not tex or gamma == 1.0:
        dst.write_bytes(Path(src).read_bytes())
        return {"gamma": gamma, "before": before, "after": before}
    new = {}
    lifted = []
    for i, t in enumerate(tex):
        out = np.where(t > 0.02, np.power(np.clip(t, 0, 1), gamma), t)
        lifted.append(out)
        new[i] = glbio.png_bytes(out)
    j, binc = glbio.replace_images(j, binc, new)
    glbio.write_glb(dst, j, binc)
    return {"gamma": gamma, "before": before, "after": glbio.texture_stats(lifted)}
