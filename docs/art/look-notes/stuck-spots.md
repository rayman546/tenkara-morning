# Stuck spots (no-traps job, playtest 2026-06)

## The playtest bug

Angler walked off the front bank of `reed_marsh` and was permanently stuck at
`(-0.1118, 0.3338, 3.5696)`: all eight move directions blocked.

Root cause: a one-cell notch in the bank edge of `data/areas/reed_marsh_height.json`,
grid cell `(ix 127, iz 140)` (x -0.125, z 3.5) = **-0.10** while its left/right
neighbours are 0.60/0.61 and the cell behind is 0.62. The water-side cells are
-0.12/-0.13, so the cell is a one-cell-deep hole in a 0.6 m bank: every normal step
into or out of it fails the 0.12 m step / 30° probe, and `test_height_potholes.gd`
misses it because the cells in front are low too.

## Data fix (one cell)

`reed_marsh_height.json` cell `(ix 127, iz 140)`: -0.10 → **0.601** (mean of the
same-row neighbours 0.596 / 0.606; the row behind reads 0.619). No other height cell
was changed: the pre-fix floods below show the remaining one-way spots vanish with the
rule fix, so no further data surgery is justified.

## Rule fix

`AreaGeo._escape_step` (game/scripts/world/area_geo.gd): when **no** axis move is
ordinarily legal from a position (a true trap), the angler may take one step over the
blocking edge (slope limit lifted for that step; NaN ground and water deeper than
`geo_wade_max_depth` still block; smallest height change wins). Chosen over the
alternative "refuse any step that cannot be undone": a undo-probe from the target was
empirically too aggressive — its 0.25 m back-probe lands across the one-cell shore
drop on normal bank walks and broke `test_zones_walkable::test_terraced_pool_routes`.
The stuck-escape only fires where every normal move already fails, so ordinary
refusals (cliffs, deep water), routes, bridges, stairs and wading are unchanged
(`test_area_geo` 7/7, `test_zones_walkable` 4/4 after the change).

## Traps found by the flood (pre-fix prototype, old rule)

Flood from spawn, 0.05 m steps, 8 directions, positions binned to 0.06 m, up to 3
landing positions expanded per bin, reverse-reachability check:

- `reed_marsh`: the notch itself at **(-0.11, 3.57)** (the playtest point).
- `terraced_pool`: 1 one-way bin at **(0.54, -2.64)**.
- `stream2`: 686 one-way bins along the channel edges, **x -1.59..12.95,
  z -2.38..5.47** (examples: (-1.59, 1.32), (-1.56, -2.38)).
- `cascade_steps`, `circumference_pond`: none.

Under the final rule the zone flood in `tests/test_no_traps.gd` reports **no trap
bins** in any of the five areas, and the stuck angler walks back to the spawn
(`test_stuck_angler_can_get_back`). The stream2/terraced_pool one-way spots are no
longer traps: an angler who ends up fully stuck there can step back up over the edge.

## Escape-only-when-trapped (follow-up job)

The no-traps escape still misfired at ordinary walls: `move()` only tried the one
requested step (whole / x part / z part), and the escape guard checked only the four
cardinal directions at 0.12 m. Where the 0.25 m slope probe blocked all four cardinals
but a legal diagonal 0.05 m move existed (a false trap — shore-edge and bank cells in
stream2, terraced_pool, cascade_steps, reed_marsh), pressing into the wall made the
angler hop 0.12 m sideways in an unrelated direction every frame.

`AreaGeo._escape_step` now requires `_try_step` to fail for **all 8 compass directions
at both the frame step and 0.12 m** before escaping (a true trap), and escapes **in the
pressed direction (or its x / z part) only** — never an unrelated one — to a place from
which at least one normal move works, never across a rise > 1.0 m, out of bounds, or
into water deeper than `geo_wade_max_depth`. The gate runs only after a fully blocked
move, so ordinary walks pay nothing. **No height cell changed in this job** (the
reed_marsh notch cell above is the only data change, from the no-traps job).

Tests: `tests/test_escape_step.gd` — (a) walls found by walking from spawn in 8
directions: 60-frame 0.05 m presses never hop, slide only along the pressed axis, never
against the press, never up beyond the normal probe limit; (a2) grid scan: every position
where the press is blocked and a normal move exists must not move (fails on the old
rule, passes on the new); (b) synthetic one-cell 0.7 m notch escapes toward higher
ground within 2 s; (c) the original reed_marsh notch (cell (127, 140) = -0.10 restored
in memory) escapes from the playtest position within 2 s.

Remaining behaviour: at false traps the angler now simply stops (no hop); at true
traps the escape still fires and walks out. Positions where *no* normal move exists and
the escape has no valid target still stop the angler (unchanged from no-traps).

## Note on the test's bin abstraction

A bin is an abstraction of a 0.06 m box, not a point; a point-stuck position is
caught when every stored position of its bin fails all 8 moves. Bins cut off by the
move budget are frontier, not proven traps, and are not asserted.