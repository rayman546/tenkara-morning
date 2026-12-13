# Town T2: building front-door orientations (installed GLBs, measured 2026-12-12)

## Evidence and method

The first submission's `tools/model-shot --area hub` frames were UNUSABLE: the hub's own
placeholder shop boxes occluded the model copies, so no door, awning, porch or texture was
visible in any of them. They have been replaced. The evidence frames now in
`shots/t2_orient/` are gshot runs with a `hide_area` step (hub world geometry hidden, angler
and camera kept), two copies of each building side by side, plus one dimmed close-up for
house_c. Each frame was opened with the image-read tool; what is literally visible in each
frame is described per building below.

Rotation mapping (verified empirically, and by Godot's right-handed +Y convention where
positive `rotation_degrees.y` maps +Z toward +X): a copy placed near the frame centre at
rotation r shows its original **-X** face head-on at r=90, **-Z** at r=180, **+X** at r=270
(+Z at r=0). Copies off-centre also show a sliver of their +X side. Face-on renders at all
four rotations were compared against the SDXL source images
(`~/Games/vibes/tenkara-reference/trellis-test/out/<name>_input_preprocessed.png`), and the
roof-ridge direction was cross-checked from the mesh (ridge along X = long/open sides face
±Z; ridge along Z = long sides face ±X).

The hub sun (sun_energy 9.5) + bloom blows white albedo out badly; identifications use
awnings, porches, dormers, barrels and the source images, not fine door hardware.

Convention: S=+Z, N=-Z, E=+X, W=-X (game axes). θ = bearing(target) − bearing(front).

## Per building

### b_fish_market — front (open crate-counter storefront, dormer above) = local +Z. HIGH confidence.
- `b_fish_market_hub.png` (rot0 left, rot90 right): at rot0 the wide open storefront faces
  the camera — crate counters with goods, potted plant at the far left, small gable dormer on
  the roof above; matches the source image front. At rot90 a gable/tent roof end with an open
  porch corner — not the front. rot180 (scratch face-on runs) shows the plain back gable.
- Ridge along X (gables ±X) — consistent with the open long sides facing ±Z.
- Door/front vector at rot0: **(0, 0, +1)**.
- rotation_degrees.y: S 0, SE 45, E 90, NE 135, N 180, NW 225, W 270, SW 315.

### b_rod_shop — front (red-awning storefront, 2-storey, sign) = local +X. HIGH confidence.
- `b_rod_shop_hub.png` (rot270 left, rot0 right): at rot270 the RED awning spans the ground
  floor with the storefront, barrels and pots below and the sign above the awning — exactly
  the source image front. At rot0 the white pagoda-style gable end, the awning glowing at its
  +X edge. Face-on scratch runs: rot90 is a balcony face with a big pot (not the front),
  rot270 is the red-awning storefront.
- Ridge along Z (long sides ±X) — consistent.
- Door/front vector at rot0: **(+1, 0, 0)**.
- rotation_degrees.y: S 270, SE 315, E 0, NE 45, N 90, NW 135, W 180, SW 225.
- MANIFEST note stands: hide the black floor plane under this model.

### b_line_shop — front (paneled door with rope coil, coil shelves, barrels) = local +X. HIGH confidence.
- `b_line_shop_hub.png` (rot270 left, rot90 right): at rot270 the front facade faces the
  camera — central paneled door region, shelving both sides, barrels; the face-on scratch run
  at rot270 shows the rope coil on the door and the coil shelves clearly (source image:
  "The Traveler"). At rot90 a plank-stack lean-to wall with no central door.
- Ridge along Z (long sides ±X) — consistent.
- Door/front vector at rot0: **(+1, 0, 0)**.
- rotation_degrees.y: S 270, SE 315, E 0, NE 45, N 90, NW 135, W 180, SW 225.

### b_fly_shop — front (porch with posts, door, counter/shelf, bench, plant) = local +Z. HIGH confidence.
- `b_fly_shop_hub.png` (rot0 left, rot90 right): at rot0 the porch eave, posts, door panel,
  shelf with goods, bench and potted plant face the camera — matches the source image front.
  At rot90 the dark gable end with a bright triangular gable window and buckets below.
  rot180 (scratch) is a plain tiled back wall; rot270 a gable end with a slatted side rack.
- Ridge along X (gables ±X) — consistent.
- Door/front vector at rot0: **(0, 0, +1)**.
- rotation_degrees.y: S 0, SE 45, E 90, NE 135, N 180, NW 225, W 270, SW 315.

### b_house_a — front (porch eave over door, dormer, stone steps/yard) = local +Z. HIGH confidence.
- `b_house_a_hub.png` (rot0 left, rot90 right): at rot0 the porch eave over the entrance,
  stone steps and the roof dormer face the camera — matches the source image front. At rot90
  an arched covered porch on the -X gable end (TRELLIS invention; no arch in the source
  image — do not treat it as the door). rot180 (scratch): ornate plaster/timber gable wall,
  no door; rot270 (face-on): dark gable, small windows, no porch eave.
- Ridge along X — consistent.
- Door/front vector at rot0: **(0, 0, +1)**.
- rotation_degrees.y: S 0, SE 45, E 90, NE 135, N 180, NW 225, W 270, SW 315.

### b_house_b — front (red-tiled porch awning, door, barrels, ornate gable above) = local +Z. HIGH confidence.
- `b_house_b_hub.png` (rot0 left, rot90 right): at rot0 the ornate half-timbered gable, the
  red/orange TILED awning across the ground floor, the dark door under it and a barrel at the
  left face the camera — matches the source image front. At rot90 a gable end. Face-on
  scratch runs: rot180 has the ornate gable and balcony band but no tiled awning and no
  door/barrel grouping — the back.
- Ridge probe ambiguous (complex roof); the face-on comparison is decisive.
- Door/front vector at rot0: **(0, 0, +1)**.
- rotation_degrees.y: S 0, SE 45, E 90, NE 135, N 180, NW 225, W 270, SW 315.

### b_house_c — front (central door under penthouse eave, barrels, stone ring) = local +X. HIGH confidence (was medium).
- `b_house_c_hub.png` (rot270 left, rot90 right): at rot270 the front facade faces the camera
  but the hub sun blows the lower half out; at rot90 the long side with a wide ground-floor
  window band, no central eave.
- `b_house_c_close.png` (rot90 left, rot270 right; sun energy 0.8, tonemap exposure 0.30,
  bloom off, scale 4.4, closer): the rot270 copy clearly shows the CENTRAL penthouse porch
  eave (triangular porch roof) over the recessed doorway, the second-storey window above,
  a barrel to the right of the porch and the stone ring in front — the source image front.
  The rot90 copy has no central eave. This resolves the earlier blown-out ambiguity:
  **front = +X, high confidence.**
- Ridge along Z (long sides ±X) — consistent.
- Door/front vector at rot0: **(+1, 0, 0)**.
- rotation_degrees.y: S 270, SE 315, E 0, NE 45, N 90, NW 135, W 180, SW 225.

## Summary table (rotation_degrees.y to face each direction)

| building      | front at rot0 | S | SE | E | NE | N | NW | W | SW |
|---------------|---------------|---|----|---|----|---|----|---|----|
| b_fish_market | (0,0,+1)      | 0 | 45 | 90|135 |180|225 |270|315 |
| b_rod_shop    | (+1,0,0)      |270|315 | 0 | 45 | 90|135 |180|225 |
| b_line_shop   | (+1,0,0)      |270|315 | 0 | 45 | 90|135 |180|225 |
| b_fly_shop    | (0,0,+1)      | 0 | 45 | 90|135 |180|225 |270|315 |
| b_house_a     | (0,0,+1)      | 0 | 45 | 90|135 |180|225 |270|315 |
| b_house_b     | (0,0,+1)      | 0 | 45 | 90|135 |180|225 |270|315 |
| b_house_c     | (+1,0,0)      |270|315 | 0 | 45 | 90|135 |180|225 |

All identification frames are hide-area gshot renders committed under `shots/t2_orient/`
(`b_*_hub.png` plus `b_house_c_close.png`); every one of them was opened and read.
