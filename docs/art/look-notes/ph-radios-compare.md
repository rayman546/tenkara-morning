# ph_radio_a vs ph_radio_b — side-by-side in-game comparison (what the pixels show)

Captured 2026-12-19 with temporary gshot scenarios (`.crew-scratch/ph-radios/compare.json`,
`town_front.json`, `town_back.json`, not committed) into `.crew-scratch/ph-radios/`. House: `player_house.tscn`,
Clock paused at 09:00, angler at (4.5, 0.36, -2.9), both radios on `ph_fly_tying_desk` at y 1.31 (A left, B
right), fronts to camera. Town: `town.tscn`, 10:00, clear, `Weather.blend` forced to 1.0, both at scale 3.0
flanking the spawn (A at -1.0 X, B at +1.0 X), front shot then both rotated 180° for the back shot.
Frames opened: `01_house_side_by_side` (+ zoom crop), `02_town_closeup_front` (+ crops), `03_town_closeup_back`
(+ crops), plus both `out/draft/*_sheet.png` contact sheets.

## Silhouette (town scale-3 crops)
- **A** is a straight rectangular box: square vertical corners, a stepped rim frame standing proud of the
  front face, flat top with plank seams. The back view shows the same clean rectangle. Feet are NOT
  distinguishable on either radio in the in-game town/house frames (hidden by the ground/desk); they are
  only visible in the draft contact sheets.
- **B** is unmistakably different at a glance: 45° chamfers on all four front corners give an
  octagonal-corner profile — the angled corner facets catch light on the top edge and both side edges in
  the front crop and again in the back crop. Both read as the same size class on screen (no absolute
  dimension is measurable from the frames).
- Antennae: **both** carry long thin rods rising roughly half the cabinet height above the top, visibly
  slanted outward — A's over the right shoulder in the front view (so tall its tip is cropped by the top
  of the crop) and over the left in the back view; B's over the right in the front view and over the left
  in the back view, rooted at the upper back with a visible swivel boss at its base. Neither antenna
  merely peeks above the cabinet; length and angle read similar in both models.

## Dial / grille clarity (town scale-3 front crops)
- **A front:** pale cream basket-weave grille panel left (coarse diagonal weave texture); amber dial
  window right with a fine tick scale and one light needle just right of centre — legible as a dial, but
  the needle is a light slat, low contrast against the amber. Two pale brass knobs lower right, no dark
  rings. Bevelled frame edge reads around the front.
- **B front:** cream grille left with a finer square-grid weave, reading as a largely uniform grid in
  `02_zoomB` (the subtle circular cone shadow is only discernible in the draft contact sheet, not
  clearly in the game frame); amber dial right framed by a distinct cream/brass bezel with a cream face, dark arc scale with
  tick marks and a bold red-orange needle pointing down-right — the strongest dial read of any frame.
  Two brass knobs sit in dark collars, so they pop as rings. Chamfered corner facets frame the face.
- **Indoors (house room scale):** at 1:1 the difference shrinks — A's dial window reads as a plain warm
  rectangle (ticks/needle disappear) and its grille reads as a speckled pale patch; B's dial still shows
  visible dark markings inside an amber window and its grille shows horizontal stripe lines. A's cabinet
  reads darker/lower-saturation than B's in the room light.

## Material tone, indoors vs outdoors
- **Outdoors (town, clear 10:00):** both cabinets read warm mid-brown cedar, neither collapses to
  charcoal. A's top shows broad plank streaks with dark board seams; B's surface shows finer, denser
  grain streaks with no board seams. B's brass bezel/knob collars read slightly richer/contrasty.
- **Indoors (house, 09:00, warm lamp light):** both stay warm brown and readable; A appears a notch
  darker and plainer, B's face detail (dial markings, grille lines) survives the smaller on-screen size
  better. Neither blows out; the desk lamp light tints both amber.

## Orientation / back views (town rot 180 crops)
- **A back:** smooth plank-seamed cedar; a row of ~7 dark vertical vent slots upper right; a thin-outlined
  rectangular battery cover with four corner screws lower left; a dark two-hole socket block lower right
  with a small dark hook-shaped cord loop hanging below it.
- **B back:** fine-grained cedar; two side-by-side columns of horizontal dark vent dashes upper right; a
  dark socket box lower-left with a ribbed dark coiled cord lying along the bottom edge toward the
  centre. Octagonal chamfers visible on the back corners too.
- Both fronts face the camera at rot 0 in house and town (no mirroring needed); rear details of both are
  clearly distinguishable from the back shot without zoom ambiguity — A's vertical slots + hook cord vs
  B's horizontal slot columns + ribbed coil.

## Contact sheets (draft, opened for reference)
- `ph_radio_a_sheet.png`: six views consistent with the frames — rectangular body, rim frame, basket
  grille, amber dial with tick line, two plain knobs, top-mounted angled antenna, back with vertical
  vents / battery outline / socket + cord.
- `ph_radio_b_sheet.png`: chamfered octagonal body in every view, grid grille with centre shadow,
  bezel-framed arch dial with red needle, dark-collared knobs, rear-left swivel antenna, back with two
  horizontal vent columns + dark socket and coil.

Status: **TESTED** (all three in-game frames + zoom crops + both draft sheets opened; every path above
was read). `data/areas/player_house.json` untouched.