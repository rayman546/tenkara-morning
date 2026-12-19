# Idle chair orientation fix (playtest 2026-12-18 `144056`)

**Problem:** In Circumference Pond (`data/areas/circumference_pond.json`), the idle-fishing camp chair (`p_camp_chair.glb` at `[-3.0, 0.3, -12.6]`) faces away from the pond bank/water into the north hill.

**Cause (measured 2026-12-19):**
- `data/areas/circumference_pond.json` currently sets `"rot_y": 180` on the `p_camp_chair.glb` prop.
- `game/assets/models/p_camp_chair.glb` has an identity node transform (`geometry_0`). In local space:
  - Upper backrest (`y = 0.1..0.5` of local `[-0.50, +0.50]`) sits at **`z ∈ [-0.38, -0.15]`** (mean **`-0.305`** for top 30%).
  - Seat extends forward to **`z = +0.39`**.
- The idle lane (`idle_shallows`) lies at **`[-3.0, 0.0, -9.6]`** — i.e. **`+Z`** (south) from the chair at `[-3.0, 0.3, -12.6]`.
- At `rot_y: 180`, `AreaBase` sets `holder.rotation_degrees.y = 180.0`, putting the backrest toward `+Z` (the water) and the seat toward `-Z` (the north hill).

*(Note: the 2026-12-19 evening handoff memo wrote `rot_y 180` by mistake; the file already has `180`, so rotating it 180° means setting `rot_y: 0`.)*

**Fix:**
- In `data/areas/circumference_pond.json`, change the `p_camp_chair.glb` prop's `"rot_y"` from `180` to `0`.
- Do not move the chair (`pos` stays `[-3.0, 0.3, -12.6]`) and do not edit `camp_chair`, `idle_lane`, `area_base.gd`, or the GLB.

**Acceptance:**
1. Unit test (`tests/test_idle_chair.gd`) instantiates `res://game/scenes/circumference_pond.tscn` via the real scene/`AreaBase` path, locates the `Prop_<i>` node built for `p_camp_chair.glb`, computes the world-space XZ centroid of its mesh vertices in the top 30% of Y (the backrest), and asserts that `dot((backrest_xz - chair_xz).normalized(), (idle_lane_xz - chair_xz).normalized()) < -0.7` (backrest on the far side from the water, so the seat faces `idle_shallows`). Red before the fix (`dot ≈ +1.0`), green after (`dot ≈ -1.0`).
2. Existing full suite passes (`0 failed`, no `SCRIPT ERROR`).
3. Review scenario `tests/scenarios/idle_chair_fix.json` captures frames of the chair at Circumference Pond (including the `144056` angle: angler at `[-4.07, 0.3, -11.21]` at `hour 7.12` paused, plus `[-3.0, 0.3, -12.1]` and `[-2.0, 0.3, -11.4]` at `hour 12.0` paused).
