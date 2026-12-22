# Octopath proof zone ("Terraced Pool") — design

Date: 2026-12-21. Owner: Topher decides; Claude builds the Blender kit, textures and look data; the crew
does the Godot wiring. Branch `look-proof/terraced-pool` (worktree `~/Games/vibes/tm-look-proof`), off
`origin/main` at `9a3b49d`. Nothing here touches `stream2`, `circumference_pond`, `town` or `main`.

## Intent

Topher is not happy that the look is too far from Octopath (DESIGN.md already adopted "real HD-2D, heavy
Octopath lean" on 2026-12-10; the game doesn't deliver it). We compared clear-weather Cedar Brook
(`tenkara-reference/review/2026-12-21-look-gap/stream2_clear_0800.png`) with the references in
`tenkara-reference/octopath/` and found five gaps. This project builds ONE new standalone zone that closes
all five at once, so Topher can judge the look on a single frame before any of it is applied to a real area.

Target frames: `octopath/artstyle_ot2_1971650_sunlit_steps.jpg` (form, stone, grass lip, dressing) and
`octopath/yt_hd2d_12_all_seven_layers.jpg` (the 7-layer stack: flat tiles, upright cards, lit diorama, point
lights + shadows, texel-matched pixels, DOF, bloom/shafts/vignette).

## The five gaps (what the zone must fix)

1. Form: stream2 is three flat horizontal strips (far cliff slab, water, sand bank). Octopath is stepped
   blocks with vertical stone faces, stairs, a crossing and a bend in the water.
2. Light and contrast: the far cliff reads near-black in sunlight; Octopath has bright warm lit faces against
   deep cool recesses.
3. Texel scale: ground and rock textures are coarser than the angler's pixels. Canon is 64 px/m
   (1 texel = 1 sprite pixel).
4. Edge lip and dressing: ledges are razor-straight and the bank is bare sand. Octopath breaks every edge
   with grass fringe, roots, pebbles, tufts and flowers.
5. Composition and air: no foreground framing, no shafts or mist, nothing overlaps. Octopath frames the
   bottom corners with blurred foliage and has light shafts and mist at the focal point.

## Goals

- One new playable zone, "Terraced Pool", loadable by its scene (`gshot` loads it directly) and NOT linked
  from any existing area. A terraced pool with a mid-stream island and a wooden footbridge:

```
 far terrace: grass lip, trees, mossy stone face (sunlit)
      \ stone stairs
  +------+   ~~ water bends ~~   +---------+
  | bank | ~~  island + wooden   ~~| terrace |
  +------+ ~~  footbridge    ~~   +---------+
  foreground: blurred fern/bush cards in both lower corners
```

- Warm lantern on the near terrace (uses the existing `trail_lantern.glb` and lantern light curve), light
  shafts and mist at the pool, vignette on.
- A deliverable Topher can judge in one look: a comparison sheet (new 08:00 clear | stream2 before |
  Octopath target) and `look_stats` numbers, plus 17:00 clear and a night shot.

## Non-goals

- No change to `stream2`, the pond or the town. No travel link, no NPCs, no fishing balance, no species data
  beyond what the zone needs to load (copy a minimal ecology entry; fishing in the zone is not part of this
  proof).
- No Terrain3D in this slice (stays installed, unused, for a later decision). No edge-transfer travel.
- No new character art. No changes to Topher's uncommitted `addons/` or `project.godot` edits.

## Anti-goals (a failure even if it technically works)

- Washed-out or blown-out highlights; `look_stats` bright%/std must land in the Octopath reference band.
- The zone looking good only because of a camera trick (frames must use the normal game camera and the same
  gshot path as other areas).
- Texture that is crisp in a close-up but mush at the game camera.
- A zone that needs special-case engine code to look right. Any engine change must be small, general and
  documented (see "Engine/data changes").

## Constraints

- Canon scale: 64 px/m, ground tiles 64x64 px, nearest filtering, lossless import (DESIGN.md "Canonical scale
  and camera"). The brief's "32 px/m" is wrong; `tools/GODOT-NOTES.md` carried the same stale line and is
  corrected on this branch.
- Angler 1.8 m; camera per DESIGN (narrow FOV, ~35 deg pitch). Walkable banks stay flat and readable.
- Blender 5.3 headless via blendkit/`part-crafter`-style scripts; explicit `.glb` export, applied transforms.
  Godot 4.7.2. Draw-call budget stays within the existing look budget (about 450).
- Assets: new textures generated or painted into the repo's tile folders are fine to commit; reference
  images and anything from `tenkara-reference/` are never committed (public repo).
- Saves: every run uses a private `XDG_DATA_HOME` (gshot already forces it); the real save is never touched.
- Crew workers are Qwen4; they get tests-first jobs with exact specs, never open-ended art direction.
- No GUI computer use; CLI only.

## Approaches considered

A. Blender-built kit for everything solid, Godot cards for dressing (CHOSEN, Topher approved 2026-12-21).
   Terraces, stairs, island and bridge are one set of `.glb` modules assembled in Blender into one zone mesh,
   baked to a height grid with the existing `terrain-bake`, so walking, `ground_y`, tests and water all work
   unchanged. Grass fringe, tufts, flowers and foreground foliage are Godot cards from the existing
   vegetation system. Trade-off: more Blender hand work, but zero new engine surface and it matches what the
   references actually are (blocks plus cards).
B. Terrain3D heightmap for the zone with Blender only for rocks. Rejected for this slice: it smooths the
   ground into hills (the opposite of the references), needs a new ground-height adapter and headless-test
   work, and splits the look across two systems. Its painted splat and foliage instancer may help later for
   dressing density; revisit after Topher judges the proof.
C. Fix shared lighting/texture/dressing everywhere with no new form. Rejected by Topher: cheaper per area
   but does not fix the cliff.

## Design

### 1. Stepped diorama form (Blender)

- One generator script `tools/terraced_pool/build_zone.py` (headless Blender 5.3) builds: 2 near-bank
  terraces and 1 far terrace as projecting stone blocks with vertical faces; a stone stair run; a mid-stream
  island; a plank footbridge (reusing the existing `p_footbridge_walk.glb` is acceptable if it reads right);
  a water pocket that bends once (focal pocket under the bridge). Terrace tops are flat walkable grass/dirt
  with a deliberate jagged lip so the edge is not a straight line.
- Faces get real modelled relief (stone courses and overhang offset of 0.1 to 0.2 m) so the light has
  something to catch and recesses go dark.
- Output: `game/assets/models/terraced_pool_terrain.glb` plus its `.kit.json`; baked height
  `data/areas/terraced_pool_height.json` via `tools/terrain-bake`, checked by `tools/terrain-check`.
- Each new module is looked at with `tools/model-shot` in the game lighting and camera before assembly.

### 2. Sun angle and contrast

Findings (verified in code, 2026-12-21):

- `data/daylight.json` binds 08:00 to `anchor` and 16:00 to `anchor_mirror`, built from the area's own
  `look.sun_rotation_deg` (anchor: elevation = -x, azimuth = 180 - y; mirror: azimuth = 360 - az). The pond
  already overrides it per area. So `sun_rotation_deg` in the zone's area JSON is enough: NO new per-area
  azimuth field is needed. (This reverses the earlier plan.)
- stream2 uses the global default `[-14, 32, 0]`: elevation 14 deg, azimuth 148 deg (SSE) at 08:00. A
  camera-facing (south-facing) wall has an incidence cosine of about 0.82 to that sun, so the far cliff
  being near-black is probably NOT a sun-angle problem. Its look values (`cliff_base_color` about 0.12 to
  0.17, `cliff_albedo_scale` 0.85) make the albedo nearly black. Task 1 of the build is a diagnostic
  render (unlit albedo vs lit) to settle this before any tuning, because it decides whether the fix is
  light or material.
- 17:00 interpolates from 16:00 `anchor_mirror` toward 19:00 `[10, 270]` at one third: for a 14 deg
  anchor it is about 12.7 deg elevation, azimuth about 231 deg (south-west), and the daylight sun-energy
  multiplier is falling, which is why the 17:00 stream2 frame is dim and blue. Planned zone value:
  `sun_rotation_deg [-30, 28, 0]` (08:00: 30 deg, az 152; 16:00: 30 deg, az 208; 17:00: about 23 deg, az
  about 228), with terrace faces oriented to catch both. This is a starting point; tuning is a crew job
  with `look_stats` as the check, and 08:00 plus 17:00 must both pass.
- Contrast comes from lit faces vs recesses: modelled overhangs (section 1), a darker cool ambient, and
  sun energy raised only until `look_stats` `bright%` and `p90` sit in the reference band.

### 3. Texel-matched materials

- New 64x64 tiles (nearest, lossless): stone block course, cobble path, grass top, dirt/shore, mossy stone.
  Palette-limited pixel art in the style of the Octopath references; each tile 1 m wide at 64 px/m so one
  texel equals one angler pixel. Generated procedurally in Python (seeded, deterministic, diffable) and
  hand-tuned; installed through `tools/tile-install`.
- Mapped with world-aligned UVs so the 64 px/m density holds on every face (triplanar already exists for
  rock in the area terrain shader). Verified by a texel-density check script on the baked mesh.

### 4. Edge lip and ground dressing

- Grass-fringe cards along every terrace lip (placed by script from the lip edge polyline in the Blender
  build output), plus roots, pebbles, tufts and wildflowers scattered by seeded rules on walkable tops;
  nothing walkable stays bare. Uses the existing foliage/vegetation card system and `MultiMeshInstance3D`.
- Placement data lives in the area JSON (`props` / foliage block) so it is diffable and testable (no
  walkability blocked, density counts, budget).

### 5. Composition and atmosphere

- Foreground foliage strip (existing `ForegroundProps`) with fern/bush cards in both lower corners, DOF
  blurred; light shafts and mist at the pool (existing mist/FogVolume settings in the area `look`);
  vignette via look values. Existing systems only; tuning via area `look` keys.

### Engine/data changes (kept small and general)

- New area `terraced_pool`: `data/areas/terraced_pool.json`, `game/scenes/terraced_pool.tscn` (same
  `area_base.gd` script as the other areas), height json, registry entries needed to load it. No link from
  any other area; reachable by `gshot` scene path only.
- No new look keys expected. If the diagnostic shows a needed key, it is added to `look.json` with a
  default that leaves all existing areas unchanged (proved by the existing look tests).

## Verification and deliverable

- Per module: `tools/model-shot` in game lighting and camera.
- After adding any `class_name` script: `godot --headless --path . --import`. Full suite `tools/run-tests`
  with zero regressions (baseline 674 on the combined play build; main 657).
- Frames via `tools/gshot` with a private data dir: clear 08:00, clear 17:00, night (lantern lit).
- `tools/look_stats.py` on the new zone frames and on the Octopath reference frames; a comparison sheet via
  `tools/look_compare.py` with three panels: new proof zone (08:00 clear), `stream2_clear_0800.png` (before),
  `artstyle_ot2_1971650_sunlit_steps.jpg` (target). Frames and sheet are copied to
  `tenkara-reference/review/` for Topher.
- STOP once the sheet and numbers exist. Nothing is merged to `main`, and nothing is applied to Cedar Brook,
  the pond or the town, until Topher has judged the proof.

## Decided by Topher

- One-area proof, new standalone zone, existing areas untouched (2026-12-21).
- 64 px/m (not 32); stale 32 px/m note corrected in `tools/GODOT-NOTES.md`.
- Terraced pool with a mid-stream island and wooden footbridge, near-terrace lantern.
- Separate branch/worktree; no Terrain3D in this slice; CLI only.

## Calls I made (change freely)

- No per-area azimuth field: the existing `sun_rotation_deg` anchor is sufficient (verified above).
- Sun starting value `[-30, 28, 0]`; to be tuned by `look_stats`, not by eye alone.
- Dressing uses existing card/foreground systems rather than Terrain3D's instancer.
- Fishing/ecology in the zone is out of scope; the zone loads with minimal species data.
- Reuse `p_footbridge_walk.glb` for the bridge if it fits the look; otherwise model one.
- Blender kit and look tuning are done by Claude; only the data/scene/test wiring goes to the crew.

## Left to the builder

Exact module dimensions, the water bend shape, stair count and run, the palette per tile, the card
placement rules and densities, the crew queue split (tomato large jobs, msi small), and the order of the
build (diagnostic render first, then kit, then tiles, then area wiring, then dressing, then look tuning,
then frames and sheet).
