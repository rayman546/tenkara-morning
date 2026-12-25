# Heron Reach shaded hillside — lift out of the void (2026-12-25, re-reviewed)

Rendered with `GSHOT_FAST=1 GSHOT_TIMEOUT=300 tools/gshot tests/scenarios/<scene>.json <outdir>`.
East frame from `tests/scenarios/reed_marsh_east.json` (angler moved to (12.0, 0.55, 6.5) before
the shot). Every PNG below was opened and read. Frames are 936×501. Slab crop for the table:
x 0.62–0.95, y 0.50–0.85; mean luminance 0–255 and share of pixels under 20 (PIL).

**Status: NOT FIXED by data; no change shipped.** `data/areas/reed_marsh.json` is back at
`ambient_energy` 0.06 / `ground_dark_tone` 0.006 (original values). A working data value does not
exist — see the sweep and the night evidence below. NEEDS line at the bottom.

## Retraction

An earlier draft of this note claimed a "0.4 cap the job set". That was false: the brief's step 3
only lists 0.12/0.18/0.25 to try. The `<= 0.4` in the done-check's assert is a check constraint,
not a design cap, and this note does not rely on it. The earlier "data cannot fix it" conclusion
was also under-tested (only 0.4 and 1.0 rendered for east; 1.0 never rendered for the other
scenes). This draft re-renders 0.7 and 0.9 for east and 0.7/0.9 for night, 0.7 for 0800/1700,
and retracts the earlier "largest value inside the cap" choice.

## Cause (proven)

- The NE hillside and its trees are in the sun's shadow at 08:00; with `look.ambient_energy`
  0.06 the shadowed side gets almost no light, so terrain + trunks + canopy render near-black.
- `ground_dark_tone` 0.006 is the second suspect but is **inert here**: Heron Reach's terrain
  carries a `tiles` map, so `AreaBase._apply_tile_materials` paints every terrain surface with
  `terrain_tile.gdshader` (ALBEDO/ROUGHNESS only, standard spatial lighting); the
  `ground_material`/`ground_dark_tone` path is never used for the hillside. Proof: re-rendering
  the east frame with `ground_dark_tone` 0.25 (ambient 0.06) changed 710 of 469k pixels — noise.
- `ambient_energy` is the only data knob that reaches the slab, and `data/daylight.json` scales
  night ambient **linearly** with it (keyframe "0": ambient energy 0.55, so 21:00 ambient ≈
  0.55 × look value). Any value that lifts the day slab lifts night by the same factor; there is
  no data knob that decouples night from day ambient.

## Sweep table (east 08:00 frame, slab crop)

| ambient_energy | mean lum | share <20 | what I see |
|---|---|---|---|
| 0.06 (original) | 18.3 | 0.76 | right half a solid near-black slab |
| 0.12 | 20.3 | 0.68 | still a slab |
| 0.18 | 22.2 | 0.62 | still a slab |
| 0.25 | 24.3 | 0.58 | trunks edge in, mid-slope black |
| 0.40 | 28.5 | 0.48 | trunks/rock wall read, mid-slope still a dark mass |
| 0.70 | 35.8 | 0.28 | slope reads as shaded ground; trunks, bark, wall read |
| 0.90 | 40.2 | 0.20 | hillside reads as shaded forest slope |
| 1.00 | 42.2 | 0.17 | same as 0.9, lit marsh starts to lift |
| 0.06 + dark_tone 0.25 | 18.3 | 0.76 | dark_tone inert (tile shader) |

## Night / day evidence at the readable values (the deciders)

- **night @ 0.70:** far stone wall reads as lit blue-grey stone across the whole background,
  trees visible — a moonless overcast, not night. Regressed vs before (near-black backdrop).
- **night @ 0.90:** same, wall brighter still. Regressed.
- **night @ 0.40 (earlier run):** already noticeably lighter than before (far wall/trees visible);
  a 6.7× ambient jump for a marginal east gain. Regressed.
- **0800 @ 0.70 / 1700 @ 0.70:** sunlit grass and stone not washed, dusk warm — days are fine at
  0.7; it is night that kills it.

So: values ≤ 0.4 keep night dark but leave the slab a near-black mass (0.48–0.76 under 20);
values ≥ 0.7 make the slab read but destroy night (0.55× linear night multiplier). No value in
`ambient_energy` satisfies both criteria; `ground_dark_tone` is inert. The data values cannot fix
this.

## Before/after, all four frames

After = reverted original values, so after is identical to before; descriptions are of the
originals (what the fix would have to change):

- **reed_marsh_east 08:00:** right half of frame a solid near-black slab (hillside, trunks,
  canopy); lit marsh only on the left. Needs ~0.7–1.0 ambient to read as shade.
- **reed_marsh_0800 08:00:** upper band of cedar canopy near-black over the lit marsh; at a
  readable ambient the canopy lifts and stays moody, days hold — so the day side is not the
  blocker.
- **reed_marsh_1700 17:00:** warm dusk, bridge/wall lit, left bank deep shade; holds at 0.7.
- **reed_marsh_night 21:00:** lantern pool over near-black backdrop — the frame that must not
  change; at 0.7/0.9 the far wall becomes visible stone. This is the blocker.

## What is still ugly

- The NE hillside slab at 08:00 (east frame right half) remains a near-black mass in the shipped
  state. Unchanged, reported, NEEDS below.

NEEDS: game/shaders/terrain_tile.gdshader: add a shaded-side ambient lift (floor on shadowed
irradiance, e.g. mix albedo toward a min-light tone when the sun term is 0) so shadowed terrain
reads as shade at ambient_energy <= 0.4 while the daylight.json night multiplier keeps night dark;
data-only cannot fix the Heron Reach slab (slab reads at >= 0.7 ambient, which lifts night 6-11x
because night ambient scales linearly with look.ambient_energy).