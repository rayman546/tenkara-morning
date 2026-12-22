"""Failing test: place_dressing.place() terraced-pool dressing placement.

The module tools/terraced_pool/place_dressing.py must expose
``place(height: dict, seed: int) -> list[dict]`` where ``height`` is the
parsed JSON of data/areas/terraced_pool_height.json (format
tenkara-heightmap-1: x0, z0, cell, nx, nz, h[iz][ix] = top surface y or
null) and every card is ``{'model': str, 'pos': [x, y, z], 'rot_y': float,
'scale': float}``. This test suite must FAIL today (module missing).
"""
from __future__ import annotations

import importlib
import json
import math
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "terraced_pool"))

HEIGHT_PATH = ROOT / "data" / "areas" / "terraced_pool_height.json"

# Allowed models; value = max scale (None = uncapped).
ALLOWED_MODELS: dict[str, float | None] = {
    "fern_clump.glb": None,
    "p_flowerbed.glb": None,
    "t_cattail_clump.glb": None,
    "bank_boulders_mossy.glb": 0.35,
}

ROUTE: list[tuple[float, float]] = [
    (0.0, 6.0),
    (-1.6, 1.9),
    (-1.6, -0.2),
    (-1.6, -4.0),
    (-1.6, -6.0),
]
STAIR_X: tuple[float, float] = (4.4, 6.0)
STAIR_Z: tuple[float, float] = (-7.5, -4.0)
EXCLUDE_M = 1.0            # no card within 1.0 m of route / stair strip
MIN_GROUND_Y = 0.45        # ground under a card must be >= 0.45
MIN_CLEARANCE = 0.30       # card y must be >= ground + 0.30
TERRACE_LEVELS = (0.55, 1.10, 1.65)
TERRACE_TOL = 0.1
CELL = 2.0                 # coverage cells are 2 m x 2 m
COV_X = (-11.0, 11.0)
COV_Z = (-9.0, 8.0)
MIN_CARDS_PER_COV_CELL = 3
LIP_DROP = 0.15            # height drop that marks a ledge lip
LIP_RADIUS_M = 0.25        # ... measured within 0.25 m
FRINGE_M = 0.3             # card counts as lip-fringe within 0.3 m of a lip
MIN_FRINGE_FERN = 40


def load_height() -> dict:
    with HEIGHT_PATH.open() as fh:
        return json.load(fh)


def grid_height(hm: dict, x: float, z: float) -> float | None:
    """Grid height at world (x, z), or None if off-grid or null."""
    ix = round((x - hm["x0"]) / hm["cell"])
    iz = round((z - hm["z0"]) / hm["cell"])
    if 0 <= ix < hm["nx"] and 0 <= iz < hm["nz"]:
        return hm["h"][iz][ix]
    return None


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


def in_exclusion(x: float, z: float) -> bool:
    return dist_to_route(x, z) <= EXCLUDE_M or dist_to_stair(x, z) <= EXCLUDE_M


def qualifying_cells(hm: dict) -> list[tuple[float, float]]:
    """2 m x 2 m cells fully inside the coverage box whose grid heights are
    all terrace levels (within tolerance), not excluded, non-empty."""
    x0, z0, cell = hm["x0"], hm["z0"], hm["cell"]
    out: list[tuple[float, float]] = []
    for i in range(math.floor(COV_X[0] / CELL), math.ceil(COV_X[1] / CELL) + 1):
        xlo = CELL * i
        if xlo < COV_X[0] or xlo + CELL > COV_X[1]:
            continue
        for j in range(math.floor(COV_Z[0] / CELL), math.ceil(COV_Z[1] / CELL) + 1):
            zlo = CELL * j
            if zlo < COV_Z[0] or zlo + CELL > COV_Z[1]:
                continue
            ok = True
            n = 0
            ix = math.ceil((xlo - x0) / cell - 1e-9)
            ix_end = math.floor((xlo + CELL - x0) / cell + 1e-9)
            iz = math.ceil((zlo - z0) / cell - 1e-9)
            iz_end = math.floor((zlo + CELL - z0) / cell + 1e-9)
            for gz in range(iz, iz_end + 1):
                for gx in range(ix, ix_end + 1):
                    hv = hm["h"][gz][gx]
                    px, pz = x0 + gx * cell, z0 + gz * cell
                    if hv is None:
                        ok = False
                        break
                    if not any(abs(hv - lv) <= TERRACE_TOL for lv in TERRACE_LEVELS):
                        ok = False
                        break
                    if in_exclusion(px, pz):
                        ok = False
                        break
                    n += 1
                if not ok:
                    break
            if ok and n > 0:
                out.append((xlo, zlo))
    return out


def lip_points(hm: dict) -> list[tuple[float, float]]:
    """Grid points where the height drops by > LIP_DROP within LIP_RADIUS_M
    (orthogonal neighbours; the diagonal is 0.354 m away, outside radius)."""
    x0, z0, cell = hm["x0"], hm["z0"], hm["cell"]
    pts: list[tuple[float, float]] = []
    for iz in range(hm["nz"]):
        for ix in range(hm["nx"]):
            hv = hm["h"][iz][ix]
            if hv is None:
                continue
            for dix, diz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, nz_ = ix + dix, iz + diz
                if 0 <= nx < hm["nx"] and 0 <= nz_ < hm["nz"]:
                    nb = hm["h"][nz_][nx]
                    if nb is not None and hv - nb > LIP_DROP:
                        pts.append((x0 + ix * cell, z0 + iz * cell))
                        break
    return pts


def _model_name(model: str) -> str:
    return model.rsplit("/", 1)[-1]


class PlaceDressingTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.hm = load_height()
        cls.mod = importlib.import_module("place_dressing")
        cls.cards = cls.mod.place(cls.hm, 11)

    # -- schema ----------------------------------------------------------

    def test_cards_schema(self) -> None:
        self.assertIsInstance(self.cards, list)
        self.assertTrue(self.cards, "place() returned no cards")
        for c in self.cards:
            self.assertIsInstance(c, dict)
            self.assertEqual(set(c.keys()), {"model", "pos", "rot_y", "scale"})
            pos = c["pos"]
            self.assertIsInstance(pos, list)
            self.assertEqual(len(pos), 3)
            self.assertTrue(all(isinstance(v, (int, float)) for v in pos))
            self.assertIsInstance(c["rot_y"], (int, float))
            self.assertIsInstance(c["scale"], (int, float))

    def test_models_allowed(self) -> None:
        for c in self.cards:
            name = _model_name(str(c["model"]))
            self.assertIn(name, ALLOWED_MODELS, f"bad model {c['model']!r}")
            cap = ALLOWED_MODELS[name]
            if cap is not None:
                self.assertLessEqual(c["scale"], cap,
                                     f"{name} scale {c['scale']} > {cap}")

    # -- placement rules ---------------------------------------------------

    def test_no_cards_in_water(self) -> None:
        for c in self.cards:
            x, y, z = c["pos"]
            gy = grid_height(self.hm, x, z)
            self.assertIsNotNone(gy, f"card at ({x}, {z}) off the height grid")
            self.assertGreaterEqual(gy, MIN_GROUND_Y,
                                    f"card at ({x}, {z}) over low ground {gy}")
            self.assertGreaterEqual(y, gy + MIN_CLEARANCE,
                                    f"card y {y} not {MIN_CLEARANCE} above ground {gy}")

    def test_route_and_stair_clear(self) -> None:
        for c in self.cards:
            x, _y, z = c["pos"]
            self.assertGreater(dist_to_route(x, z), EXCLUDE_M,
                               f"card at ({x}, {z}) within {EXCLUDE_M} m of route")
            self.assertGreater(dist_to_stair(x, z), EXCLUDE_M,
                               f"card at ({x}, {z}) within {EXCLUDE_M} m of stairs")

    def test_terrace_coverage(self) -> None:
        cells = qualifying_cells(self.hm)
        self.assertTrue(cells, "no qualifying terrace cells found in heightmap")
        for xlo, zlo in cells:
            n = sum(1 for c in self.cards
                    if math.floor(c["pos"][0] / CELL) * CELL == xlo
                    and math.floor(c["pos"][2] / CELL) * CELL == zlo)
            self.assertGreaterEqual(
                n, MIN_CARDS_PER_COV_CELL,
                f"cell ({xlo}, {zlo}) holds {n} cards, need {MIN_CARDS_PER_COV_CELL}")

    def test_lip_fringe_fern(self) -> None:
        lips = lip_points(self.hm)
        self.assertTrue(lips, "no ledge lips found in heightmap")
        near: list[dict] = []
        for c in self.cards:
            x, _y, z = c["pos"]
            if any(math.hypot(x - lx, z - lz) <= FRINGE_M for lx, lz in lips):
                near.append(c)
        self.assertGreaterEqual(len(near), MIN_FRINGE_FERN,
                                f"only {len(near)} cards near a lip, "
                                f"need {MIN_FRINGE_FERN}")
        for c in near:
            self.assertEqual(_model_name(str(c["model"])), "fern_clump.glb",
                             f"lip-fringe card uses {c['model']!r}")

    # -- determinism -------------------------------------------------------

    def test_determinism(self) -> None:
        again = self.mod.place(self.hm, 11)
        self.assertEqual(self.cards, again, "place() not deterministic for same seed")
        other = self.mod.place(self.hm, 12)
        self.assertNotEqual(self.cards, other, "place() ignores the seed")


if __name__ == "__main__":
    unittest.main()