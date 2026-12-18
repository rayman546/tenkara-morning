#!/usr/bin/env python3
"""Generic character build pipeline: chop -> normalize -> palette -> manifest, plus hands.

Everything is configured by one JSON file; no character-specific names or paths.
Run as ``tools/char-build <stage> <config.json> [--chop|--write]``; see tools/anim-chop for
the placement rule this reproduces generically (bottom opaque row = anchor_y - 1,
upper-45% bbox centre x = anchor_x).
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
from typing import Optional
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
SPRITE_KIT = Path(os.environ.get("SPRITE_KIT_DIR") or Path.home() / "Projects" / "sprite-kit")
ASEPRITE = Path(os.environ.get("ASEPRITE") or Path.home() / ".local" / "bin" / "aseprite")

REQUIRED_KEYS = ("name", "out", "cell", "anchor", "ppu", "views", "anims")

HAND_R_NOTE = ("rod hand per [anim][view][frame] as [x, y] metres from the feet anchor "
               "in sprite space (x = screen right as drawn, y = up); "
               "negate x when the sprite is flipped")


def die(msg: str) -> None:
    print("char-build: " + msg, file=sys.stderr)
    sys.exit(1)


def _pair(v, what: str):
    if not (isinstance(v, (list, tuple)) and len(v) == 2 and all(isinstance(n, int) for n in v)):
        die("%s must be [x, y] integers, got %r" % (what, v))
    return v


def load_config(path: str) -> dict:
    p = Path(path)
    if not p.is_file():
        die("config not found: %s" % p)
    try:
        cfg = json.loads(p.read_text())
    except ValueError as e:
        die("config is not valid JSON: %s" % e)
    for k in REQUIRED_KEYS:
        if k not in cfg:
            die("config missing key %r" % k)
    cw, ch = _pair(cfg["cell"], "cell")
    cfg["cell"] = (cw, ch)
    cfg["anchor"] = tuple(_pair(cfg["anchor"], "anchor"))
    if not isinstance(cfg["ppu"], int) or cfg["ppu"] <= 0:
        die("ppu must be a positive integer")
    if not isinstance(cfg["views"], list) or not cfg["views"]:
        die("views must be a non-empty list")
    if not isinstance(cfg["anims"], dict) or not cfg["anims"]:
        die("anims must be a non-empty object")
    for name, a in cfg["anims"].items():
        if not (isinstance(a, dict) and isinstance(a.get("frames"), int) and a["frames"] > 0):
            die("anims.%s.frames must be a positive integer" % name)
    cfg["_cfg_dir"] = p.parent
    cfg["src"] = Path(cfg["src"]).expanduser() if cfg.get("src") else p.parent
    cfg["out"] = Path(cfg["out"]).expanduser()
    cfg["out"].mkdir(parents=True, exist_ok=True)
    return cfg


def frame_name(anim: str, view: str, i: int) -> str:
    return "%s_%s_%d.png" % (anim, view, i)


LUMA_W = (0.299, 0.587, 0.114)  # ITU-R BT.601


def _opaque_pixels(im: Image.Image) -> np.ndarray:
    """RGB of the opaque pixels of an RGBA image, flattened to (n, 3)."""
    arr = np.asarray(im).astype(float)
    opaque = arr[..., 3] > 0
    if not opaque.any():
        return np.empty((0, 3))
    return arr[opaque][:, :3]


def _lumas(px: np.ndarray) -> np.ndarray:
    """BT.601 luma of (n, 3) RGB rows."""
    return (px * np.array(LUMA_W)).sum(axis=1)


def _clamp_ratio(r: float) -> float:
    return min(1.30, max(0.85, r))


def _tone_ratios(cfg: dict, anim: str, view: str, frames: list):
    """Scale factor(s) matching this anim+view to the ref anims', clamped 0.85..1.30.

    Medians are over ALL pooled opaque pixels of the frames, not per-frame medians.
    Mode "luma" (default) returns one float ratio; mode "rgb" returns one ratio per
    colour channel (median R, G, B, ref anims vs this anim, same view) as a (3,) array.
    """
    tone = cfg.get("tone_match") or {}
    refs = list(tone.get("ref_anims") or [])
    if anim not in list(tone.get("anims") or []) or not refs:
        return None
    mode = tone.get("mode", "luma")
    ref_vals, tgt_vals = [], []
    for ra in refs:
        if ra not in cfg["anims"]:
            die("normalize: tone_match.ref_anims names unknown anim %r" % ra)
        for j in range(cfg["anims"][ra]["frames"]):
            ref_vals.append(_opaque_pixels(Image.open(cfg["src"] / frame_name(ra, view, j)).convert("RGBA")))
    for im in frames:
        tgt_vals.append(_opaque_pixels(im))
    ref_all, tgt_all = np.concatenate(ref_vals), np.concatenate(tgt_vals)
    if not ref_all.size or not tgt_all.size:
        print("normalize: tone_match: no opaque pixels for %s_%s, ratio skipped"
              % (anim, view), file=sys.stderr)
        return None
    if mode == "rgb":
        ratios = np.ones(3)
        for c in range(3):
            ref_c, tgt_c = float(np.median(ref_all[:, c])), float(np.median(tgt_all[:, c]))
            if tgt_c > 0:
                ratios[c] = _clamp_ratio(ref_c / tgt_c)
        return ratios
    return _clamp_ratio(float(np.median(_lumas(ref_all))) / float(np.median(_lumas(tgt_all))))


def _scale_rgb(im: Image.Image, ratio) -> Image.Image:
    """Multiply RGB by a scalar or per-channel (3,) ratio (clip 0..255), alpha untouched."""
    arr = np.array(im)
    arr[..., :3] = np.clip(np.round(arr[..., :3].astype(float) * np.asarray(ratio, dtype=float)),
                           0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def place(im: Image.Image, cell, anchor) -> Image.Image:
    """Crop to bbox and place on the cell: bottom opaque row = anchor_y-1, upper-45% bbox centre x = anchor_x."""
    cw, ch = cell
    ax, ay = anchor
    im = im.crop(im.getbbox())
    a = np.array(im)[..., 3] > 0
    _, xs = np.nonzero(a[: max(1, int(im.height * 0.45))])
    cx = (int(xs.min()) + int(xs.max())) / 2.0  # bbox midpoint, not the mean (asymmetric sprites)
    out = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    out.alpha_composite(im, (int(round(ax - cx)), ay - im.height))
    return out


def hard_alpha_bin(a: np.ndarray) -> np.ndarray:
    return np.where(a >= 128, 255, 0).astype(np.uint8)


def clear_out(out: Path, src: Optional[Path] = None) -> None:
    """Remove every pre-existing entry (files AND subdirectories) from the output dir,
    EXCEPT committed ``*.import`` sidecars (R2d: a rebuild wiped all 250 of them).

    Stale build leftovers (preview/ dirs, spec.json, old sheets, stale frames) must not
    survive into a fresh build. Safety guard: refuse to clean if out resolves
    to "/", the home dir, the repo root (or an ancestor of it), is a parent of cwd/src,
    or is empty/"."/"/"/"~". Checks run on the resolved path so symlinks and odd
    literals cannot slip past.
    """
    if str(out) in ("", ".", "~", "/"):
        die("clear_out: refusing to clean ambiguous path %r" % str(out))
    rp = out.resolve()
    root_rp = ROOT.resolve()
    home_rp = Path.home().resolve()
    if rp == Path("/"):
        die("clear_out: refusing to clean filesystem root")
    if rp == home_rp:
        die("clear_out: refusing to clean home directory %s" % rp)
    if rp == root_rp or rp in root_rp.parents:
        die("clear_out: refusing to clean repo root or an ancestor of it: %s" % rp)
    for base in [Path.cwd().resolve()] + ([Path(src).resolve()] if src else []):
        if rp != base and rp in base.parents:
            die("clear_out: refusing to clean %s: it is a parent of %s" % (out, base))
    if not rp.is_dir():
        return  # fresh out path: nothing stale to remove
    n = 0
    for p in sorted(rp.iterdir()):
        if p.name.endswith(".import"):
            continue  # committed Godot import sidecars survive rebuilds (R2d)
        if p.is_dir() and not p.is_symlink():
            shutil.rmtree(p)
        else:
            p.unlink()
        n += 1
    if n:
        print("normalize: cleared %d stale entr(y/ies) from %s" % (n, out))


def _magenta_mask(a: np.ndarray) -> np.ndarray:
    """Flat-magenta background mask (same rule as tools/sheet-chop)."""
    r = a[..., 0].astype(int)
    g = a[..., 1].astype(int)
    b = a[..., 2].astype(int)
    return (r > 120) & (b > 120) & (g < np.minimum(r, b) - 60) & (np.abs(r - b) < 90)


def _components(mask: np.ndarray):
    """4-connected components of True pixels -> list of (x0, y0, x1, y1, area)."""
    h, w = mask.shape
    seen = np.zeros((h, w), bool)
    out = []
    for y0 in range(h):
        for x0 in range(w):
            if not mask[y0, x0] or seen[y0, x0]:
                continue
            q = deque([(y0, x0)])
            seen[y0, x0] = True
            xs, ys, n = [x0], [y0], 0
            while q:
                y, x = q.popleft()
                n += 1
                for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                    if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True
                        q.append((yy, xx))
                        xs.append(xx)
                        ys.append(yy)
            out.append((min(xs), min(ys), max(xs), max(ys), n))
    return out


def _sheet_chop_sprites(sheet: Path, frames: int, pixel_width: int):
    """Cut a sheet with tools/sheet-chop (--canvas trim, forced pixel width).

    Returns the list of RGBA sprites, or None when sheet-chop cannot cut them cleanly
    (not found / wrong count / degenerate sliver). sheet-chop's fringe-clean erodes
    "pinkish" edge pixels twice, which destroys subjects whose colour reads magenta-ish
    (e.g. pure reds); tools/sheet-chop is not ours to change, so chop falls back to the
    direct magenta cut below in that case.
    """
    sheet_chop = ROOT / "tools" / "sheet-chop"
    if not sheet_chop.is_file():
        return None
    names = ["f%d" % i for i in range(frames)]
    with tempfile.TemporaryDirectory(prefix="charbuild_") as tmp:
        res = subprocess.run(
            [sys.executable, str(sheet_chop), str(sheet), "--names", ",".join(names),
             "--out", tmp, "--canvas", "trim", "--pixel-width", str(pixel_width)],
            capture_output=True, text=True)
        if res.returncode != 0:
            return None
        try:
            got = json.loads(res.stdout)["sprites"]
        except (ValueError, KeyError):
            return None
        if len(got) != frames or not all(s.get("ok") for s in got):
            return None
        ims = []
        for i in range(frames):
            p = Path(got[i].get("path", ""))
            if not p.is_file():
                return None
            im = Image.open(p).convert("RGBA")
            im.load()
            bb = im.getbbox()
            if bb is None or (bb[2] - bb[0]) < 3 or (bb[3] - bb[1]) < 3:
                return None  # degenerate sliver: fringe-clean ate the subject
            ims.append(im)
        return ims


def _cut_frames(sheet_path: Path, want: int):
    """Direct magenta cut (fallback when tools/sheet-chop cannot cut the sheet cleanly)."""
    img = Image.open(sheet_path).convert("RGB")
    fg = ~_magenta_mask(np.asarray(img))
    boxes = [b for b in _components(fg) if b[4] >= 8]
    boxes.sort(key=lambda b: (b[1] + b[3]) / 2)
    rows, cur = [], []
    for b in boxes:
        cy = (b[1] + b[3]) / 2
        if cur and abs(cy - (cur[-1][1] + cur[-1][3]) / 2) > (cur[-1][3] - cur[-1][1]) * 0.6:
            rows.append(cur)
            cur = []
        cur.append(b)
    if cur:
        rows.append(cur)
    ordered = [b for r in rows for b in sorted(r, key=lambda b: b[0])]
    if len(ordered) != want:
        print("chop: warning: found %d subjects on %s, expected %d"
              % (len(ordered), sheet_path.name, want), file=sys.stderr)
    rgb = np.asarray(img)
    crops = []
    for x0, y0, x1, y1, _n in ordered[:want]:
        crop = img.crop((x0, y0, x1 + 1, y1 + 1)).convert("RGBA")
        arr = np.array(crop)
        arr[..., 3] = np.where(_magenta_mask(arr[..., :3]), 0, 255).astype(np.uint8)
        crops.append(Image.fromarray(arr, "RGBA"))
    return crops


def cmd_chop(cfg: dict) -> None:
    strips = cfg.get("strips") or []
    if not strips:
        die("chop: config has no strips")
    cfg["src"].mkdir(parents=True, exist_ok=True)
    total = 0
    for st in strips:
        for k in ("file", "anim", "view", "first", "frames"):
            if k not in st:
                die("chop: strip missing key %r" % k)
        pw = st.get("pixel_width", 1)
        crops = _sheet_chop_sprites(Path(st["file"]).expanduser(), st["frames"], pw)
        if crops is None:
            print("chop: warning: sheet-chop could not cleanly cut %s; using direct magenta cut"
                  % Path(st["file"]).name, file=sys.stderr)
            crops = _cut_frames(Path(st["file"]).expanduser(), st["frames"])
        heights = []
        for i, im in enumerate(crops):
            heights.append(im.crop(im.getbbox()).height)
            place(im, cfg["cell"], cfg["anchor"]).save(
                cfg["src"] / frame_name(st["anim"], st["view"], st["first"] + i))
            total += 1
        print("chop: %s_%s %d frames -> %s (heights %s)"
              % (st["anim"], st["view"], len(crops), cfg["src"], heights))
    print("chop: %d frame(s) written" % total)


def cmd_normalize(cfg: dict) -> None:
    cell, anchor = cfg["cell"], cfg["anchor"]
    th = cfg["target_height_px"]
    if not isinstance(th, int) or th <= 0:
        die("normalize: target_height_px must be a positive integer")
    clear_out(cfg["out"], cfg.get("src"))
    n = 0
    for anim, a in cfg["anims"].items():
        for view in cfg["views"]:
            frames = [Image.open(cfg["src"] / frame_name(anim, view, i)).convert("RGBA")
                      for i in range(a["frames"])]
            ratios = _tone_ratios(cfg, anim, view, frames)
            if ratios is not None:
                frames = [_scale_rgb(im, ratios) for im in frames]
            heights = [im.crop(im.getbbox()).height for im in frames]
            f = float(th) / max(heights)
            for i, im in enumerate(frames):
                bb = im.crop(im.getbbox())
                w, h = max(1, round(bb.width * f)), max(1, round(bb.height * f))
                im = bb.resize((w, h), Image.NEAREST)
                arr = np.array(im)
                arr[..., 3] = hard_alpha_bin(arr[..., 3])
                im = Image.fromarray(arr, "RGBA")
                place(im, cell, anchor).save(cfg["out"] / frame_name(anim, view, i))
                n += 1
            print("normalize: %s_%s scale %.3f (src heights %s -> %d px target)"
                  % (anim, view, f, heights, th))
    print("normalize: %d frame(s) written to %s" % (n, cfg["out"]))


def _require(cond: bool, msg: str) -> None:
    if not cond:
        die(msg)


def cmd_palette(cfg: dict) -> None:
    mkpalette = SPRITE_KIT / "mkpalette.py"
    sprite_sh = SPRITE_KIT / "sprite.sh"
    snap_lua = ROOT / "tools" / "char-snap.lua"
    _require(SPRITE_KIT.is_dir(), "palette: sprite-kit not found at %s" % SPRITE_KIT)
    _require(mkpalette.is_file(), "palette: %s missing" % mkpalette)
    _require(sprite_sh.is_file(), "palette: %s missing" % sprite_sh)
    _require(ASEPRITE.is_file(), "palette: aseprite not found at %s (set ASEPRITE or install Aseprite)" % ASEPRITE)
    _require(snap_lua.is_file(), "palette: %s missing" % snap_lua)
    pngs = sorted(cfg["out"].glob("*.png"))
    _require(pngs, "palette: no PNGs in %s (run normalize first)" % cfg["out"])
    k = cfg["palette_colors"]
    pal_out = Path(cfg["palette_out"]).expanduser()
    pal_out.parent.mkdir(parents=True, exist_ok=True)
    # mkpalette k-means needs k <= unique source colours; cap it (same palette, just fewer clusters)
    unique = set()
    for p in pngs:
        img = Image.open(p).convert("RGBA")
        unique |= {px[:3] for px in img.getdata() if px[3]}
    kk = min(k, max(1, len(unique)))
    r = subprocess.run([sys.executable, str(mkpalette), str(cfg["out"]), "-k", str(kk), "-o", str(pal_out)],
                       capture_output=True, text=True)
    _require(r.returncode == 0, "palette: mkpalette.py failed: %s" % (r.stderr[-400:] or r.stdout[-400:]))
    env = dict(os.environ)
    env["SPRITE_PALETTE"] = str(pal_out)
    env["CHAR_BUILD_OUT"] = str(cfg["out"])
    r = subprocess.run([str(sprite_sh), "run", str(snap_lua)], env=env,
                       capture_output=True, text=True, timeout=120)
    _require(r.returncode == 0, "palette: char-snap.lua failed: %s" % (r.stderr[-400:] or r.stdout[-400:]))
    union = set()
    for p in pngs:
        img = Image.open(p).convert("RGBA")
        union |= {px[:3] for px in img.getdata() if px[3]}
    _require(len(union) <= k, "palette: frames use %d colours, cap is %d" % (len(union), k))
    print("palette: %s written; %d colours in frames (cap %d)" % (pal_out, len(union), k))


def cmd_manifest(cfg: dict) -> None:
    missing = []
    for anim, a in cfg["anims"].items():
        for view in cfg["views"]:
            for i in range(a["frames"]):
                p = cfg["out"] / frame_name(anim, view, i)
                if not p.is_file():
                    missing.append(p.name)
                    continue
                img = Image.open(p)
                if img.size != cfg["cell"]:
                    die("manifest: %s is %s, cell is %dx%d" % (p.name, img.size, cfg["cell"][0], cfg["cell"][1]))
    if missing:
        die("manifest: missing %d frame(s), e.g. %s" % (len(missing), ", ".join(missing[:5])))
    cw, ch = cfg["cell"]
    m = {
        "name": cfg["name"],
        "cell": [cw, ch],
        "anchor": list(cfg["anchor"]),
        "ppu": cfg["ppu"],
        "views": cfg["views"],
        "anims": cfg["anims"],
        "hand_r_note": HAND_R_NOTE,
    }
    msf = cfg.get("mirror_side_for", {})
    if not isinstance(msf, (dict, list)):
        die("manifest: mirror_side_for must be an object or a list")
    m["mirror_side_for"] = msf
    if cfg.get("hand_r"):
        hr = Path(cfg["hand_r"]).expanduser()
        _require(hr.is_file(), "manifest: hand_r file not found: %s" % hr)
        try:
            m["hand_r"] = json.loads(hr.read_text())
        except ValueError as e:
            die("manifest: hand_r is not valid JSON: %s" % e)
    (cfg["out"] / "manifest.json").write_text(json.dumps(m, indent=2) + "\n")
    print("manifest: %s written (%d anims x %d views)" % (cfg["out"] / "manifest.json",
                                                          len(cfg["anims"]), len(cfg["views"])))


def _blob_centroids(mask: np.ndarray):
    """4-connected components of True pixels -> list of (cx, cy, area) pixel centroids."""
    h, w = mask.shape
    seen = np.zeros((h, w), bool)
    out = []
    for y0 in range(h):
        for x0 in range(w):
            if not mask[y0, x0] or seen[y0, x0]:
                continue
            q = deque([(y0, x0)])
            seen[y0, x0] = True
            sx, sy, n = 0.0, 0.0, 0
            while q:
                y, x = q.popleft()
                n += 1
                sx += x
                sy += y
                for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                    if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True
                        q.append((yy, xx))
            out.append((sx / n, sy / n, n))
    return out


def cmd_hands(cfg: dict, write: bool) -> None:
    hands = cfg.get("hands")
    if not isinstance(hands, dict) or not hands.get("skin_rgb"):
        die("hands: config missing key 'hands.skin_rgb'")
    if not cfg.get("hand_r"):
        die("hands: config missing key 'hand_r'")
    hr_path = Path(cfg["hand_r"]).expanduser()
    _require(hr_path.is_file(), "hands: hand_r file not found: %s" % hr_path)
    try:
        hand_r = json.loads(hr_path.read_text())
    except ValueError as e:
        die("hands: hand_r is not valid JSON: %s" % e)
    skin_rgb = [tuple(int(c) for c in s) for s in hands["skin_rgb"]]
    tol = int(hands.get("tol", 18))
    max_gap = float(hands.get("max_gap_px", 6))
    # R2b: blob-size floor (design doc default 12; configs may lower it).
    min_blob_px = int(hands.get("min_blob_px", 12))
    ax, ay = cfg["anchor"]
    ppu = cfg["ppu"]
    off = checked = 0
    for anim in cfg["anims"]:
        for view in cfg["views"]:
            for i in range(cfg["anims"][anim]["frames"]):
                p = cfg["out"] / frame_name(anim, view, i)
                _require(p.is_file(), "hands: missing built frame %s (run normalize first)" % p.name)
                arr = np.array(Image.open(p).convert("RGBA"))
                opaque = arr[..., 3] > 0
                if not opaque.any():
                    die("hands: %s has no opaque pixels" % p.name)
                skin = np.zeros(opaque.shape, bool)
                for s in skin_rgb:
                    skin |= (np.abs(arr[..., :3].astype(int) - np.array(s)).max(axis=-1) <= tol)
                skin &= opaque
                ys, xs = np.nonzero(opaque)
                x0o, x1o = int(xs.min()), int(xs.max())
                w = x1o - x0o + 1
                col_lo, col_hi = x0o + w * 0.25, x1o + 1 - w * 0.25  # middle 50% of the width
                blobs = [(cx, cy, n) for cx, cy, n in _blob_centroids(skin) if n >= min_blob_px]
                # R2c face-only cut: the face is the single blob whose centroid is
                # topmost AND inside the head column; drop ONLY that blob, so a raised
                # hand at head height beside the face survives as a candidate.
                in_col = [b for b in blobs if col_lo <= b[0] <= col_hi]
                if in_col:
                    face = min(in_col, key=lambda b: b[1])
                    blobs = [b for b in blobs if b is not face]
                val = hand_r[anim][view][i]
                vx, vy = ax + val[0] * ppu, ay - val[1] * ppu  # built frames are unflipped
                if not blobs:
                    checked += 1
                    off += 1
                    print("OFF %s %s %d from [%s, %s] to unchanged (no hand blob)" % (anim, view, i, val[0], val[1]))
                    continue
                nearest = min(blobs, key=lambda b: (b[0] - vx) ** 2 + (b[1] - vy) ** 2)
                gap = float(np.hypot(nearest[0] - vx, nearest[1] - vy))
                checked += 1
                if gap <= max_gap:
                    continue
                off += 1
                nx, ny = (nearest[0] - ax) / ppu, (ay - nearest[1]) / ppu
                print("OFF %s %s %d from [%s, %s] to [%.4f, %.4f] gap %.1fpx"
                      % (anim, view, i, val[0], val[1], nx, ny, gap))
                if write:
                    hand_r[anim][view][i] = [round(nx, 4), round(ny, 4)]
    if write and off:
        hr_path.write_text(json.dumps(hand_r, indent=2) + "\n")
    print('HANDS {"off": %d, "checked": %d}' % (off, checked))


def cmd_all(cfg: dict, do_chop: bool) -> None:
    if not do_chop:
        clear_out(cfg["out"], cfg.get("src"))  # stale frames must not masquerade as chop output
    if do_chop:
        cmd_chop(cfg)
    cmd_normalize(cfg)
    cmd_palette(cfg)
    cmd_manifest(cfg)
    print("all: %s done -> %s" % (cfg["name"], cfg["out"]))


def main(argv) -> int:
    args = [a for a in argv if not a.startswith("--")]
    do_chop = "--chop" in argv
    do_write = "--write" in argv
    if not args or args[0] in ("chop", "normalize", "palette", "manifest", "hands", "all"):
        if not args:
            die("usage: char-build <chop|normalize|palette|manifest|hands|all> <config.json> [--chop|--write]")
        stage, rest = args[0], args[1:]
        if not rest:
            die("%s: needs a config.json path" % stage)
    else:
        die("unknown command %r (chop|normalize|palette|manifest|hands|all)" % args[0])
    cfg = load_config(rest[0])
    if stage == "chop":
        cmd_chop(cfg)
    elif stage == "hands":
        cmd_hands(cfg, do_write)
    elif stage == "normalize":
        cmd_normalize(cfg)
    elif stage == "palette":
        cmd_palette(cfg)
    elif stage == "manifest":
        cmd_manifest(cfg)
    else:
        cmd_all(cfg, do_chop)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
