# Heron Reach shaded hillside — fixed with a per-area night ambient key (2026-12-25, heron-shade-fix)

Rendered with `GSHOT_FAST=1 GSHOT_TIMEOUT=300 tools/gshot tests/scenarios/<scene>.json <outdir>`.
East frame from `tests/scenarios/reed_marsh_east.json` (angler moved to (12.0, 0.55, 6.5) before
the shot). Every PNG below was opened and read. Frames are 936×501. Slab crop for the table:
x 0.62–0.95, y 0.50–0.85; mean luminance 0–255 and share of pixels under 20 (PIL).

**Status: FIXED.** `data/areas/reed_marsh.json` now carries `ambient_energy` 0.7 with the new
optional look key `ambient_energy_night` 0.06. `SceneLook.apply_daylight` bases the ambient energy
on `ambient_energy`, or — when the look has `ambient_energy_night` — on
`lerpf(ambient_energy, ambient_energy_night, moon_glow_at(hour))` (moon_glow is 0 by day, 1 at
night, ramps at dusk 18.5→19.5 and dawn 05.0→06.0 per `data/daylight.json`), multiplied by the
daylight keyframe ambient energy as before. Absent key = unchanged; no default was added to
`data/look.json`. Night therefore stays at the old 0.06 base while days run at 0.7.
`ground_dark_tone` stays at 0.006 (inert for this terrain, see below).

Tests: `tests/test_night_ambient.gd` (night key tracks moon_glow at 12:00/22:00/02:00/19:00; an
area without the key is byte-identical to the old formula at 02:00/08:00/12:00/19:00/22:00) and
`tests/test_reed_marsh.gd::test_ambient_energy_keys` (pins ambient_energy >= 0.5,
ambient_energy_night <= 0.1). Full suite green (927 passed, 0 failed) at fix time.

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
  0.55 × look value): any single value that lifts the day slab lifts night by the same factor.
  The fix decouples the two with `ambient_energy_night` + `moon_glow_at(hour)` instead of
  touching the daylight keyframes or a shader.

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

The sweep ran before the night key existed (a flat 0.7 lifted night too, see below); the shipped
fix pairs the 0.7 day value with the 0.06 night value so only the day side moves.

## Night evidence that drove the design

- **night @ flat 0.70 (old knob):** far stone wall reads as lit blue-grey stone across the whole
  background, trees visible — a moonless overcast, not night. Regressed.
- **night @ flat 0.90:** same, wall brighter still. Regressed.
- **night @ 0.70 + ambient_energy_night 0.06 (shipped):** the lantern pool over the near-black
  backdrop is unchanged — mean absolute pixel difference vs the old night frame (shots/heron-shade/
  after/reed_marsh_night.png, 21:00) is 0.64 below y 0.85 and 0.11 above y 0.12 (0–255 scale;
  1.33 full-frame) — renderer/anim noise, not a lighting change. Night stays dark.

## After: the four shipped frames (shots/heron-shade/fixed/, all opened)

- **reed_marsh_east 08:00:** the right-hand hillside now reads as a shaded slope — trunks, bark
  and the stone wall edge in, canopy readable; the lit marsh on the left is unchanged. The slab is
  no longer a near-black mass.
- **reed_marsh_0800 08:00:** sunlit marsh, bridge and pier hold; the upper cedar canopy is dark but
  the trunks read against it — moody, not washed.
- **reed_marsh_1700 17:00:** warm dusk with god rays, bridge/wall lit, left bank in deep shade;
  holds at 0.7.
- **reed_marsh_night 21:00:** lantern pool over the near-black backdrop, far wall/trees barely
  visible — the frame that must not change, and it matches the old night frame (numbers above).
- **19:00 (throwaway `.crew-scratch/reed_marsh_1900.json`, opened):** natural dusk — darker than
  17:00 but the bridge and marsh stay warmly lit, the lantern is on, god rays still slant until
  their 19:30 cut-off, and the background has already dropped toward night. The dusk ramp reads as
  one continuous fade, not a step.

## What is still ugly

- The NE hillside at 08:00 is readable shade now, but the deepest shadow pocket on the far right
  stays dark until the sun moves; accepted as shade (the sweep's 0.9/1.0 rows were brighter
  alternatives that lifted the lit marsh too).