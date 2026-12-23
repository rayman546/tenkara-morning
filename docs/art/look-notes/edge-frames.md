# Edge frames — look notes (what is wrong at the map edges)

Method: `tools/edge-frames <area> <outdir>` (08:00, clear, steady light via the two-view method;
walking view). Reachable spots nearest each bounds corner / side middle via the zone_sweep flood
fill. Frames in `shots/edge-frames/<area>/` (24 frames; not committed). Every frame below was
opened and read. Nothing fixed — notes only.

Recurring problems across areas:

- **Void band under the camera-side (max_z) edge**: terraced_pool and cascade_steps south edges
  show a flat grey strip where the ground simply ends below the grass lip.
- **Terrain/water ending in mid-air**: several edges cut hard to the grey sky with no shore
  treatment (terraced_pool W/E sides and 3 corners, reed_marsh W/E corners).
- **Stretched stone**: the retaining-wall stone texture renders as huge pale ellipses in
  cascade_steps and reed_marsh wall frames.
- **Foreground leaf occluders**: blurred canopy blobs block 30–60% of some corner views
  (terraced_pool corner_maxx_maxz and side_minx_midz, cascade side_minx_midz/side_maxx_midz,
  reed_marsh corner_minx_minz).
- **Unlit black terrain sides**: reed_marsh east frames are half black with no surface detail.

## terraced_pool

- corner_minx_minz: left edge is a hard cut — hillside slope plane with stretched stone side,
  grey void beyond; right edge also void. Wall in front of angler reads fine.
- corner_maxx_minz: right edge drops off with exposed brown slope side and grey void beyond;
  canopy blocks most of the sky.
- corner_minx_maxz: left edge hard cut, slope side + grey void; a tree trunk intersects the
  slope plane; terraces/pond/bridge behind look fine.
- corner_maxx_maxz: right edge void with brown slope side; water ends mid-air at the right;
  large blurred leaf blob blocks the top-right foreground.
- side_midx_minz: dense forest wall hides the edge entirely (no void visible); canopy blocks
  the view — edge is invisible from inside, which is its own problem (no reason to fix blind).
- side_minx_midz: left edge: stone wall cut in mid-air with sky beyond; water ends at the left
  edge; blurred leaf blob in the left foreground.
- side_maxx_midz: water ends mid-air on the right with void beyond; big dark blurred shape at
  the right edge; angler wades mid-water at the spot (fine, but the spot is in the pond).
- side_midx_maxz: bottom of frame is a flat grey void band under the grass lip (camera-side
  edge cut). Exit prompt visible here (expected — that is the town exit side).

## cascade_steps

- corner_minx_minz: no void; canopy dense; lower-left wall stones read as large stretched
  pale ellipses.
- corner_maxx_minz: grey void top-right beyond the tree line; right wall is an unlit flat dark
  plane; canopy blocks most of the view.
- corner_minx_maxz: bottom band is flat grey void under the grass strip (camera-side edge
  cut); left slope side exposed; terraces/waterfall behind fine.
- corner_maxx_maxz: bottom grey void band; right terrain edge hard cut with dark side and void
  beyond; signpost stands in front of the angler (blocks him at this spot).
- side_midx_minz: wall stones stretched into huge pale ellipses; canopy blocks the top; no void.
- side_minx_midz: left foreground is a heavy blurred occluder (slope/leaves); wall stones
  stretched; right water and falls read fine.
- side_maxx_midz: right third blocked by a dark blurred leaf blob; wall stones stretched; left
  water/falls fine.
- side_midx_maxz: bottom grey void band under the grass; angler stands in the pond with only
  head/hat above water (wade depth — fine, but note it); falls/pond read fine.

## reed_marsh

- corner_minx_minz: huge blurred leaf blob covers the top ~60% of the frame; view mostly
  occluded; lower part dark.
- corner_maxx_minz: right half is near-black unlit terrain side with no detail; left lit;
  white aim-ring arc on the ground (normal UI/aim artefact, noted for completeness).
- corner_minx_maxz: left edge hard cut — exposed wall side plane and wide grey void beyond;
  bridge/water right read fine.
- corner_maxx_maxz: right edge hard cut with brown slope side and void; water ends at the edge;
  rod line stretches across the frame (normal).
- side_midx_minz: wall stones stretched into large pale ellipses; angler wades in front of the
  wall; canopy above; no void.
- side_minx_midz: thin grey void sliver at the left edge; blurred trunk/leaves left foreground;
  water right reads fine.
- side_maxx_midz: right third near-black unlit region; grey void sliver top-right; water ends
  right at a dark slope.
- side_midx_maxz: top band is a blown-out orange blurred tree line (reads like a wall of fire —
  DOF-blurred sunlit trunks at the far edge); right side dark; pond/bridge read fine.
## edge_apron (terraced_pool, cascade_steps): the camera-side void band is gone

Opt-in `edge_apron` in the two area JSONs adds `EdgeApron_w/_e/_s` shelves (AreaBase,
scenery only). 16 frames in `shots/apron/<area>/` (08:00 clear, walking view), **every one opened**.
First apron pass still showed the south grey band: the shelves were backface-culled (the shared
terrain shader is `cull_back` and one winding deleted a whole side). Fixed with a cached
double-sided copy of `terrain_tile.gdshader` in `area_base.gd`; the frames below are post-fix.

- **terraced_pool** — south void band GONE: `side_midx_maxz` and all three maxz corners now show
  a DOF-blurred grass shelf where the flat grey strip was. West/east edges: the hard cuts at
  `side_minx_midz` / `side_maxx_midz` / `corner_minx_maxz` / `corner_maxx_maxz` no longer show grey
  void beyond (slope, water and dark banks fill those pixels now); the teal sliver at the left of
  `corner_minx_maxz` is pool water past the west slope, not void. REMAINS: flat grey environment
  patches above the tree line in the north corners and top corners of the south views (sky below
  the horizon, not a ground-edge void; the apron is ground-level scenery and does not touch it).
- **cascade_steps** — south void band GONE in `side_midx_maxz` and both maxz corners (blurred grass
  shelf under the falls/pond). REMAINS: the grey patch top-right of `corner_maxx_minz` (sky above
  the tree line, same class as above); the stretched pale wall-stone ellipses and the leaf
  occluders noted earlier are untouched by this job.
- The w/e shelf tops are not directly visible in these frames (terrain slopes and foreground
  occluders hide them from the walk camera); their geometry (exact terrain edge heights, level
  outward, south corners covered) is covered by `tests/test_edge_apron.gd`.
- reed_marsh has no `edge_apron` field and no apron nodes; its notes above are unchanged.

## slope-stone: sloped side banks no longer smear (terraced_pool, before/after)

Opened every corner and side frame in `shots/slope-stone/before` and `/after` (terraced_pool,
`tools/edge-frames`, 08:00 clear). **Before:** corner_minx_minz and side_minx_midz show the west
bank's sloped face smeared into long diagonal stone streaks, and the water-line ramp streaks the
same way; the near-vertical west wall reads as clean round fieldstones. **After:** the ramp and the
leaning bank faces show whole stones that follow the slope (pattern rotated to the face, size and
shape kept — no streaks); the west wall's stones stay whole but the pattern is rotated where the
bank normal is diagonal, which reads slightly "chiselled" at frame distance — accepted, it is the
slope-following projection, not a smear. Debug renders (`.crew-scratch`, not shipped) confirmed the
cause: the fixed |ny| <= 0.55 plane pick flips the projection mid-face on diagonal banks and both
picks foreshorten the face by h = length(vec2(nx, nz)); the fix (terrain_tile.gdshader, gated on
`use_wall_detile` only) measures uv with a continuous in-face horizontal axis and divides the
vertical coordinate by h on wall faces (by h*ny on floor-branch slopes), world-space only so nothing
swims, still quantized to the 1/64 m texel grid. Other areas are untouched (flag off). Full suite:
815 passed, 4 failed — the 4 are pre-existing `test_edge_apron.gd` zone-data failures, unrelated to
this change (this job's files are the shader, this test, and these notes).
