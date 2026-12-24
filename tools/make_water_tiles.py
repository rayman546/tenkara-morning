#!/usr/bin/env python3
"""make-water-tiles: bake the seamless water tiles for the 2026-12-23 water rework (design section 5.3).

  tools/make_water_tiles.py [--out DIR]        default outdir: game/assets/textures/water/

Writes two deterministic, torus-tileable 256x256 RGB PNGs:
  wave_normal.png   tangent-space normal map (flat = 128,128,255) from layered
                    periodic multi-octave waves; analytic gradients, zero seams.
  caustic_foam.png  RGB utility tile: R = seamless cellular/Voronoi caustic web
                    (bright lacy lines), G = seamless fBM foam breakup noise
                    (shoreline collars & stream streaks), B = soft low-frequency
                    flow variation.
Only stdlib + numpy + Pillow. Fully deterministic per SEED.
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUT = REPO_ROOT / "game" / "assets" / "textures" / "water"

SIZE = 256
SEED = 20261223  # baked into the committed assets; never change without re-reading DESIGN.md


# --------------------------------------------------------------------------
# wave_normal.png
# --------------------------------------------------------------------------

def _wave_octaves(rng: np.random.Generator, n_octaves: int = 6
                  ) -> list[tuple[float, int, int, float]]:
    """(amplitude, fx, fy, phase) per octave; integer frequencies keep the tile periodic."""
    octaves: list[tuple[float, int, int, float]] = []
    for j in range(n_octaves):
        fmag = 2 ** j  # 1, 2, 4, 8, 16, 32 -> wavelengths 256..8 px
        fx = int(rng.integers(1, fmag + 1))
        fy = int(rng.integers(1, fmag + 1))
        amp = 1.0 / float(fmag) ** 0.75
        phase = float(rng.uniform(0.0, 2.0 * np.pi))
        octaves.append((amp, fx, fy, phase))
    return octaves


def make_wave_normal() -> np.ndarray:
    """256x256x3 uint8 tangent-space normal map, flat = (128,128,255), seamless.

    Height is a sum of periodic sine octaves with integer lattice frequencies,
    so the tile wraps exactly; gradients are analytic, giving smooth normals at
    every pixel including the edges. Slopes are scaled to a bounded range so
    the map stays unit-like and the mean blue channel stays well above 200.
    """
    rng = np.random.default_rng(SEED)
    u = np.arange(SIZE, dtype=np.float64) / SIZE
    uu, vv = np.meshgrid(u, u, indexing="xy")  # uu along x, vv along y
    dhx = np.zeros((SIZE, SIZE), dtype=np.float64)
    dhy = np.zeros((SIZE, SIZE), dtype=np.float64)
    for amp, fx, fy, phase in _wave_octaves(rng):
        phase_xy = 2.0 * np.pi * (fx * uu + fy * vv) + phase
        dhx += amp * fx * np.cos(phase_xy)
        dhy += amp * fy * np.cos(phase_xy)
    # Bound the slopes (deterministic: normalised by this array's own max).
    gmag = np.sqrt(dhx * dhx + dhy * dhy)
    scale = 0.85 / max(gmag.max(), 1e-9)
    dhx *= scale
    dhy *= scale
    inv = 1.0 / np.sqrt(1.0 + dhx * dhx + dhy * dhy)
    nx = -dhx * inv
    ny = -dhy * inv
    nz = inv
    arr = np.empty((SIZE, SIZE, 3), dtype=np.uint8)
    arr[..., 0] = np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    arr[..., 1] = np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    arr[..., 2] = np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    return arr


# --------------------------------------------------------------------------
# caustic_foam.png
# --------------------------------------------------------------------------

def _periodic_fbm(rng: np.random.Generator, n_octaves: int, base: int
                  ) -> np.ndarray:
    """Seamless band-limited noise: sum of sines with integer frequencies.

    Octave j uses frequencies up to base*2^j with amplitude 2^-j, so the sum
    reads as 1/f fBM. Exact periodicity in both axes -> torus-tileable.
    """
    u = np.arange(SIZE, dtype=np.float64) / SIZE
    uu, vv = np.meshgrid(u, u, indexing="xy")
    out = np.zeros((SIZE, SIZE), dtype=np.float64)
    for j in range(n_octaves):
        fmax = max(1, base * 2 ** j)
        for _ in range(3):  # three random directions per octave
            fx = int(rng.integers(-fmax, fmax + 1))
            fy = int(rng.integers(-fmax, fmax + 1))
            if fx == 0 and fy == 0:
                continue
            phase = float(rng.uniform(0.0, 2.0 * np.pi))
            out += (1.0 / 2 ** j) * np.sin(2.0 * np.pi * (fx * uu + fy * vv) + phase)
    return out


def _normalize01(a: np.ndarray) -> np.ndarray:
    lo = float(a.min())
    hi = float(a.max())
    return (a - lo) / max(hi - lo, 1e-9)


def _caustic_web(rng: np.random.Generator, cells: int = 8) -> np.ndarray:
    """Seamless cellular (Voronoi) edge web: bright where F2-F1 is small.

    Seeds sit on a jittered `cells` x `cells` grid; distances wrap toroidally,
    so the lacy caustic lines cross every edge without a seam.
    """
    cell = SIZE / cells
    # Jittered seed grid; distances wrap toroidally (checked against every
    # seed), so the lacy caustic web crosses every edge without a seam.
    seeds: list[tuple[float, float]] = []
    for iy in range(cells):
        for ix in range(cells):
            seeds.append(((ix + 0.5 + rng.uniform(-0.35, 0.35)) * cell,
                          (iy + 0.5 + rng.uniform(-0.35, 0.35)) * cell))
    px = np.arange(SIZE, dtype=np.float64)[:, None]
    py = np.arange(SIZE, dtype=np.float64)[None, :]
    d1 = np.full((SIZE, SIZE), np.inf)
    d2 = np.full((SIZE, SIZE), np.inf)
    for sx, sy in seeds:
        dx = (px - sx + SIZE / 2) % SIZE - SIZE / 2
        dy = (py - sy + SIZE / 2) % SIZE - SIZE / 2
        d = np.sqrt(dx * dx + dy * dy)
        # Fold the two smallest distances per pixel (d1 <= d2).
        better = d < d1
        d2 = np.where(better, d1, np.minimum(d2, d))
        d1 = np.where(better, d, d1)
    ridge = np.clip(1.0 - (np.sqrt(d2) - np.sqrt(d1)) / 1.6, 0.0, 1.0)
    return ridge * ridge  # thin, bright lacy lines


def make_caustic_foam() -> np.ndarray:
    """256x256x3 uint8 utility tile: R caustic web, G fBM foam, B flow variation."""
    rng = np.random.default_rng(SEED + 1)  # separate stream from the normal map
    web = _caustic_web(rng)
    foam = _normalize01(_periodic_fbm(rng, n_octaves=5, base=2))
    flow = _normalize01(_periodic_fbm(rng, n_octaves=2, base=1))
    arr = np.empty((SIZE, SIZE, 3), dtype=np.uint8)
    arr[..., 0] = np.round(web * 255.0).astype(np.uint8)
    arr[..., 1] = np.round(foam * 255.0).astype(np.uint8)
    arr[..., 2] = np.round(flow * 255.0).astype(np.uint8)
    return arr


# --------------------------------------------------------------------------
# main
# --------------------------------------------------------------------------

def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT,
                        help="directory to write the PNG tiles into")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for name, arr in (("wave_normal", make_wave_normal()),
                      ("caustic_foam", make_caustic_foam())):
        out_path = args.out / f"{name}.png"
        Image.fromarray(arr, "RGB").save(out_path)
        print(f"wrote {out_path}")


if __name__ == "__main__":
    main()