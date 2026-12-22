"""Terraced-pool dressing placement (seeded, deterministic).

``place(height, seed) -> list[dict]`` scatters dressing cards over the
terraced-pool heightmap per tools/tests/test_place_dressing.py:

* walk the grid at ``cell`` spacing; a point is walkable when its top is
  within TERRACE_TOL of 0.55 / 1.10 / 1.65 and ground >= MIN_GROUND_Y,
* honour the route / stair exclusion strips,
* scatter ~1 card per SCATTER_AREA_M2 with jittered (poisson-ish) placement
  in a 70/20/10 mix of fern_clump / p_flowerbed / pebble-sized
  bank_boulders_mossy (scale 0.2-0.35),
* add a dense fern_clump fringe (scale 0.5-0.8) along every ledge lip,
* guarantee MIN_CARDS_PER_COV_CELL cards inside every qualifying 2 m cell.

``main()`` writes the card list as JSON and converts it to the area prop
schema used by data/areas/stream2.json.
"""
from __future__ import annotations

import argparse
import json
import math
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# --- terrace geometry -----------------------------------------------------
TERRACE_LEVELS: tuple[float, ...] = (0.55, 1.10, 1.65)
TERRACE_TOL = 0.1
MIN_GROUND_Y = 0.45
CARD_LIFT = 0.32              # card y = ground + lift (test wants >= 0.30)

# --- exclusion strips (route + stair strip; kept clear of cards) ----------
ROUTE: tuple[tuple[float, float], ...] = (
    (0.0, 6.0),
    (-1.6, 1.9),
    (-1.6, -0.2),
    (-1.6, -4.0),
    (-1.6, -6.0),
)
STAIR_X: tuple[float, float] = (4.4, 6.0)
STAIR_Z: tuple[float, float] = (-7.5, -4.0)
EXCLUDE_M = 1.0
SAFE_EXCLUDE_M = 1.05         # strictly outside the test's > EXCLUDE_M

# --- scatter / fringe -----------------------------------------------------
SCATTER_AREA_M2 = 0.6
SCATTER_STEP = math.sqrt(SCATTER_AREA_M2)
SCATTER_ACCEPT = 0.92
FRINGE_M = 0.3                # card counts as lip-fringe within 0.3 m
FRINGE_TRIES_PER_LIP = 2
FRINGE_MAX = 240
FRINGE_SCALE: tuple[float, float] = (0.5, 0.8)
BOULDER_SCALE: tuple[float, float] = (0.2, 0.35)
FLOWER_SCALE: tuple[float, float] = (0.6, 1.0)
FERN_SCALE: tuple[float, float] = (0.5, 1.0)
COV_X: tuple[float, float] = (-11.0, 11.0)
COV_Z: tuple[float, float] = (-9.0, 8.0)
COV_CELL = 2.0
MIN_CARDS_PER_COV_CELL = 3
COV_FILL_TRIES = 60

# --- ledge lips -----------------------------------------------------------
LIP_DROP = 0.15
LIP_RADIUS_M = 0.25


# --------------------------------------------------------------------------
# geometry helpers (mirror the test's rules)
# --------------------------------------------------------------------------

def _dist_point_seg(px: float, pz: float, ax: float, az: float,
                    bx: float, bz: float) -> float:
    dx, dz = bx - ax, bz - az
    if dx == 0.0 and dz == 0.0:
        return math.hypot(px - ax, pz - az)
    t = ((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz)
    t = max(0.0, min(1.0, t))
    return math.hypot(px - (ax + t * dx), pz - (az + t * dz))


def dist_to_route(x: float, z: float) -> float:
    return min(_dist_point_seg(x, z, ax, az, bx, bz)
               for (ax, az), (bx, bz) in zip(ROUTE, ROUTE[1:]))


def dist_to_stair(x: float, z: float) -> float:
    dx = max(STAIR_X[0] - x, 0.0, x - STAIR_X[1])
    dz = max(STAIR_Z[0] - z, 0.0, z - STAIR_Z[1])
    return math.hypot(dx, dz)


def excluded(x: float, z: float) -> bool:
    return (dist_to_route(x, z) <= SAFE_EXCLUDE_M
            or dist_to_stair(x, z) <= SAFE_EXCLUDE_M)


def _grid_lookup(hm: dict, x: float, z: float) -> tuple[int, int] | None:
    ix = round((x - hm["x0"]) / hm["cell"])
    iz = round((z - hm["z0"]) / hm["cell"])
    if 0 <= ix < hm["nx"] and 0 <= iz < hm["nz"]:
        return ix, iz
    return None


def _walkable(hv: float | None) -> bool:
    if hv is None or hv < MIN_GROUND_Y:
        return False
    return any(abs(hv - lv) <= TERRACE_TOL for lv in TERRACE_LEVELS)


def _lip_points(hm: dict) -> list[tuple[float, float]]:
    """Grid points where height drops > LIP_DROP at an orthogonal neighbour."""
    x0, z0, cell = hm["x0"], hm["z0"], hm["cell"]
    h = hm["h"]
    pts: list[tuple[float, float]] = []
    for iz in range(hm["nz"]):
        for ix in range(hm["nx"]):
            hv = h[iz][ix]
            if hv is None:
                continue
            for dix, diz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, nz_ = ix + dix, iz + diz
                if 0 <= nx < hm["nx"] and 0 <= nz_ < hm["nz"]:
                    nb = h[nz_][nx]
                    if nb is not None and hv - nb > LIP_DROP:
                        pts.append((x0 + ix * cell, z0 + iz * cell))
                        break
    return pts


def _near_lip(x: float, z: float, lips: list[tuple[float, float]]) -> bool:
    return any(math.hypot(x - lx, z - lz) <= FRINGE_M for lx, lz in lips)


# --------------------------------------------------------------------------
# placement
# --------------------------------------------------------------------------

def _card(model: str, x: float, y: float, z: float, rot_y: float,
          scale: float) -> dict:
    return {"model": model, "pos": [round(x, 4), round(y, 4), round(z, 4)],
            "rot_y": round(rot_y, 2), "scale": round(scale, 3)}


def _snap(hm: dict, x: float, z: float) -> tuple[float, float, float] | None:
    """Snap a point to the nearest grid point; return (x, z, height)."""
    idx = _grid_lookup(hm, x, z)
    if idx is None:
        return None
    ix, iz = idx
    x0, z0, cell = hm["x0"], hm["z0"], hm["cell"]
    return x0 + ix * cell, z0 + iz * cell, hm["h"][iz][ix]


def _pick_card(rng: random.Random, near_lip: bool,
               lips: list[tuple[float, float]], x: float, z: float
               ) -> tuple[str, float]:
    roll = rng.random()
    if near_lip or roll < 0.7:
        model = "fern_clump.glb"
        lo, hi = FRINGE_SCALE if near_lip else FERN_SCALE
        return model, rng.uniform(lo, hi)
    if roll < 0.9:
        return "p_flowerbed.glb", rng.uniform(*FLOWER_SCALE)
    return "bank_boulders_mossy.glb", rng.uniform(*BOULDER_SCALE)


def _qualifying_cells(hm: dict) -> list[tuple[float, float]]:
    """2 m x 2 m cells fully inside the coverage box, all-terrace, clear."""
    x0, z0, cell = hm["x0"], hm["z0"], hm["cell"]
    h = hm["h"]
    out: list[tuple[float, float]] = []
    for i in range(math.floor(COV_X[0] / COV_CELL),
                   math.ceil(COV_X[1] / COV_CELL) + 1):
        xlo = COV_CELL * i
        if xlo < COV_X[0] or xlo + COV_CELL > COV_X[1]:
            continue
        for j in range(math.floor(COV_Z[0] / COV_CELL),
                       math.ceil(COV_Z[1] / COV_CELL) + 1):
            zlo = COV_CELL * j
            if zlo < COV_Z[0] or zlo + COV_CELL > COV_Z[1]:
                continue
            ok = True
            n = 0
            ix = math.ceil((xlo - x0) / cell - 1e-9)
            ix_end = math.floor((xlo + COV_CELL - x0) / cell + 1e-9)
            iz = math.ceil((zlo - z0) / cell - 1e-9)
            iz_end = math.floor((zlo + COV_CELL - z0) / cell + 1e-9)
            for gz in range(iz, iz_end + 1):
                for gx in range(ix, ix_end + 1):
                    hv = h[gz][gx]
                    px, pz = x0 + gx * cell, z0 + gz * cell
                    if hv is None or not _walkable(hv) or excluded(px, pz):
                        ok = False
                        break
                    n += 1
                if not ok:
                    break
            if ok and n > 0:
                out.append((xlo, zlo))
    return out


def place(height: dict, seed: int, spec: dict | None = None) -> list[dict]:
    """Deterministic dressing cards for the terraced-pool heightmap.

    ``spec=None`` keeps today's terraced-pool behaviour byte-identical;
    a dict honours the per-zone keys (exclusions / region / water_level /
    walk_levels / models) per tools/tests/test_place_dressing.py.
    """
    if spec is None:
        return _place_default(height, seed)
    return _place_with_spec(height, seed, spec)


def _place_default(height: dict, seed: int) -> list[dict]:
    rng = random.Random(seed)
    hm = height
    lips = [p for p in _lip_points(hm)
            if COV_X[0] <= p[0] <= COV_X[1] and COV_Z[0] <= p[1] <= COV_Z[1]]
    cards: list[dict] = []
    seen: set[tuple[float, float]] = set()

    def emit(model: str, x: float, y: float, z: float, rot: float,
             scale: float) -> None:
        cards.append(_card(model, x, y, z, rot, scale))

    # -- dense fern fringe along every ledge lip ---------------------------
    for lx, lz in lips:
        for _ in range(FRINGE_TRIES_PER_LIP):
            if len(cards) >= FRINGE_MAX:
                break
            for _attempt in range(8):
                ang = rng.uniform(0.0, 2.0 * math.pi)
                rad = rng.uniform(0.06, FRINGE_M - 0.02)
                snapped = _snap(hm, lx + rad * math.cos(ang),
                                lz + rad * math.sin(ang))
                if snapped is None:
                    continue
                sx, sz, hv = snapped
                if not _walkable(hv) or excluded(sx, sz):
                    continue
                if not (COV_X[0] <= sx <= COV_X[1] and COV_Z[0] <= sz <= COV_Z[1]):
                    continue
                key = (round(sx, 3), round(sz, 3))
                if key in seen:
                    continue
                seen.add(key)
                emit("fern_clump.glb", sx, hv + CARD_LIFT, sz,
                     rng.uniform(-180.0, 180.0), rng.uniform(*FRINGE_SCALE))
                break

    # -- jittered scatter, ~1 card per 0.6 m^2, 70/20/10 mix ---------------
    nx_cells = int((COV_X[1] - COV_X[0]) / SCATTER_STEP)
    nz_cells = int((COV_Z[1] - COV_Z[0]) / SCATTER_STEP)
    for ci in range(nx_cells):
        for cj in range(nz_cells):
            if rng.random() > SCATTER_ACCEPT:
                continue
            x = COV_X[0] + (ci + rng.uniform(0.15, 0.85)) * SCATTER_STEP
            z = COV_Z[0] + (cj + rng.uniform(0.15, 0.85)) * SCATTER_STEP
            if not (COV_X[0] <= x <= COV_X[1] and COV_Z[0] <= z <= COV_Z[1]):
                continue
            snapped = _snap(hm, x, z)
            if snapped is None:
                continue
            sx, sz, hv = snapped
            if not _walkable(hv) or excluded(sx, sz):
                continue
            near = _near_lip(sx, sz, lips)
            model, scale = _pick_card(rng, near, lips, sx, sz)
            emit(model, sx, hv + CARD_LIFT, sz,
                 rng.uniform(-180.0, 180.0), scale)

    # -- guarantee coverage: >= MIN_CARDS_PER_COV_CELL per qualifying cell -
    for xlo, zlo in _qualifying_cells(hm):
        have = sum(1 for c in cards
                   if math.floor(c["pos"][0] / COV_CELL) * COV_CELL == xlo
                   and math.floor(c["pos"][2] / COV_CELL) * COV_CELL == zlo)
        tries = 0
        while have < MIN_CARDS_PER_COV_CELL and tries < COV_FILL_TRIES:
            tries += 1
            x = rng.uniform(xlo + 0.1, xlo + COV_CELL - 0.1)
            z = rng.uniform(zlo + 0.1, zlo + COV_CELL - 0.1)
            snapped = _snap(hm, x, z)
            if snapped is None:
                continue
            sx, sz, hv = snapped
            if not _walkable(hv) or excluded(sx, sz):
                continue
            key = (round(sx, 3), round(sz, 3))
            if key in seen:
                continue
            seen.add(key)
            emit("fern_clump.glb", sx, hv + CARD_LIFT, sz,
                 rng.uniform(-180.0, 180.0), rng.uniform(*FRINGE_SCALE))
            have += 1

    return cards


# --------------------------------------------------------------------------
# zone-spec mode (place(height, seed, spec=...))
# --------------------------------------------------------------------------

SPEC_CELL = 2.0               # coverage cells in spec mode
SPEC_EXCLUDE_MARGIN = 0.01    # keep exclusions strictly satisfied


def _spec_walkable(hv: float | None, walk_levels: list[float],
                   water_level: float | None) -> bool:
    if hv is None:
        return False
    if water_level is not None and hv < float(water_level):
        return False
    return any(abs(hv - float(lv)) <= TERRACE_TOL for lv in walk_levels)


def _spec_excluded(x: float, z: float, exclusions: list[dict]) -> bool:
    for ex in exclusions:
        kind = ex.get("type")
        if kind == "polyline":
            pts = ex.get("points") or []
            radius = float(ex.get("radius", 0.0)) + SPEC_EXCLUDE_MARGIN
            if len(pts) >= 2:
                d = min(_dist_point_seg(x, z, ax, az, bx, bz)
                        for (ax, az), (bx, bz) in zip(pts, pts[1:]))
                if d <= radius:
                    return True
        elif kind == "rect":
            if (ex["min_x"] - SPEC_EXCLUDE_MARGIN <= x <= ex["max_x"] + SPEC_EXCLUDE_MARGIN
                    and ex["min_z"] - SPEC_EXCLUDE_MARGIN <= z <= ex["max_z"] + SPEC_EXCLUDE_MARGIN):
                return True
    return False


def _spec_pick_model(rng: random.Random, models: list[str]) -> str:
    """70/20/10-style weights by index: first model dominant, later rarer."""
    weights = [70.0 * (0.2 ** i) for i in range(len(models))]
    r = rng.random() * sum(weights)
    acc = 0.0
    for name, w in zip(models, weights):
        acc += w
        if r < acc:
            return name
    return models[-1]


def _spec_scale(model: str, rng: random.Random) -> float:
    name = model.rsplit("/", 1)[-1]
    if name == "bank_boulders_mossy.glb":
        return min(rng.uniform(*BOULDER_SCALE), 0.35)  # cap wherever it appears
    if name == "p_flowerbed.glb":
        return rng.uniform(*FLOWER_SCALE)
    return rng.uniform(*FERN_SCALE)


def _spec_cells(hm: dict, region: dict, walk_levels: list[float],
                water_level: float | None,
                exclusions: list[dict]) -> list[tuple[float, float]]:
    """2 m x 2 m cells fully inside the region, dry (walk-level) and clear."""
    x0, z0, cell = hm["x0"], hm["z0"], hm["cell"]
    nx, nz = hm["nx"], hm["nz"]
    out: list[tuple[float, float]] = []
    for i in range(math.floor(region["min_x"] / SPEC_CELL),
                   math.ceil(region["max_x"] / SPEC_CELL) + 1):
        xlo = SPEC_CELL * i
        if xlo < region["min_x"] or xlo + SPEC_CELL > region["max_x"]:
            continue
        gx_lo = math.ceil((xlo - x0) / cell - 1e-9)
        gx_hi = math.floor((xlo + SPEC_CELL - x0) / cell + 1e-9)
        if gx_lo < 0 or gx_hi >= nx:
            continue  # cell extends past the last grid point
        for j in range(math.floor(region["min_z"] / SPEC_CELL),
                       math.ceil(region["max_z"] / SPEC_CELL) + 1):
            zlo = SPEC_CELL * j
            if zlo < region["min_z"] or zlo + SPEC_CELL > region["max_z"]:
                continue
            gz_lo = math.ceil((zlo - z0) / cell - 1e-9)
            gz_hi = math.floor((zlo + SPEC_CELL - z0) / cell + 1e-9)
            if gz_lo < 0 or gz_hi >= nz:
                continue  # cell extends past the last grid point
            ok, n = True, 0
            for gz in range(gz_lo, gz_hi + 1):
                for gx in range(gx_lo, gx_hi + 1):
                    hv = hm["h"][gz][gx]
                    px, pz = x0 + gx * cell, z0 + gz * cell
                    if (hv is None
                            or not _spec_walkable(hv, walk_levels, water_level)
                            or _spec_excluded(px, pz, exclusions)):
                        ok = False
                        break
                    n += 1
                if not ok:
                    break
            if ok and n > 0:
                out.append((xlo, zlo))
    return out


def _place_with_spec(height: dict, seed: int, spec: dict) -> list[dict]:
    rng = random.Random(seed)
    hm = height
    exclusions: list[dict] = list(spec.get("exclusions") or [])
    region: dict = spec.get("region") or {
        "min_x": hm["x0"],
        "max_x": hm["x0"] + (hm["nx"] - 1) * hm["cell"],
        "min_z": hm["z0"],
        "max_z": hm["z0"] + (hm["nz"] - 1) * hm["cell"],
    }
    water_level = spec.get("water_level")
    walk_levels: list[float] = list(spec.get("walk_levels") or TERRACE_LEVELS)
    models: list[str] = list(spec.get("models") or ["fern_clump.glb"])
    fringe_model = ("fern_clump.glb" if "fern_clump.glb" in models
                    else models[0])

    def in_region(x: float, z: float) -> bool:
        return (region["min_x"] <= x <= region["max_x"]
                and region["min_z"] <= z <= region["max_z"])

    def accept(sx: float, sz: float, hv: float) -> bool:
        return (in_region(sx, sz)
                and _spec_walkable(hv, walk_levels, water_level)
                and not _spec_excluded(sx, sz, exclusions))

    lips = [p for p in _lip_points(hm) if in_region(p[0], p[1])]
    cards: list[dict] = []
    seen: set[tuple[float, float]] = set()

    def emit(model: str, x: float, y: float, z: float, rot: float,
             scale: float) -> None:
        cards.append(_card(model, x, y, z, rot, scale))

    # -- dense fringe along every ledge lip inside the region --------------
    for lx, lz in lips:
        for _ in range(FRINGE_TRIES_PER_LIP):
            if len(cards) >= FRINGE_MAX:
                break
            for _attempt in range(8):
                ang = rng.uniform(0.0, 2.0 * math.pi)
                rad = rng.uniform(0.06, FRINGE_M - 0.02)
                snapped = _snap(hm, lx + rad * math.cos(ang),
                                lz + rad * math.sin(ang))
                if snapped is None:
                    continue
                sx, sz, hv = snapped
                if hv is None or not accept(sx, sz, hv):
                    continue
                key = (round(sx, 3), round(sz, 3))
                if key in seen:
                    continue
                seen.add(key)
                emit(fringe_model, sx, hv + CARD_LIFT, sz,
                     rng.uniform(-180.0, 180.0),
                     rng.uniform(*FRINGE_SCALE) if fringe_model == "fern_clump.glb"
                     else _spec_scale(fringe_model, rng))
                break

    # -- jittered scatter over the region, ~1 card per SCATTER_AREA_M2 ------
    nx_cells = int((region["max_x"] - region["min_x"]) / SCATTER_STEP)
    nz_cells = int((region["max_z"] - region["min_z"]) / SCATTER_STEP)
    for ci in range(nx_cells):
        for cj in range(nz_cells):
            if rng.random() > SCATTER_ACCEPT:
                continue
            x = region["min_x"] + (ci + rng.uniform(0.15, 0.85)) * SCATTER_STEP
            z = region["min_z"] + (cj + rng.uniform(0.15, 0.85)) * SCATTER_STEP
            snapped = _snap(hm, x, z)
            if snapped is None:
                continue
            sx, sz, hv = snapped
            if hv is None or not accept(sx, sz, hv):
                continue
            model = _spec_pick_model(rng, models)
            emit(model, sx, hv + CARD_LIFT, sz,
                 rng.uniform(-180.0, 180.0), _spec_scale(model, rng))

    # -- guarantee coverage: >= MIN_CARDS_PER_COV_CELL per qualifying cell --
    for xlo, zlo in _spec_cells(hm, region, walk_levels, water_level,
                                exclusions):
        have = sum(1 for c in cards
                   if math.floor(c["pos"][0] / SPEC_CELL) * SPEC_CELL == xlo
                   and math.floor(c["pos"][2] / SPEC_CELL) * SPEC_CELL == zlo)
        tries = 0
        while have < MIN_CARDS_PER_COV_CELL and tries < COV_FILL_TRIES:
            tries += 1
            x = rng.uniform(xlo + 0.1, xlo + SPEC_CELL - 0.1)
            z = rng.uniform(zlo + 0.1, zlo + SPEC_CELL - 0.1)
            snapped = _snap(hm, x, z)
            if snapped is None:
                continue
            sx, sz, hv = snapped
            if hv is None or not accept(sx, sz, hv):
                continue
            key = (round(sx, 3), round(sz, 3))
            if key in seen:
                continue
            seen.add(key)
            model = _spec_pick_model(rng, models)
            emit(model, sx, hv + CARD_LIFT, sz,
                 rng.uniform(-180.0, 180.0), _spec_scale(model, rng))
            have += 1

    return cards


# --------------------------------------------------------------------------
# main
# --------------------------------------------------------------------------

def _to_prop(card: dict) -> dict:
    model = card["model"]
    if not model.startswith("res://"):
        model = "res://game/assets/models/" + model.rsplit("/", 1)[-1]
    return {"model": model, "pos": list(card["pos"]),
            "scale": card["scale"], "rot_y": card["rot_y"], "solid": False}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--height", default=str(ROOT / "data/areas/terraced_pool_height.json"))
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--out", default=str(ROOT / "tools/terraced_pool/data/terraced_pool_dressing.json"))
    ap.add_argument("--area", default=str(ROOT / "data/areas/terraced_pool.json"))
    ap.add_argument("--spec", default=None,
                    help="optional zone-spec JSON file (dict for place(spec=...))")
    args = ap.parse_args()

    with open(args.height) as fh:
        height = json.load(fh)
    spec = None
    if args.spec:
        with open(args.spec) as fh:
            spec = json.load(fh)
    cards = place(height, args.seed, spec=spec)

    Path(args.out).write_text(json.dumps(cards, indent=2) + "\n")

    props = [_to_prop(c) for c in cards]
    if len(props) > 900:
        raise SystemExit(f"too many props: {len(props)} > 900")
    with open(args.area) as fh:
        area = json.load(fh)
    area["props"] = props
    with open(args.area, "w") as fh:
        json.dump(area, fh)
        fh.write("\n")

    print(f"wrote {len(cards)} cards to {args.out}; "
          f"{len(props)} props into {args.area}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())