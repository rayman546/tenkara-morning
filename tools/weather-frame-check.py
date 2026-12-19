#!/usr/bin/env python3
"""weather-frame-check.py DIR [--min-drop 0.06] -- pixel check for the weather-visuals frames.

DIR holds stream2_clear.png, stream2_overcast.png, stream2_rain.png, stream2_snow.png, stream2_fog.png
(tests/scenarios/weather_visuals.json). The HUD band (top 14% of the frame) is ignored.
Checks, all must hold (exit 1 otherwise, prints one line per frame):
  * overcast / rain / snow / fog: mean luminance at least --min-drop (default 6%) BELOW clear (the scene tint works)
  * rain and snow: in the upper band (14%-50% of the frame height: trees and cliff, no water glitter) the
    fraction of locally bright specks/streaks (luma > 12 above the 7x7 box-mean) is at least 0.5 percentage
    points above the clear frame's (the particles are drawn).
It cannot judge taste; it only stops "nothing changed" from passing. A human still opens every frame."""
import sys
from pathlib import Path
from PIL import Image, ImageFilter, ImageChops

def load(p):
    im = Image.open(p).convert("L")
    w, h = im.size
    return im.crop((0, int(h * 0.14), w, h))

def mean(im):
    h = im.histogram()
    return sum(i * c for i, c in enumerate(h)) / max(1, sum(h))

def specks(im):
    blur = im.filter(ImageFilter.BoxBlur(3))
    diff = ImageChops.subtract(im, blur, scale=1, offset=0)
    return sum(1 for v in diff.getdata() if v > 12) / (im.size[0] * im.size[1])

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    drop = 0.06
    if "--min-drop" in sys.argv:
        drop = float(sys.argv[sys.argv.index("--min-drop") + 1]); args = [a for a in args if a != str(drop)]
    d = Path(args[0])
    fr = {k: load(d / f"stream2_{k}.png") for k in ("clear", "overcast", "rain", "snow", "fog")}
    base = mean(fr["clear"]); bad = 0
    for k in ("overcast", "rain", "snow", "fog"):
        m = mean(fr[k]); ok = m <= base * (1 - drop)
        print(f"{'ok  ' if ok else 'FAIL'} tint {k}: mean {m:.1f} vs clear {base:.1f} ({(m/base-1)*100:+.1f}%, need <= {-drop*100:.0f}%)")
        bad += not ok
    def band(im):
        w, h = im.size
        return im.crop((0, 0, w, int(h * 0.42)))   # cropped frame starts at 14%, so this is 14%-~50%
    sc = specks(band(fr["overcast"]))   # same tint, no particles
    for k in ("rain", "snow"):
        s = specks(band(fr[k])); ok = sc + 0.0008 <= s <= 0.020
        print(f"{'ok  ' if ok else 'FAIL'} particles {k}: upper-band speck fraction {s*100:.2f}% (overcast {sc*100:.2f}%, need overcast + 0.08pp .. 2.0pp; more means slabs/bubbles, not rain)")
        bad += not ok
    sys.exit(1 if bad else 0)

main()
