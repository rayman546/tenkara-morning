# Look notes: DOF (tilt-shift focus band, two modes)

Job: look-dof fix-up, second pass. Trait 1 of `docs/art/hd2d-look-target.md`: the
diorama is seen through a macro lens; the sharp band follows the fly / aim point
and everything nearer or farther melts. Two switchable focus modes so Topher can
compare them by eye (`Game.set_meta("dof_focus_mode", "split"|"offset")` wins
over `look.json dof_focus_mode`, read every frame):

- **split** — sharp zone from just in front of the nearer of angler/fly to
  just behind the fly: `far = df + dof_band_far_m`,
  `near = max(0.5, min(ds, df) - dof_band_near_m)`.
- **offset** — one even zone whose centre is slid `dof_focus_offset_m` from
  the fly toward the camera: `c = max(0.5, df - dof_focus_offset_m)`,
  `far = c + dof_focus_band_m`, `near = max(0.5, c - dof_focus_band_m)`.

Shipping entry point `AreaBase.update_dof_focus(focus_pos, near_subject_pos)`
is called every `_process`; ~0.25 s smoothing (`dof_focus_smooth_s`). This pass
also fixed the smoothing lifecycle: `AreaBase._enter_tree()` resets both
smoothed distances (`_dof_dist_smooth` / `_dof_subject_smooth` back to -1), so
the first update after (re-)entering the tree applies exactly — no glide from a
stale value. Numbers in `data/look.json`; edges clamped by `dof_near_distance`
/ `dof_far_distance`.

**How these frames were judged (read this first):** I am a crew agent and cannot
view images, so no frame below was *seen*. Every number in the tables is
measured directly on the four delivered 1600x900 frames in
`shots/m5/look-dof/` (reproduction steps at the end of this file), plus the
band edges read live from the camera attributes at shot time via the eval line
given there. The frames were captured sequentially, so the numbers include the
scene's own animation between captures (water glints, the angler's idle sway,
fly-line sway); where that matters it is called out. The visual comparison
against the Octopath references and the final "does it look tilt-shifted" call
are Topher's; anything eye-based is marked UNVERIFIED.

## Frames (`tests/scenarios/look_dof_compare.json` → `shots/m5/look-dof/`, 1600x900)

Stream, natural bites off. Camera settles at `(-0.3, 6.4, 10.6)`, vertical FOV
32° (basis Y `(0, 0.856, -0.517)`, forward Z `(0, -0.517, -0.856)`). Row map
(1600x900): far-bank top face occupies rows 0–135, the waterline (z = −6.5) is
row ≈159, the near water edge (z = −0.5) is row ≈422; everything below row 422
is the flat near bank; tree crowns are off the top of the frame (only trunk
tips touch row 0).

- **Short cast** `(-4.8, -0.04, -2.0)` (riffle_west): fly lands at
  ≈`(-4.55, -0.04, -1.96)`, 14.74 m from the camera; orange fly marker centroid
  measured `(326, 337)` in both modes.
- **Long cast** `(-0.3, -0.04, -5.5)` — straight up the stream, ~6.9 m past the
  angler, **behind** him and away from the camera (this pass replaced the old
  sideways 3.6 m cast that landed nearer the camera than the short one): fly at
  `(-0.23, -0.04, -5.5)`, 17.34 m; marker centroid `(806, 192)` in both modes.
  The `get_reach`/`clamp_aim_point` eval steps were removed — `cast_to` does
  not clamp.
- Angler origin `(-0.3, 0, 1.4)`: 11.21 m from the camera, feet projected at
  ≈`(800, 551)`.

Band edges read live at shot time (eval line in the reproduction section), i.e.
what DOF actually did in each delivered frame:

| frame | near edge | far edge | fly margin | angler margin past near edge |
|---|---|---|---|---|
| dof_split_short | 10.21 m | 16.68 m | 1.94 m | 1.00 m |
| dof_split_long | 10.21 m | 19.21 m | 1.87 m | 1.00 m |
| dof_offset_short | 7.68 m | 17.68 m | 2.94 m | 3.53 m |
| dof_offset_long | 10.19 m | 20.19 m | 2.85 m | 1.02 m |

| frame (1600x900) | angler sharp? | fly sharp? | far bank | near bank |
|---|---|---|---|---|
| dof_split_short | yes — masked-box Laplacian 101.9 (all four frames 101.9–102.2, identical subject/camera) | yes — marker 288 warm px at (326,337), boundary-ring Laplacian 223.6 (comparable in all four frames); at the focus point by construction | DOF edge at 16.68 m: the short cast's visible mode-difference strip is rows ~120–210 (far-bank face + far water, z ≈ −6.5…−4.5): mean \|split−offset\| 8.5–16.8/255, peaks 77–116 | rows 422–900 identical between modes (mean \|split−offset\| ≤ 0.12/255): both modes share the same near edge (~10.2 m) by design; absolute near-side blur is not isolable without a DOF-off capture at this size (see Still differs) |
| dof_split_long | yes — 102.1 | yes — marker 199 warm px at (806,192), ring Laplacian 217.3 | far edge 19.21 m sits ~0.6–1.5 m past the visible far-bank top: mode-difference strip rows 60–89, mean 2.7, peaks 21/255 — small because that face is flat low-contrast green | none between modes (≤ 0.06/255, rows 420–900) |
| dof_offset_short | yes — 101.9 | yes — marker 281 warm px at (326,337), ring Laplacian 220.7 | far edge 17.68 m (1 m beyond split's): the far-water strip rows ~150–210 is where the modes disagree (mean up to 16.8, peaks 116) — offset's edge puts the melt mostly past the waterline | none between modes (≤ 0.12/255) |
| dof_offset_long | yes — **102.2, identical to the split frames on the delivered frames** (the pre-tuning failure measured 0.115 = soft; see tuning) | yes — marker 199 warm px at (806,192), ring Laplacian 217.3 — the fly-ring pixels are the same in split_long and offset_long, i.e. the fly is equally sharp in both | far edge 20.19 m: same rows 60–89 strip, mean 2.7, peaks 21/255 | none between modes (≤ 0.06/255) |

The **line ribbon is inferred, not measured** (a 1–2 px warm line cannot be
isolated from the angler sprite and foliage by colour): it runs rod-tip → fly,
both ends inside the band, so it is sharp by construction. The rise ring is not
in these frames (bites off) but sits at the fly, i.e. on the focus point.

What differs between the modes, measured: on the **short** cast split runs a
hard melt across the far-bank face and far water (rows ~120–210, mean up to
16.8, peaks ~116) while offset's farther far-edge (17.68 vs 16.68 m) leaves
that band nearly alone — that is the visible A/B. On the **long** cast both
modes keep every subject sharp there, and the only region past either far edge
is the flat far-bank top, so the two long frames differ only in rows 60–89
(mean 2.7, peaks 21) — see "Still differs". Rows 270–389 differ by 6–8 mean in
both casts too: that is the angler's idle animation between the two sequential
captures, not DOF.

## Reproducing every number in this file

All steps below run from the project root against the delivered scenario; they
produce and measure the delivered frames themselves (no scratch rig involved).
Pixel boxes are in 1600x900. If your gshot window comes out a different size
(this crew environment's gshot returned 936x501 despite the window rule, while
the delivered capture is 1600x900), recompute the boxes from the camera pose
and formula above the tables — everything else (world coordinates, band edges,
formulas) is size-independent.

1. **Delivered frames:** `tools/gshot tests/scenarios/look_dof_compare.json
   shots/m5/look-dof` → the four `dof_<mode>_<cast>.png` frames.
2. **Band edges at shot time:** insert before each `{"shot": ...}` step the
   eval (prints, among other things, the two smoothed edge distances):

   ```json
   {"eval": "str({'near': get_tree().current_scene.get_node('Camera3D').attributes.dof_blur_near_distance, 'far': get_tree().current_scene.get_node('Camera3D').attributes.dof_blur_far_distance, 'fly': Fishing.drift.fly_pos})"}
   ```

   The values in the band-edge table above are what this line printed for the
   delivered capture.
3. **Fly marker (any Python with PIL+numpy):** warm mask `R>140 & R−G>40 &
   G−B>10 & B<150` inside a 50x50 box centred on the marker (short cast box
   centred (328,337), long cast (806,192)); "ring" = 3x3 erosion of the mask
   (boundary pixels); Laplacian = `|4g − g(up) − g(down) − g(left) − g(right)|`
   on the grey. Reported: centroid, warm-px count, ring-px count, ring-Laplacian
   mean.
4. **Angler sharpness:** box x 740–860, y 330–565 (feet (800,551), sprite is
   2 m tall @ 32 px/m ≈ 140 px/m at the angler's depth). Stack the four
   frames, take the per-pixel median and std; mask = pixels with std < 8
   (static across frames — drops the idle-animated parts and water glints);
   "masked Laplacian" = mean Laplacian over the mask, per frame. Equal values
   across frames ⇒ no frame is softer than the others.
5. **Mode A/B melt strips:** per-row-strip mean `|dof_split_<cast> −
   dof_offset_<cast>|` over 30-row bands of the two delivered frames of the
   same cast (the two modes ARE the A/B pair — no DOF-off capture needed).
   Caveat to keep in mind when reading them: the frames are sequential, so
   water/line/idle animation contributes (the angler strip rows 270–389 is
   exactly that).

## Sharp band vs the Octopath references

- **split — UNVERIFIED by eye.** I cannot view
  `/home/tomato/Games/vibes/tenkara-reference/octopath/ot2_102.jpg` or
  `zoom_106.png`, so I make no claim about how split compares to them. (Band
  geometry, for when you look: sharp ≈ angler−1 m → fly+2 m; short cast
  9.2–16.7 m of a 14.7 m-deep scene, long cast 10.2–19.2 m of 17.3 m; one hard
  melt strip behind the fly in the short cast.)
- **offset — UNVERIFIED by eye.** Same references, same limitation; no claim.
  (Band geometry: one even band ≈ fly−7 m → fly+3 m — short 7.7–17.7 m, long
  10.2–20.2 m — wider than split and centred nearer the camera, so the fly
  sits well inside the far edge and the foreground stays sharp.)

## Tuning rounds (offset mode only; max 2 allowed, 2 used)

- **Round 1 (start values).** split 1.0/2.0, offset `dof_focus_offset_m` 2.0 /
  `dof_focus_band_m` 3.0. The old sideways long cast measured fine, but with
  this pass's real long cast (`(-0.3, -0.04, -5.5)`, fly 17.3 m) offset left
  **both subjects soft**: the angler (11.2 m) fell *inside* the near edge
  (12.19 m) — box Laplacian ratio 0.115 vs DOF-off — and the fly kept only
  ~1.07 m of margin to the far edge (18.19 m), inside the 1.2 m far ramp —
  boundary-ring ratio 0.716. (Those two failure figures were measured on the
  previous pass's 936x501 capture; the delivered frames post-date the fix.)
- **Round 2 (kept).** `dof_focus_band_m` **3.0 → 5.0** (`dof_focus_offset_m`
  stays 2.0; split keys untouched). Long cast: near edge 10.19 m puts the
  angler ~1.0 m past it (split is measured sharp at the same 1.0 m margin) and
  the fly gains 2.85 m of far margin. **Re-measured on the delivered 1600x900
  frames:** angler masked-Laplacian 102.2 for `dof_offset_long` vs 101.9–102.1
  for the other three (identical subject, identical camera ⇒ no frame is
  softer), and the fly-ring Laplacian of `dof_offset_long` (217.3) is the same
  measurement as `dof_split_long`'s — both subjects sharp, so
  `dof_focus_band_m: 5.0` stands.

Shipped: `dof_focus_mode "split"`, `dof_band_near_m 1.0`, `dof_band_far_m 2.0`,
`dof_focus_band_m 5.0`, `dof_focus_offset_m 2.0`, `dof_amount 0.7`. **No winner
picked** — Topher compares the four frames.

## Still differs

- **Nothing here was seen.** Every number is a pixel measurement on the
  delivered frames; the Octopath-reference comparison and the final "does it
  look tilt-shifted" call need Topher's eyes. UNVERIFIED by eye.
- **No absolute DOF-on/off ratios at 1600x900.** The crew environment's gshot
  only produces 936x501 frames, so the melt strengths above are expressed as
  mode-vs-mode differences on the delivered frames plus live band edges; a
  true on/off capture would need a DOF-off run at 1600x900 (one gshot run with
  the eval line in the reproduction section inserted between shots).
- **The long cast barely shows the mode difference.** With both modes keeping
  every subject sharp there, the only region past either far edge is the flat,
  low-contrast far-bank top — the two long frames differ only in rows 60–89
  (mean 2.7, peaks 21/255) while the short cast's water strip peaks at 116. A
  stronger long-cast difference would need textured scenery between the two
  far edges (scene job).
- **Near-side blur is not isolable between the modes** (rows 422–900 agree to
  ≤0.12/255) because both modes share the same near edge by design; whether
  the near bank melts at all needs the DOF-off capture above. The near bank is
  also flat, textureless pixel-art grass, so there may be little for it to act
  on regardless (scene job: foreground props nearer the lens).
- **Frame-to-frame animation contaminates the mode A/B**: sequential captures
  differ in water glints, fly-line sway and the angler's idle animation; the
  angler strip rows 270–389 (mean 6–8) is animation, not DOF, and the small
  long-cast diffs (rows 30–59, 90–119) should be read with that in mind.
- **Tree crowns are off-frame** on these casts (only trunk tips touch row 0),
  so the melt of distant foliage is not demonstrated here at all.
- **The line ribbon was never isolated in a frame**: inferred from
  construction (both ends inside the band), not measured.
- **Rise ring unmeasured** (natural bites off in the compare scenario); it sits
  on the focus point by construction but no frame proves it.
- Whether offset's wider, camera-centred band reads as "better tilt-shift" or
  "too weak" next to split is exactly the call the four frames are for.