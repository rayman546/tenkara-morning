# Zone sweep — ground that looks walkable but cannot be reached

Date: 2026-12 (crew job `zone-sweep`). Tool: `tools/zone-sweep` → `tools/zone_sweep.gd`.

## Method

For each of `stream2`, `circumference_pond`, `town`, `terraced_pool`, `cascade_steps`,
`reed_marsh`: a 0.25 m grid inside the area `bounds`; flood-fill from spawn where every step is
validated by the real `AreaGeo.move` rule (4-neighbour steps, `geo_max_step` 0.12 m, 30° slope,
`geo_wade_max_depth` 0.55 m, bridge/deck overrides). Findings:

- **UNREACHED**: connected patches ≥ 2 m² of cells that are flat (slope < 20°), dry or wadeable,
  and not reached from spawn; centre, area and the smallest height step along the border to
  reached ground (`none` = no reached cell within 8 neighbours; the patch is walled off by
  non-walkable ground — deep water or no-ground).
- **ONEWAY**: reached cells from which spawn cannot be reached again (directed back-flood over
  the same move rule).

Height grids were only loaded in code, never printed. Nothing was fixed.

## Results (run of 2026-12, final code)

```
stream2             14 UNREACHED patches, 0 ONEWAY   (reached 8603 cells)
circumference_pond  2 UNREACHED patches, 0 ONEWAY    (reached 10837 cells)
town                0 findings                       (reached 230641 cells)
terraced_pool       0 findings                       (reached 6679 cells)
cascade_steps       2 UNREACHED patches, 0 ONEWAY    (reached 4352 cells)
reed_marsh          1 UNREACHED patch, 0 ONEWAY      (reached 9027 cells)
```

No one-way ground was found in any area. `town` and `terraced_pool` are fully walkable from
spawn under the real rule.

## Findings and intent judgement

Geometry probed by loading each area's height grid in code (heights/depths along the straight
line patch-centre → spawn). Judgements are reasoned from geometry, not from looking at rendered
frames — anything not seen on screen is UNVERIFIED.

### stream2 (14 patches)

- **South-bank terraces, 13 patches** at z ≈ −6.8 … −12.5, centres from (−15.3, −6.9) to
  (15.2, −7.0) plus the big one at (−1.0, −9.2) **82.75 m²**, h ≈ 2.4–4.5 m, all
  `min_step_to_reached=none`. The river channel between them and spawn carries up to 0.93 m
  depth (> 0.55 wade limit) and the south side sits 2.2–4.2 m above the spawn bank (0.25 m).
  **Looks intended**: the far bank across the un-wadeable run — backdrop terrain, and the area's
  exits are lane/exit-based, not a walk across the river.
- **(14.55, 4.09) 12.06 m², min_step_to_reached=1.392 m**, depth 0.41 m (wadeable), ground
  −0.41 m. A small shallow pocket on the north-east bank whose nearest reached ground is 1.39 m
  away in height with no wadeable path between. **Looks like a bug** (an isolated wadeable
  pocket cut off by a ~1.4 m step); worth a terrain fix if anyone walks that corner.

### circumference_pond (2 patches)

- **(0.93, −4.76) 4.94 m²** and **(1.00, −4.60) 3.88 m²**, h = 0.35 m, separated from spawn by
  up to 1.00 m of pond depth (15/65 sample cells blocked). **Looks intended-ish**: DESIGN.md
  describes the area as "island, pier spit" — these are small dry pockets on/around the island
  across deep water. If the island is meant to be visitable, they are a bug; as scenery they are
  fine. UNVERIFIED on screen.

### town, terraced_pool

No findings. Clean.

### cascade_steps (2 patches)

- **(−6.88, −8.45) 41.25 m²** and **(6.87, −8.49) 41.38 m²**, both h = 3.20 m, dry (max depth
  0.45 m along the line to spawn), `min_step_to_reached=none`. Symmetric high side ledges at the
  map edge (bounds x = ±9) flanking the upper cascade, walled off by the ledge cliffs (the same
  0.5 m notch region the walkability test mentions at z ≈ −6.7). **Looks intended**: decorative
  cliff-side ledges; the intended route is the wadeable west corridor the test walks.

### reed_marsh (1 patch)

- **(0.00, 13.12) 52.50 m²**, h = 2.95 m, `min_step_to_reached=none`, and the straight line to
  spawn carries **no water at all** (max depth 0.00) — the patch is cut off by slope, not by the
  marsh water (which ends at z = 4.2). **Looks intended**: a high north bank behind the marsh,
  beyond the water the pier crosses; but since nothing blocks it with water, a slope passability
  fix *could* make it reachable — flag for Topher if the north bank should be walkable.

## Verdicts

| Area | Finding | Verdict |
|---|---|---|
| stream2 | 13 south-bank terrace patches | intended (far bank across un-wadeable river) |
| stream2 | (14.55, 4.09) pocket | **likely bug** (isolated wadeable pocket, 1.39 m step) |
| circumference_pond | 2 island pockets | intended-ish scenery (UNVERIFIED on screen) |
| cascade_steps | 2 side ledges | intended (cliff-side decor) |
| reed_marsh | north bank | intended, but slope-only barrier — ask Topher |
| town / terraced_pool | none | clean |