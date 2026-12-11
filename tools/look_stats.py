#!/usr/bin/env python3
"""Measure how a frame's tones compare with the HD-2D references (crew check tool).

    python3 tools/look_stats.py shots/x/a.png shots/x/b.png [--min-std 45] [--min-bright 1.5]
                                [--min-dark 15] [--min-sat 100]

Per frame (HUD strips at the top and bottom 8% are skipped):
  std     spread of brightness (0-255 luminance standard deviation): contrast
  bright  % of pixels with luminance >= 200: sun highlights, glints
  dark    % of pixels with luminance < 40: deep shadows
  sat     mean HSV saturation (0-255)
  mean    mean luminance (shown, not checked)

Octopath reference frames (tenkara-reference/octopath, 2026-12-11): std 59-69, bright 2.5-13.5%,
dark 27-54%, sat 91-150. m5 frames before tuning: std ~32, bright 0.1-0.2%, dark ~9%, sat 90-95.
Exit 1 if any frame misses a minimum given on the command line.

Ground texture detail (is a surface textured or one flat colour?):
    python3 tools/look_stats.py frame.png --detail-box x0,y0,x1,y1 [--detail-box ...] --min-detail 4
  detail = mean |luminance - 7 px box blur| inside the box. Flat colour and smooth light/shadow ramps read ~0;
  a shadow EDGE crossing the box adds a little, so pick boxes in open sunlit ground.

Sprite halo (bloom bleeding around a character):
    python3 tools/look_stats.py frame.png --halo-box x0,y0,x1,y1 --max-halo 10
  x0,y0,x1,y1 is the sprite's bounding box in frame pixels. halo = mean luminance of two strips just
  outside the box (4-22 px left/right) minus two strips further out (59-77 px), over the middle third of
  the box's height. No bloom ~0. golden_stream_idle angler box 767,330,833,543: main 6.6, m5 tone pass 33.2.
  CAUTION (2026-12-11): a sprite's own shadow or a lighting ramp beside it also reads as 'halo' (a
  glow-free frame measured 13.5 once the angler's shadow fell into the far-left strip). Confirm by eye,
  or measure against a render with the sprite hidden. --halo-box is repeatable (e.g. one per rock: a rock
  that blooms into the dark water beside it reads high; m5 water rocks -2.4/-0.4, m6 first pass 9.1/7.3).

Large soft patches (does the ground vary at the metre scale, or is it one even carpet?):
    python3 tools/look_stats.py frame.png --patch-box x0,y0,x1,y1 [--patch-box ...] --min-patch 10
  patch = std of luminance after a 25 px box blur (kills the texel grain), minus the best-fit plane (kills the
  vignette / light ramp), inside the box. Even carpet ~4-5 (m5 flat ground 3.5-5, m6 first pass 4.5-8.7);
  OT2 grass shelf 11.3, zoom_106 sand bank 25.8. Pick boxes of open ground with no sprite, shadow or prop.

Patches over a whole strip of open ground (preferred over --patch-box; seed luck cannot move it):
    python3 tools/look_stats.py frame.png --strip-box 360,560,1260,690 --min-strip 9
  strip = like patch, but the 25 px blur is detrended with a QUADRATIC surface, which removes the vignette's
  curved falloff over a wide box. Calibrated 2026-12-11 on 360,560,1260,690: m5 flat ground 3.3, m6 even
  carpet 5-6, m6 polish WIP 8-9 (faint zones), OT2 grass shelf 14.5.

Tone inside a box (is a rock bleached?):
    python3 tools/look_stats.py frame.png --tone-box x0,y0,x1,y1 [--tone-box ...] --max-p90 215
  prints mean and 90th-percentile luminance inside the box; --max-p90 fails a box whose p90 is above it.
"""
import argparse
import sys

from PIL import Image, ImageChops, ImageFilter, ImageStat


def stats(path: str) -> dict:
    im = Image.open(path).convert("RGB")
    w, h = im.size
    im = im.crop((0, int(h * 0.08), w, int(h * 0.92)))
    lum = im.convert("L")
    hist = lum.histogram()
    n = sum(hist)
    return {
        "std": ImageStat.Stat(lum).stddev[0],
        "bright": 100.0 * sum(hist[200:]) / n,
        "dark": 100.0 * sum(hist[:40]) / n,
        "sat": ImageStat.Stat(im.convert("HSV")).mean[1],
        "mean": ImageStat.Stat(lum).mean[0],
    }


def halo(path: str, box) -> float:
    lum = Image.open(path).convert("L")
    x0, y0, x1, y1 = box
    t = (y1 - y0) // 3
    ya, yb = y0 + t, y1 - t
    m = lambda a, b: ImageStat.Stat(lum.crop((a, ya, b, yb))).mean[0]
    near = (m(x0 - 22, x0 - 4) + m(x1 + 4, x1 + 22)) / 2
    far = (m(x0 - 77, x0 - 59) + m(x1 + 59, x1 + 77)) / 2
    return near - far


def detail(path: str, box) -> float:
    """Fine texture inside box: mean |luminance - its 7 px box blur|. Flat colour and smooth light ramps ~0."""
    lum = Image.open(path).convert("L").crop(tuple(box))
    return ImageStat.Stat(ImageChops.difference(lum, lum.filter(ImageFilter.BoxBlur(3)))).mean[0]


def patch(path: str, box, r: int = 12) -> float:
    """Low-frequency variation inside box: std of a (2r+1) px box blur after removing the best-fit plane."""
    import numpy as np
    a = np.asarray(Image.open(path).convert("L").crop(tuple(box)).filter(ImageFilter.BoxBlur(r)), float)
    a = a[r:-r, r:-r]
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    m = np.c_[xx.ravel(), yy.ravel(), np.ones(h * w)]
    c, *_ = np.linalg.lstsq(m, a.ravel(), rcond=None)
    return float((a.ravel() - m @ c).std())


def strip(path: str, box, r: int = 12) -> float:
    """Metre-scale variation over a wide box: std of a (2r+1) px box blur after removing a quadratic surface."""
    import numpy as np
    a = np.asarray(Image.open(path).convert("L").crop(tuple(box)).filter(ImageFilter.BoxBlur(r)), float)
    a = a[r:-r, r:-r]
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    x, y = xx.ravel() / w, yy.ravel() / h
    m = np.c_[np.ones_like(x), x, y, x * x, y * y, x * y]
    c, *_ = np.linalg.lstsq(m, a.ravel(), rcond=None)
    return float((a.ravel() - m @ c).std())


def tone(path: str, box) -> tuple:
    """(mean, p90) luminance inside box."""
    hist = Image.open(path).convert("L").crop(tuple(box)).histogram()
    n = sum(hist)
    mean = sum(i * c for i, c in enumerate(hist)) / n
    acc = 0
    for i, c in enumerate(hist):
        acc += c
        if acc >= 0.9 * n:
            return mean, i
    return mean, 255


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("frames", nargs="+")
    for k in ("std", "bright", "dark", "sat"):
        ap.add_argument(f"--min-{k}", type=float, default=None)
    ap.add_argument("--halo-box", action="append", default=[],
                    help="x0,y0,x1,y1 of a sprite or rock: report the bloom halo around it (repeatable)")
    ap.add_argument("--max-halo", type=float, default=None)
    ap.add_argument("--detail-box", action="append", default=[],
                    help="x0,y0,x1,y1 of a ground/rock area: report its fine texture detail (repeatable)")
    ap.add_argument("--min-detail", type=float, default=None)
    ap.add_argument("--patch-box", action="append", default=[],
                    help="x0,y0,x1,y1 of open ground: report its large soft patch variation (repeatable)")
    ap.add_argument("--min-patch", type=float, default=None)
    ap.add_argument("--strip-box", action="append", default=[],
                    help="x0,y0,x1,y1 wide strip of open ground: report metre-scale variation (repeatable)")
    ap.add_argument("--min-strip", type=float, default=None)
    ap.add_argument("--max-bright", type=float, default=None, help="fail a frame whose bright %% is above this")
    ap.add_argument("--tone-box", action="append", default=[],
                    help="x0,y0,x1,y1: report mean and p90 luminance inside it (repeatable)")
    ap.add_argument("--max-p90", type=float, default=None)
    a = ap.parse_args()
    dboxes = [tuple(int(v) for v in d.split(",")) for d in a.detail_box]
    hboxes = [tuple(int(v) for v in d.split(",")) for d in a.halo_box]
    pboxes = [tuple(int(v) for v in d.split(",")) for d in a.patch_box]
    sboxes = [tuple(int(v) for v in d.split(",")) for d in a.strip_box]
    tboxes = [tuple(int(v) for v in d.split(",")) for d in a.tone_box]
    ok = True
    for f in a.frames:
        s = stats(f)
        misses = [f"{k} {s[k]:.1f} < {getattr(a, 'min_' + k)}" for k in ("std", "bright", "dark", "sat")
                  if getattr(a, "min_" + k) is not None and s[k] < getattr(a, "min_" + k)]
        print(f"{f}: std={s['std']:.1f} bright={s['bright']:.1f}% dark={s['dark']:.1f}% sat={s['sat']:.1f} "
              f"mean={s['mean']:.1f}" + (f"  MISS: {'; '.join(misses)}" if misses else "  ok"))
        for hb in hboxes:
            hv = halo(f, hb)
            bad = a.max_halo is not None and hv > a.max_halo
            print(f"  halo around {','.join(map(str, hb))}: {hv:.1f}" + (f"  MISS: > {a.max_halo}" if bad else ""))
            misses = misses + (["halo"] if bad else [])
        for pb in pboxes:
            pv = patch(f, pb)
            bad = a.min_patch is not None and pv < a.min_patch
            print(f"  patch in {','.join(map(str, pb))}: {pv:.2f}" + (f"  MISS: < {a.min_patch}" if bad else ""))
            misses = misses + (["patch"] if bad else [])
        if a.max_bright is not None and s["bright"] > a.max_bright:
            print(f"  bright {s['bright']:.1f}% MISS: > {a.max_bright} (washed out)")
            misses = misses + ["bright-max"]
        for sb in sboxes:
            sv = strip(f, sb)
            bad = a.min_strip is not None and sv < a.min_strip
            print(f"  strip in {','.join(map(str, sb))}: {sv:.2f}" + (f"  MISS: < {a.min_strip}" if bad else ""))
            misses = misses + (["strip"] if bad else [])
        for tb in tboxes:
            mv, p90 = tone(f, tb)
            bad = a.max_p90 is not None and p90 > a.max_p90
            print(f"  tone in {','.join(map(str, tb))}: mean {mv:.0f} p90 {p90}" + (f"  MISS: p90 > {a.max_p90}" if bad else ""))
            misses = misses + (["tone"] if bad else [])
        for db in dboxes:
            dv = detail(f, db)
            bad = a.min_detail is not None and dv < a.min_detail
            print(f"  detail in {','.join(map(str, db))}: {dv:.2f}" + (f"  MISS: < {a.min_detail}" if bad else ""))
            misses = misses + (["detail"] if bad else [])
        ok = ok and not misses
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
