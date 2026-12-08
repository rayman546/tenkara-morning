"""Score a generated sprite candidate against its anchor (frame 0) for the sprite-loop best-of-N filter.
score(cand, anchor) -> {area_ratio, area_ok, identity, change, ok, score}
 - mask: pixels clearly different from the image's own background colour (median of the border), so any shade of flat background works
 - both images are normalised to the same height first, because edits come back smaller than the base frame
 - height_ok: figure height (incl. the rod) within 0.90-1.12 of the anchor's: a candidate that dropped the rod fails
 - area_ok: candidate figure area within 0.80-1.25 of the anchor's (a ghost/second hat/second rod pushes it out)
 - identity: colour-histogram intersection (4 bits per channel) of figure pixels (a changed outfit lowers it)
 - change: 1 - IoU of the silhouettes aligned at bottom-centre (0 = identical pose); need >= MIN_CHANGE to count as a new pose"""
import numpy as np
from PIL import Image

NORM_H = 512; AREA_LO, AREA_HI = 0.80, 1.25; MIN_IDENT = 0.70; MIN_CHANGE = 0.04

def _prep(im):
    im = im.convert("RGB"); w, h = im.size; im = im.resize((max(1, round(w * NORM_H / h)), NORM_H), Image.BILINEAR)
    a = np.array(im).astype(int)
    border = np.concatenate([a[:6].reshape(-1, 3), a[-6:].reshape(-1, 3), a[:, :6].reshape(-1, 3), a[:, -6:].reshape(-1, 3)])
    bgc = np.median(border, axis=0)                      # this image's own background colour
    return a, np.linalg.norm(a - bgc, axis=2) > 55       # figure = clearly different from it (tolerates noise / shade shifts)

def _aligned(mask, W=320):
    ys, xs = np.where(mask)
    if not len(xs): return np.zeros((NORM_H, W), bool)
    out = np.zeros((NORM_H, W), bool); cx = (xs.min() + xs.max()) // 2; bot = ys.max()
    for y, x in zip(ys, xs):
        yy = y + (NORM_H - 1 - bot); xx = x - cx + W // 2
        if 0 <= yy < NORM_H and 0 <= xx < W: out[yy, xx] = True
    return out

def _hist(a, m):
    q = (a[m] >> 4); idx = q[:, 0] * 256 + q[:, 1] * 16 + q[:, 2]
    h = np.bincount(idx, minlength=4096).astype(float); return h / max(1.0, h.sum())

def score(cand, anchor):
    ca, cm = _prep(cand); aa, am = _prep(anchor)
    ratio = cm.sum() / max(1, am.sum()); area_ok = AREA_LO <= ratio <= AREA_HI
    ident = float(np.minimum(_hist(ca, cm), _hist(aa, am)).sum())
    A, B = _aligned(cm), _aligned(am); union = np.logical_or(A, B).sum()
    change = 1.0 - (np.logical_and(A, B).sum() / union if union else 1.0)
    ys_c, ys_a = np.where(cm)[0], np.where(am)[0]
    hr = (ys_c.max() - ys_c.min() + 1) / max(1, ys_a.max() - ys_a.min() + 1) if len(ys_c) and len(ys_a) else 0.0
    height_ok = 0.90 <= hr <= 1.12                       # same overall height: a lost rod (or a shrunken figure) fails
    ok = bool(area_ok and height_ok and ident >= MIN_IDENT and change >= MIN_CHANGE)
    sc = ident + 0.5 * min(change, 0.4) - (0 if area_ok else 1.0)
    return {"area_ratio": round(float(ratio), 3), "area_ok": bool(area_ok), "height_ratio": round(float(hr), 3), "height_ok": bool(height_ok), "identity": round(ident, 3), "change": round(float(change), 3), "ok": ok, "score": round(float(sc), 3)}

def pick_best(scores):
    """Index of the best candidate: the best-scoring ok one; if none is ok, the best raw score."""
    oks = [i for i, s in enumerate(scores) if s["ok"]]
    pool = oks or list(range(len(scores)))
    return max(pool, key=lambda i: scores[i]["score"])
