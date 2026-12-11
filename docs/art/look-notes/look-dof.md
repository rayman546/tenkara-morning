# Look notes: DOF (tilt-shift focus band, two modes)

Job: look-dof fix-up. Trait 1 of `docs/art/hd2d-look-target.md`: the diorama is
seen through a macro lens; the sharp band follows the fly / aim point and
everything nearer or farther melts. Two switchable focus modes so Topher can
compare them by eye (`Game.set_meta("dof_focus_mode", "split"|"offset")` wins
over `look.json dof_focus_mode`, read every frame):

- **split** — sharp zone from just in front of the nearer of angler/fly to
  just behind the fly: `far = df + dof_band_far_m`,
  `near = max(0.5, min(ds, df) - dof_band_near_m)`.
- **offset** — one even zone whose centre is slid `dof_focus_offset_m` from
  the fly toward the camera: `c = max(0.5, df - dof_focus_offset_m)`,
  `far = c + dof_focus_band_m`, `near = max(0.5, c - dof_focus_band_m)`.

Shipping entry point `AreaBase.update_dof_focus(focus_pos, near_subject_pos)`
is called every `_process` with the fly (DRIFTING/RISING/FIGHTING), the aim
point (AIMING) or the angler's origin, and the angler as near subject. ~0.25 s
smoothing (`dof_focus_smooth_s`), the first call after the area enters the
tree applies exactly. Numbers in `data/look.json`; edges clamped by
`dof_near_distance` / `dof_far_distance`.

**How these frames were judged (read this first):** I am a crew agent and
cannot view images, so no frame below was *seen*. Every claim is a
measurement: a same-run A/B pair (`dof_blur_amount` 0.7 vs 0, 0.05 s apart,
`.crew-scratch/dof_ab_compare.json`) plus Laplacian edge-energy ratios in
projected object boxes (world→screen via the evaluated live camera pose:
`(-0.3, 6.4, 10.6)`, basis Y `(0, 0.856, -0.517)`, Z `(0, 0.517, 0.856)`,
FOV 32° vertical). The A/B rig ran at **936x501, the same size as the
delivered frames** (the gshot window is not pinned in this environment; it
came out 1890x1020, 1600x900 and 936x501/516 across runs — see "Still
differs"). Visual confirmation and the reference comparison (`ot2_102.jpg`,
`zoom_106.png`) are Topher's; anything eye-based is UNVERIFIED.

## Frames (`tests/scenarios/look_dof_compare.json` → `shots/m5/look-dof/`)

Stream, natural bites off. Short cast `(-4.8, -0.04, -2.0)` (riffle_west;
clamped to the reach limit, fly lands at ≈`(-4.56, -0.04, -1.96)`, camera
depth **14.08 m**). Long cast: the angler's maximum reach **sideways** at
`(2.7, -0.04, -0.65)` — 3.635 m horizontal vs `Fishing.get_reach()` =
3.668 m, and a `clamp_aim_point` eval before each long cast (split and
offset) returns it unshortened: `(2.7, -0.04, -0.65)`. Fly lands at
≈`(2.77, -0.04, -0.65)`, camera depth **12.96 m**. Angler depth 10.72 m.
Sideways was chosen so the two casts sample different focus distances: the
old straight-ahead long cast landed at 14.30 m, only 0.2 m from the short
one. 12.96 m is the *closest* fly the scene allows (water edge z = −0.65
with the 0.15 m clamp margin, inside the 3.67 m reach), so the four frames
still only span ≈1.1 m of focus distance — see "Still differs".

All four delivered frames are **936x501**. Projected positions in them:
fly `(204, 190)` short / `(675, 230)` long; angler `(468, 247)`.

| frame (936x501) | angler sharp? | fly | far bank (18.0 m) | near bank |
|---|---|---|---|---|
| dof_split_short | yes — edge energy 1.00x of DOF-off | marker measured: 87 warm px in a 24 px box at (204,190), brightest (213,135,91); on the focus point by construction | softened — face box 0.86x DOF-off; strongest A/B change in rows 75–150 (mean 10.2, max 121/255) | no measurable change (flat, textureless; rows 225+ A/B mean ≤ 0.2) |
| dof_split_long | yes — 1.00x | marker measured: 107 px at (675,230), brightest (214,137,90); box ratio 1.02x = sharp | softened — 0.84x; rows 75–150 mean 17.3, max 107 | no measurable change |
| dof_offset_short | yes — 1.00x | marker measured: 83 px at (204,190); box ratio 1.18x = sharp | softened harder — 0.82x; rows 75–150 mean 15.4, max 116 | no measurable change |
| dof_offset_long | yes — 1.00x | marker measured: 104 px at (675,230); box ratio 1.04x = sharp | softened harder — 0.84x; rows 75–150 mean 18.4, max 106 | no measurable change |

Ratios are ON/OFF Laplacian edge energy in a 50 px box (A/B rig, same
936x501 framing); <1 = DOF softened the region. The fly *marker* is
measured (warm-orange pixel count on open water, where nothing else is
warm); the fly is the focus point in every frame by construction, and its
box ratio confirms no softening. The **line ribbon is inferred, not
measured**: at 936x501 a 1–2 px line cannot be isolated by colour (the
warm-hue mask also catches the angler sprite and autumn foliage — 2099
warm px in the angler box alone), so "the line is visible" is UNVERIFIED
by eye; it runs rod-tip → fly, both ends inside the band, so it is sharp
by construction. The rise ring is not in these frames (bites off) but sits
at the fly, i.e. on the focus point, so it is sharp by construction.

What differs between the modes, measured with the 16.2 m mid-stream
boulder as the discriminator (it sits between offset's far edge and
split's): split keeps it nearly sharp on the short cast (0.83x, only
0.12 m past the far edge) but melts it on the long cast (0.18x); offset
melts it in both (0.26x short / 0.14x long, far edge `fly + 1.0` vs
split's `fly + 2.0`). Everything at the angler (0.996–1.003x), the
signpost and the fly stays sharp in both modes. Offset's tighter far edge
is the visible mode difference: the 15–18 m zone (far bank face, far
water) melts more in offset.

## Tuning rounds (each mode; max 2 allowed, 1 used)

- **Round 1 (start values).** split 1.0/1.5, offset 2.0/3.0, amount 0.7,
  far transition 1.2, near transition 2.0. Measured: the design works —
  angler sharp with 1.0 m (split) / 1.9 m (offset) margin, far bank melted.
- **Round 2.** split `dof_band_far_m` 1.5 → **2.0, kept**: the fly gets
  2 m of water behind it before the melt starts and the 16.2 m boulder
  measures nearly sharp on the short cast (0.83x). offset
  `dof_focus_offset_m` 2.0 → 2.5, **rejected and reverted**: at 2.5 the
  fly sits only 0.5 m inside the far edge, and with the 1.2 m far
  transition that is ≈40% of maximum blur on the most important subject;
  at 2.0 the fly keeps a 1.0 m margin and measures sharp. The extra
  foreground melt 2.5 would buy is invisible anyway (near bank is
  textureless — see above).

Shipped: `dof_focus_mode "split"`, `dof_band_near_m 1.0`,
`dof_band_far_m 2.0`, `dof_focus_band_m 3.0`, `dof_focus_offset_m 2.0`,
`dof_amount 0.7`. No winner picked — Topher compares the four frames.

## Still differs

- **Nothing here was seen.** Every claim above is a pixel measurement; the
  Octopath reference comparison (ot2_102.jpg, zoom_106.png) and the final
  "does it look tilt-shifted" call need Topher's eyes. UNVERIFIED by eye.
- **The line ribbon was never isolated in a frame** (see above): inferred
  from construction, not measured, not seen.
- **The four frames only span ≈1.1 m of focus distance** (14.08 m short vs
  12.96 m long). 12.96 m is the closest fly the stream allows: the water
  edge (z = −0.65 with margin) is 2.05 m in front of the angler, who is
  6.4 m below the camera, and the reach is 3.67 m — a purely lateral
  target at the angler's own z (≈11.8 m by the straight-line maths) is
  clamped out of the water by `_clamp_to_water_xz`. A wider focus sweep
  needs a different spot (closer water edge, or a cast across a wider
  reach), i.e. a scene change.
- **gshot window size is not pinned in this crew environment**: runs came
  out 1890x1020, 1600x900 and 936x501/516 (one run even changed size
  mid-run). The delivered frames and the A/B rig here happen to agree at
  936x501, so the ratios apply to them; a 1280x720 run (Topher's) will
  frame differently — the short-cast fly is in frame there too (half hFOV
  27° vs fly at 17.8°), but coordinates will differ.
- **Tree crowns barely melt** (18.6 m): DOF acts on them but the change is
  small (edge ratios 0.98–0.99x) — thin low-contrast cones against fog
  plus the heavy vignette (strength 0.92) crush the edges there.
  Scene-dressing/grade limit, not a DOF number.
- **No visible foreground blur**: the near bank strip is flat and
  textureless (A/B mean ≤ 0.2/255 below row 225), so the near half of
  trait 1 has nothing to act on. Needs foreground props placed nearer the
  lens (scene job).
- **Rise ring unmeasured here** (natural bites off in the compare
  scenario); it is on the focus point by construction but no frame proves
  it.
- Whether offset's tighter far edge (fly + 1.0 m) reads as "better
  tilt-shift" or "fly too close to the melt" is exactly the call the four
  frames are for.