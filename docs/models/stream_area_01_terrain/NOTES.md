# stream_area_01_terrain — build notes (job 1/3: blockout, reviews 1-2)

## Job 3 (finalise, install, in-game frame)

No script changes: `bk-status` already said READY (5 reviews) and nothing needed fixing.

- `bk-final`: `FINAL assets-src/models/stream_area_01_terrain/out/final/stream_area_01_terrain.glb 366 KB  tris 2492  reviews 5 (vision)`. Final json: not overridden.
- `tools/terrain-check` on the final glb: **54/54 PASS, 0 FAIL** (heights, slope lines, all 7 sockets).
- `tools/model-install`: `MODEL-INSTALL {"ok": true, "name": "stream_area_01_terrain", "glb": "game/assets/models/stream_area_01_terrain.glb", "reviews": 5, "review_mode": "vision", "tris": 2492}` — glb + kit.json copied to `game/assets/models/`, bytes identical to out/final.

### In-game frame vs OT2 (ot2_102.jpg), read honestly

`shots/models/stream_area_01_terrain_stream_terrain.png` (vs `shots/models/terrain_cmp.png`, --stats: terrain std 60.5, bright 0.1%):
- **Colour.** Mine is a warm monochrome of tan/sand/amber under the 06:30 sun: bare gravel ground, brown-tan rock faces, a near-black pool. OT2 is built on colour contrast: saturated green grass caps and moss against deep blue-teal water and near-black rock strata, with a bright silvery-white water band. Nothing in my frame is green, and no water reads teal or bright — every surface sits in the same warm hue family.
- **Texture.** My gravel reads as a fine, uniform pebble grain spread evenly over the whole spit (procedural noise, no patchiness); my rock faces are smooth mottled slabs with a soft stone pattern. OT2's ground is patchy: grass tufts, bare dirt, dark rock, small stones breaking the surface up at 2-3 scales; its cliff is chunky broken strata with strong per-facet shading. My facets shade softly; OT2's facets read as hard flat planes with crisp light/shadow breaks.
- **Shape/composition.** Mine is a wide, shallow, near-continuous diorama: the ground fills the frame horizontally, the cliff sits low and distant at the top edge, the water is a dark slit at the bottom right. OT2 is a compact island diorama: a raised land mass with a steep, clearly silhouetted cliff edge dropping into water on three sides, framed by water. My silhouette against the background is almost flat; OT2's is a distinct landform outline.
- Also: my far half is dark under the area light + tilt-shift vignette, and the pool water has sparkle specks where OT2's water has a broad bright reflection band.

This is a look pass, not a geometry pass: the palette/shader/water work belongs to m8 (it was already listed in the job-2 notes as the m8 scope: textures vs the game's shaders). Described here, not fixed.

## Job 2 (reviews 3-4): faceted cliff, stepped tiers, broken edges

The job-1 blockout was shaped into an Octopath-style diorama per the ot2_102.jpg reference
(chunky rock faces, grass lips on top, nothing ruler-straight). Every step kept the slab() helper
and the rock-plus-cap rule, and `tools/terrain-check` was re-run after every single change: all
54 checks PASS on every run below. Budget ended at 2492 tris (job said 1800-3500; the blockout's
344 was "too blocky", so the facet pass added outline points on the cliff/tier fronts and worn
bevels on the cliff parts — the same treatment the ramp already had, varied 0.020-0.050 m per part).
A reviewer pass after review 4 re-landed three items in run 9 (see below).

### Runs (continued)

| Run | tris | terrain-check FAIL | what changed |
|---|---|---|---|
| 3 | 444 | 0 (54/54 PASS) | Step A: the single cliff slab replaced by 7 overlapping back-leaning rock prisms across x (5.4 m wide, 0.3 m overlap, tops 1.90-2.40 with neighbours >= 0.15 apart, y0 4.4-5.0 so the front jogs). |
| 4 | 692 | 0 (54/54 PASS) | Step B: tier 2 split into 5 slabs along x (rock + grass cap each, 0.2 m overlap, tops 4.30-4.70, front edges y 10.90-11.10); tier 1 front edge gets inward-only jogs at y 8.40-8.50 (outward jogs past the cliff's 8.6 back edge would open see-through slots). |
| 5 | 788 | 0 (54/54 PASS) | Step C: 6 outline points on the trail's water-side edges and 6 on the spit's water edge, each moved at most 0.45 m TOWARD the water; the y -8.5 trail edge and the ramp untouched; caps share the rocks' outlines. |
| 6 | 788 | 0 (54/54 PASS) | Review 3 fix: the beds' back edges extended y 4.7 -> 5.1 (upper run, all riffle shelves, lower pool) so every bed runs under its cliff part — closes the open slots review 3 found; no measured bed point moves. Tier 1 jogs capped at 8.50 for a 0.1 m overlap with the cliff back. |
| 7 | 920 | 0 (54/54 PASS) | Step D: each riffle shelf broken into 3 overlapping slabs (tops within 0.04 of 0.35/0.10/-0.15, split edges share their jitter so the 0.3 m overlap survives, corners jittered up to 0.22 m). |
| 8 | 2460 | 0 (54/54 PASS) | Step E + facet pass: 5 toe ledges; cliff tops get 3 zig points (+-0.04 m) and one bulge on the leaning face each, plus 0.03 m bevels; tier 1 front to 15 shallow points; tier 2 to 6 slabs with 8-point fronts (tops 4.25-4.70). |
| 9 | 2492 | 0 (54/54 PASS) | Reviewer pass on run 8: tier 1 front reduced to 5 REAL jogs between y 8.40 and 8.90 (0.5 m deep) with every cliff part's back edge extended 8.6 -> 9.0 to cover the outward jogs (nothing measured up there); the spit bevel rebuilt as 7 rotated wedges that follow the jagged water edge instead of one straight prism buried under the cap jogs; cliff bevel wear varied per part (0.020-0.050 m); toe ledges tied to the cliff foot (each back edge runs under the cliff part in front of it). plan.json parts table rewritten to match the model (7 cliff parts, 6 tier-2 slabs, 5 toe ledges; the standalone "skirt" entry dropped - it was never a part, every block just runs to z -1.5). |

### Reviews 3-4

- **Review 3** (after step C) flagged, confirmed by zooming the top view: open background slots
  between the cliff feet and the channel beds wherever a cliff part's front (y0 4.8-5.0) stood
  behind the beds' back edge (4.7) — see-through gaps in the diorama — and the tier 1 jog peak at
  8.55 left only 0.05 m overlap with the cliff back. Fixed in run 6 (beds extended to 5.1,
  jogs capped at 8.50); the re-run top view shows the cliff feet meeting the beds in a jagged
  shadow line with no gaps.
- **Review 4** (after step E) flagged: the spit's east/west side edges still ruler-straight; the
  toe ledges reading as separate rectangles on the bed; the upper-run bed one flat plane; the
  uniform 0.03 m cliff bevel. Its `--fixes` at the time declined everything, claiming the spit
  sides and bed were frozen by checks.json — that reason was WRONG (checks.json only holds
  interior spit points plus the y -3 / y -4 slope lines, and the bevel width was this job's own
  choice). Corrected by run 9 + review 5.
- **Review 5** (after run 9) confirmed the three review-4 items landed: tier 1's jogs are now
  0.5 m deep with the cliff backs covering them, the spit bevel follows the jagged water edge
  (no buried bevel, no raw 0.13 m lip), the ledges are tied to the cliff foot and the bevel wear
  varies. Remaining flaws recorded in the review: 0.08 m gravel tabs at the 7 spit-edge wedge
  corners, square (unjogged-mid) tier-1 notch transitions, the x 8.5 ledge protruding only
  ~0.15 m from its y0 4.4 cliff foot, and the flat measured upper-run bed. All sub-10 cm reads
  or measured; no further change. `bk-status`: READY (5 reviews).

### In-game frame (`model-shot --terrain`, job 2)

`shots/models/stream_area_01_terrain_stream_terrain.png`: the angler stands ON the gravel spit at
the spawn socket, not sunk, with the trail riser edge shading the strip behind him; to his right
the spit's now-irregular water edge drops into the dark pool; upper-left the cliff reads as
chunky beveled rock blocks with jagged tops under the morning light, tier grass lips above them.
Reads much more like the reference than the job-1 box. The 06:30 light and the tilt-shift vignette
make the far half of the blockout dark — that is the area light, not the geometry.

### Still looks wrong (for m8 / a later look pass)
- The spit's side edges are still straight (not frozen by checks.json — they were simply left
  straight in run 9; rocks at the corners in m8 will hide them).
- 0.08 m gravel tabs poke past the spit cap corners where the edge wedges overlap.
- Tier 1's outward jog transitions are single straight slopes with no mid facet.
- The x 8.5 toe ledge protrudes only ~0.15 m from its cliff foot; water at 0.0/0.28/0.55 will
  merge the ledges into the shoreline anyway.
- Upper-run bed is flat between riffle and trail (this one IS measured, by checks.json).

## Job 1 (blockout, reviews 1-2)

## Runs

| Run | tris | terrain-check FAIL | what changed |
|---|---|---|---|
| 1 | 248 | 0 (54/54 PASS) | Initial blockout exactly per the recipe: trail rock+cap, lip prism, spit rock+cap, spit edge bevel, ramp, upper run / 3 riffle shelves / lower pool beds, cliff, tier 1 + tier 2 rock+cap slabs, 7 sockets, `collider(False)`. VERIFY PASS first try: 36.000 x 28.000 x 6.000 m, 4 mats, 17 parts, 0 detached. |
| 2 | 344 | 0 (54/54 PASS) | After review 1: `bevel=0.03` on the ramp prism only. VERIFY PASS, all heights and sockets unchanged. |

`tools/terrain-check` measured every point/slope/socket in `checks.json` PASS on both runs (trail shelf 1.100,
spit 0.250, ramp middle 0.675 and 15.8 deg <= 20, thalweg -0.950, cliff 2.100, tier 1 2.400, tier 2 4.500,
ramp slope starts exactly at the trail edge y -8.5 so there is no lip step).

## Reviews

- **Review 1** flagged: fully rectilinear blockout — the trail step at x 11 / y -5.6, channel banks, tier fronts
  and the cliff face are ruler-straight right angles; the ramp read as a plain wedge box pressed into the spit
  with flat vertical side walls at x 4 and x 7 dropping to z 0 (half-buried look); tier 2 is one flat 4.5 slab
  instead of stepping along X. No gaps, floating or detached parts; caps sit flush on the rock risers.
  Fix applied: 0.03 m bevel on the ramp prism so its edges read worn instead of a buried box.
- **Review 2** flagged: same rectilinearity remains as expected (the spit step, banks, tier fronts are still
  straight; tier 2 still flat), which is correct for a blockout — job 2 owns the irregular/faceted look and the
  tier-2 stepping, and job 1 must not move any measured area. No further change made; bk-status: `have 2`.

## In-game frame (`model-shot --terrain`)

`shots/models/stream_area_01_terrain_stream_terrain.png`: the `spawn_angler_spit` socket placed the angler on the
gravel spit; he stands ON the surface with whole legs visible, not sunk into a box, with the trail riser edge
shading the strip behind him and the dark pool bed below the spit's water edge. Reads as a flat gravel bar
under the game light — as a blockout should.

## Left for job 2/3

Faceted/irregular risers and banks, tier-2 stepping along X, rock exposure tuning, any of the 4 remaining
reviews (needs 4 total; 2 done), then `bk-final`.