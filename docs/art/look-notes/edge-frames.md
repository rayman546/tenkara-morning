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

## apron-look: edges measured, not guessed — both reported defects do NOT reproduce in the current build

Job frames in `shots/apron-look/before/<area>/` and `shots/apron-look/after/<area>/` (16 each, 08:00
clear, walking view), **every one opened**. Measurements (headless probes, no heightmap printing):

- `EdgeApron_w/_e/_s` exist in both scenes, `visible == true`, winding **all up** (terraced: 6144/6144
  w,e and 8192/8192 s triangles with +y normals; 0 down), bounds start at the terrain edge and run
  `metres` outward (terraced grid x −16..16, z −14..10 at 0.12 m; south shelf y 1.95..3.0).
- Every off-grid tree stands on the apron surface: piecewise-linear surface height at (x,z) matches
  the holder's y within 0.01 m for all sampled trees (the JSON y happened to equal the surface).
- Hiding `EdgeApron_s` in the running scene (gshot eval) makes a flat grey void band appear at the
  bottom of the south view; hiding the east apron replaces the lit shelf with grey void. So the
  olive band at the bottom of the south frames **is** the south apron, and the shelf under the
  edge cedars **is** rendered — neither reported defect (grey bottom band; cedars on bare sky) is
  present in the current build's frames.
- The "cedar hanging over nothing" read at the east corners is a grazing-angle/shading artefact:
  at 08:00 the east shelf is edge-on and in shadow, so it renders as a dark slope band and the
  trunk base lands exactly on its top line. Ground is there (measured); it just reads dark.

Changed: `area_base.gd` now snaps an off-grid tree to `_edge_apron_surface_height()` (piecewise
linear between along-edge node rows, same interpolation as the mesh) instead of trusting the JSON
y, so the footing contract holds even if a zone's tree y drifts. `tests/test_edge_apron.gd` gains
three assertions: `test_apron_trees_stand_on_apron_surface` (base vs surface ≤ 0.1 m for every
off-grid tree on an apron strip, both zones), `test_apron_mesh_winding_faces_up` (0 down-wound
triangles per apron), `test_south_apron_spans_grid_below_south_edge` (south shelf visible, spans
full grid width from the south edge `metres` outward). `test_terraced_pool` / `test_cascade_steps`
pass unchanged.

Still wrong after this job (opened in the after frames):

- Grey environment patches above the tree line at the north corners and top of south views (sky
  below the horizon — not ground-edge void; out of apron scope).
- East shelf reads as a dark band at the east corners (grazing + shadow); the trees stand on it.
- Stretched pale wall-stone ellipses and foreground leaf occluders noted above: untouched.
- reed_marsh: no `edge_apron`, untouched by this job.

## slope-stone: the slope-aware projection was undone (terraced_pool side-slope streaks remain open)

The slope-stone attempt (a90c9ee) replaced the wall uv on `use_wall_detile` surfaces with a
slope-aware per-fragment projection (continuous in-face axis, vertical coordinate divided by
h = length(vec2(nx, nz))). It was **undone**: the zone walls are bumpy, so neighbouring facets
carry different normals and the projection jumps between them, shattering the rounded stones into
sharp shards (terraced_pool corner_minx_minz: whole rounded stones before, rubble after). The
shader block was removed so uv is again the pre-a90c9ee world-axis projection, and the test that
asserted it was dropped. Re-rendered `tools/edge-frames terraced_pool` into
`shots/slope-stone-undo/` and opened corner_minx_minz / corner_minx_maxz: the front-wall stones
are whole and rounded again. The original stone streaks on the sloped side banks (e.g.
side_minx_midz, the water-line ramp) remain an open look problem; a future fix must not shatter
the near-vertical walls the way this projection did.
