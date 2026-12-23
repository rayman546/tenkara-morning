# Two-view pitch renders — reed_marsh bank spot (-5, 5.5)

2026-12-23, crew job `pitch-renders`. Renders for Topher's pitch pick
(`docs/design/2026-12-22-two-view-camera-fish-shadows.md`, gate: 35 / 45 / 55 deg).
Rainy dawn (05:0x), rain on, hidden window, real renderer. Every frame below was opened
and is described from what I saw.

**Tool note:** `tools/two-view --pitch` is broken: its pitch eval embeds `Game.tuning.get(...)`
mid-expression, which gshot's `_eval` cannot resolve (only a *leading* autoload name is stripped),
so the override fails with `Invalid named index 'Game'` and frames render at the area default 50 deg.
Frames here were produced with `tools/gshot` directly using equivalent scenarios
(`.crew-scratch/two_view_<pitch>_<sprite>.json`, pitch eval rewritten with a literal fov 32.0).
`tools/two-view` itself was not touched.

## Frames (all opened)

- `shots/pitch-renders/35_stretch/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders/35_tilt/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders/45_stretch/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders/45_tilt/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders/55_stretch/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`
- `shots/pitch-renders/55_tilt/reed_marsh_walk.png` / `_mid.png` / `_fishing.png`

The six `walk` frames are the unchanged low camera and look the same in every set: pier, pond,
backdrop trees, no voids. They carry no pitch/sprite information, so the notes below are about the
`mid` and `fishing` frames.

## What looks wrong, per set (from the frames I opened)

### 35_stretch
- fishing: water reads well (top ~40% of frame, edges run past frame, no grey void); angler is
  vertically stretched (~1/cos 35) — torso and hat read elongated but still a person; hat edge is
  slightly soft/blurry. Reed clumps right of the pier read as clumps from above, not lines.
  White cast-range arc and fly swirl visible on the water; nothing covers the water except rain.

### 35_tilt
- fishing: water reads best of the 35 pair (widest water band); angler tilts toward camera and
  reads as a crouched stub — hat nearly gone, silhouette much weaker than stretch. Same arc/swirl,
  no voids, reeds fine.

### 45_stretch
- fishing: water band narrower; angler clearly stretched (wide hat, long torso) but unmistakably
  a person standing at the bank. Pier deck and side rails read from above; reed clumps fine;
  no voids; arc and swirl visible.

### 45_tilt
- fishing: water band wide and clean; **angler is nearly invisible** — a flat dark smudge on the
  grass where he stands, not readable as a person. This is the first set where tilt loses the
  character entirely. No voids elsewhere.

### 55_stretch
- fishing: water band narrow (top ~25%); angler stretched with a soft double-image/ghost above the
  hat (stretch artifact), silhouette still readable. Pier, arc, swirl fine; reeds fine; no voids.

### 55_tilt
- fishing: **angler effectively invisible** — a tiny dark dot/smudge on the grass; water, pier,
  arc and swirl are the only readable elements. This run also spammed renderer
  `ERROR: Condition "!v.is_finite()" is true.` lines in both mid and fishing shots (tilt math
  producing non-finite values at this pitch); frames still saved.

## Cross-cutting observations (only what the frames show)

- **Void / see-through:** none in any fishing or mid frame; ground, water and bank run past the
  frame edges in every view.
- **Cards turning into lines:** the right-bank reeds and grass stay readable clumps from above in
  all six fishing frames (crossed/tilted cards working); the dark backdrop trees are only in the
  walk view and read as backdrop blobs, fine there.
- **Angler shape:** stretch keeps a readable (if elongated, slightly soft-hatted) person at 35 and
  45, with a hat ghost at 55; tilt degrades fast — stub at 35, smudge at 45, dot at 55.
- **Shadows readable:** not judgeable — no fish shadows exist in these builds yet (shadow visuals
  are build-order item 6). The only dark water shapes are the fly swirl and the white aim/cast
  arc, which read as UI, not fish.
- **Anything covering water:** nothing but rain streaks; no tree/signpost/foreground strip over
  the water or angler in any fishing frame.

Nothing was fixed; this note only lists frames and observations.