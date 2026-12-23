# cliff-repeat — wall detile on the three cliff zones

Job: the `rock` surface (tp_fieldstone.png, `use_triplanar`) of the big cliffs in
cascade_steps / terraced_pool / reed_marsh repeated as an obvious 1 m stamp grid.
Fix: opt-in `use_wall_detile` in `game/shaders/terrain_tile.gdshader` (default false),
passed through from `terrain.tiles.<surface>` like `use_detile`, set true for `rock`
in the three zones. On triplanar wall faces only it (a) shifts each 1 m-high row
sideways by a hashed whole number of texels (n/64 m) and (b) multiplies by a soft
0.82–1.08 brightness field of ~2–4 m patches computed on the 1/64 m texel grid.
No rotation, no blur, one texture sample; without the flag the output is identical.

Frames: `tools/two-view cascade_steps 0 6.2` and `tools/two-view terraced_pool 0 6.0`
into `shots/cliff-repeat/before` and `shots/cliff-repeat/after` (walk/mid/fishing each).

## What I saw in the frames

Caveat first: the four two-view runs did not share one exposure — the same
08:00/clear settings rendered before-cascade_steps and after-terraced_pool dim and
cool, and before-terraced_pool and after-cascade_steps warm and bright. So the
before/after pairs below are compared for TILE PATTERN only; the overall exposure
difference is run-to-run variance in the two-view harness, not the shader change.

### cascade_steps (before)

- walk / mid / fishing: the whole cliff ring is one stamp grid — the same rounded
  stone clump repeats in straight 1 m rows AND columns (vertical alignment between
  rows is obvious on the left and right walls), flat uniform brightness, no
  large-scale variation. The grid reads instantly as a repeated tile.

### cascade_steps (after)

- walk / mid / fishing: the columns no longer line up — each 1 m row is displaced
  sideways by a different amount (staggered courses on the left wall, broken
  vertical alignment on the right wall), and the wall carries soft multi-metre
  brightness patches (upper-right wall noticeably lighter, mid-left darker). The
  stamp-grid read is gone; the wall reads as coursed stone with tonal drift.
- No hard seam line where two rows meet (the shift is a whole-texel offset under
  repeat sampling, and the brightness field is smooth value noise, so row
  boundaries do not show a crack or a brightness step).
- The right-hand x-facing wall shows the stone stretched into tall vertical
  streaks in BOTH before and after (the triplanar projection itself); the detile
  does not make it worse, it just breaks the row alignment on top of it.

### terraced_pool (before)

- walk / mid / fishing: the retaining wall behind the bridge repeats the same
  clump in aligned columns (clearest on the right end of the wall and behind the
  bridge); uniform brightness, grid visible though the wall is shorter than in
  cascade_steps.

### terraced_pool (after)

- walk / mid / fishing: same staggered rows and soft 2–4 m brightness patches as
  cascade_steps (wall darker at the left, lighter toward the right); the aligned
  column stamping is broken. No seam line at row offsets; pixels stay crisp (the
  brightness is constant per texel).

## Verdict

- Grid still visible? Mostly gone on the wall faces: rows no longer share columns
  and the tonal patches break the uniform stamp read. The tile is still recognisable
  as coursed fieldstone (it is one texture, after all), and the x-facing wall keeps
  its pre-existing vertical stretch — that stretch is the triplanar projection, not
  the repeat.
- Rows show a seam? No hard seam or brightness step at the row offsets in any of
  the six after frames; the only visible row structure is the staggered coursing
  itself, which reads as masonry, not as a tiling artifact.

Labels: TESTED for the uniform/pass-through/zone flags/built material (unit test
`tests/test_wall_detile.gd`, 4 passed) and for the frames above (opened every PNG);
the "no seam / grid gone" claims are my read of those frames, not a measurement.

---

# stone-wide (2026-12-23) — 4 m fieldstone tile instead of the 1 m stamp

The row-shift detile above broke column alignment, but the wall still read as one
small stone stamped every metre. Real fix: a new `fieldstone_wide` kind in
`tools/terraced_pool/make_tiles.py` — 256×256 px (4 m at 64 px/m), seamless in x
and y, same palette/mortar as `fieldstone`, irregular coursed stones 12–48 px wide
and 10–26 px high, ~25% biased dark, ~30% mossy, random widths per course so no
rhythm repeats. Installed as `game/assets/textures/tiles/tp_fieldstone_wide.png`.
Shader: new `tile_a_metres` uniform (default 1.0 = identical output; uv divided by
it before sampling tile_a/tile_b), passed through from `terrain.tiles.<surface>`;
the three cliff zones set `tile_a: tp_fieldstone_wide.png` and
`tile_a_metres: 4.0` on `rock`. With
`tile_a_metres > 1` the wall detile skips the 1 m row shift (whole stones would be
cut) and keeps only the soft brightness patches. Nearest filtering unchanged.

Frames: `tools/two-view cascade_steps 0 5.8` and `tools/two-view terraced_pool
2.5 5.0` into `shots/stone-wide/before` and `shots/stone-wide/after` (walk/mid/
fishing each). Same exposure caveat as the section above: the before runs render
dimmer/cooler than the after runs; compare TILE PATTERN only.

## What I saw in the frames

### before (all six)

- cascade_steps: the whole cliff ring is one stamp grid — small same-size rounded
  stones in aligned rows AND columns; the 1 m repeat is the loudest thing on the
  wall. terraced_pool: the retaining wall behind the bridge shows the same small
  stamp repeating; clearest on the right end.

### after cascade_steps (walk / mid / fishing)

- Stones are clearly bigger and varied — small, medium and large blocks with dark
  mortar between them; no aligned columns or rows of identical stones left. A few
  darker and mossy stones break the tone. The wall reads as coursed fieldstone
  masonry, not a stamped texture.
- The x-facing wall on the right keeps its pre-existing vertical stretch from the
  triplanar projection (same in before); the wide tile does not worsen it.
- No seam or cut-stone line where the 4 m tile repeats: the courses run through
  the tile edge and the brightness patches are smooth, so I see no crack.

### after terraced_pool (walk / mid / fishing)

- Same varied coursing on the retaining wall; the small-stamp read is gone. The
  wall is short, so the 4 m repeat never lands twice in view here.

## Verdict

- Grid still visible? No stamp grid left on either wall; the stone sizes and the
  dark/mossy specks break any remaining rhythm at view distance. Caveat: the tile
  still repeats every 4 m, so on a wall taller than 4 m the same large stones
  would echo at that period — weaker than the 1 m stamp, and not visible as a
  stamp in these six frames.
- Rows show a seam? No: row shifting is skipped for wide tiles by design, and the
  brightness patches are the only wall-side variation.

Labels: TESTED for the uniform/pass-through/zone JSONs/built materials (unit test
`tests/test_wall_detile.gd`, 7 passed), the tile generator (`python3 -m unittest
tools/tests/test_make_tiles.py`, 21 passed) and for the frames above (opened all
twelve PNGs); the "grid gone / no seam" claims are my read of those frames, not a
measurement.