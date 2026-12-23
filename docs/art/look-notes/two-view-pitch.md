# Two-view pitch renders — reed_marsh, bank + pier, clear-morning rerun

2026-12-23, crew job `pitch-renders-2`. Rerun of `pitch-renders` with the fixed `tools/two-view`
(`--pitch` now overrides `_cam_fishing` with a literal fov; no more hand-written gshot scenarios).
Two spots on reed_marsh: bank (-5, 5.5) and pier (-5, 0.0); pitches 35 / 45 / 55; `--sprite
stretch` and `tilt` each; `--hour 8 --weather clear`; hidden window, real renderer. Every frame
below was opened and is described from what I saw. Nothing was fixed.

**Weather note (seen, not fixed):** 5 of the 12 runs still show rain streaks over land and water
despite `--weather clear`: `bank_35_stretch`, `bank_55_tilt`, `pier_35_stretch`, `pier_45_stretch`,
`pier_55_tilt` (all three views of each). The other 7 runs are dry. Rain is per-run (same spot and
pitch appear both ways across sprite modes), so it looks like the weather override/blend not always
landing before the shots, not a pitch/sprite/spot effect.

## Frames (all 36 opened)

- `shots/pitch-renders-2/bank_35_stretch/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/bank_35_tilt/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/bank_45_stretch/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/bank_45_tilt/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/bank_55_stretch/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/bank_55_tilt/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/pier_35_stretch/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/pier_35_tilt/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/pier_45_stretch/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/pier_45_tilt/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/pier_55_stretch/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders-2/pier_55_tilt/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`

The twelve `walk` frames are the unchanged low camera (pier, pond, backdrop trees, bank grass);
they carry no pitch/sprite information. They were opened and show no voids; rain streaks appear in
exactly the five rainy runs listed above. Notes below are about the `mid` and `fishing` frames.

## What looks wrong, per set (from the frames I opened)

### bank_35_stretch (rain)
- fishing: water band top ~45%, runs past frame edges, no void. Angler stretched (~1/cos 35),
  still a person; hat edge soft. White cast arc + fly swirl read on the water. Rain streaks cover
  the water. No fish shadows. Left-edge foreground plants a soft pale blur.

### bank_35_tilt (dry)
- fishing: widest water band of the bank pair; angler tilts toward camera, reads as a crouched
  stub but hat + vest survive. Strong tilt-shift blur: pale foreground blob left, right reeds soft.
  Arc + swirl fine; no rain; no fish shadows.

### bank_45_stretch (dry)
- fishing: water band ~40%; angler stretched, unmistakably a person at the bank. Arc + swirl fine;
  left foreground blur blob; reeds clumps; no rain; no fish shadows.

### bank_45_tilt (dry)
- fishing: water band wide and clean; angler now reads as a tilted person (hat, vest, legs) — much
  better than the old rainy run's smudge. Arc + swirl fine; left blur blob; no fish shadows.

### bank_55_stretch (dry)
- fishing: water band ~35%; angler stretched but readable, no double-image ghost this time.
  Arc + swirl fine; right reeds soft from tilt-shift; no fish shadows.

### bank_55_tilt (rain)
- fishing: water band narrow; angler tilted, still readable as a person. Rain streaks over water
  and grass; arc + swirl fine; no fish shadows.

### pier_35_stretch (rain)
- fishing: camera high over the pier; angler stretched, readable. Big white aim circle rings the
  pier. A blurred orange railing blob sits bottom-centre and covers water there. Rain streaks.
  Small dark fish-like slivers on the water left and right of the pier — visible but tiny.

### pier_35_tilt (dry)
- fishing: angler tilts, reads as a stub-person; white circle; blurred orange railing blob bottom
  covers water; no rain; no readable fish shadows (water otherwise clean sparkle).

### pier_45_stretch (rain)
- fishing: pier runs to the bottom edge with the blurred orange railing blob covering water bottom;
  angler stretched, readable at top; big circle; rain streaks; one small dark fish sliver left of
  the pier.

### pier_45_tilt (dry)
- fishing: railing blob bottom covers water; angler tilted, readable; swirl at bottom inside the
  circle; no rain. The `mid` frame shows two small dark fish shapes right of the pier — the only
  clearly fish-readable shadows I opened at this pitch.

### pier_55_stretch (dry)
- fishing: top-down along the pier; angler stretched, head near the top frame edge; big circle +
  swirl; no railing blob (grass at bottom). Dark fish shapes visible on the water left and right
  of the pier in both `mid` and `fishing` — visible, small, readable as fish in `mid`.

### pier_55_tilt (rain)
- fishing: angler readable at top, tilted; circle + swirl; rain streaks over water; small dark
  fish sliver left of the pier; blurred grass bottom.

## Cross-cutting observations (only what the frames show)

- **Void / see-through:** none in any mid or fishing frame; ground, water and bank run past the
  frame edges everywhere.
- **Cards turning into lines:** reed clumps and bank grass stay readable clumps from above in all
  twelve fishing frames; no sheet-edge line artifacts anywhere.
- **Angler shape/blur:** stretch stays a readable (elongated, hat slightly soft at 35) person at
  all three pitches; tilt is readable at 35 and 45 (stub-person) and acceptable at 55 — the old
  "invisible at 45/55" failure did not reproduce in the dry runs. Tilt-shift blur is strong at the
  frame edges in every fishing frame (left foreground blob on the bank spot; railing/grass blob at
  the bottom on the pier spot).
- **Fish shadows:** bank spot shows none in any frame (water band too far/edge-on). Pier spot shows
  small dark fish silhouettes in several runs (`pier_35_stretch`, `pier_45_tilt` mid,
  `pier_55_stretch`, `pier_55_tilt`): visible but tiny, and in `fishing` frames partly crossed by
  the white aim circle or rain. Readable as fish only in the closer `mid` views.
- **Anything covering water:** the blurred out-of-focus pier railing blob covers the bottom water
  in most pier fishing frames; rain streaks cover water in the five rainy runs; the white aim
  circle and fly swirl read as UI. No tree/signpost strips over the water.

Nothing was fixed; this note only lists frames and observations.