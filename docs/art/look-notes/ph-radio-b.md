# ph_radio_b — look notes (Tier A blendkit, v2 polish pass, 2026-12-19/20)

Built with blendkit (`bk-start prop` → `bk-run` → `bk-review` → `bk-final`) against
`.crew-scratch/refs/radioB.jpeg` (Nano Banana turnaround, kept out of git) per
`docs/design/2026-12-19-ph-radios.md`. Source: `assets-src/models/ph_radio_b/ph_radio_b.py`;
CPU pixel-art textures in `assets-src/models/ph_radio_b/tex/` (painter: `.crew-scratch/make_tex_ph_radio_b.py`, scratch).

## v2 changes (cloud-review fixes + textured polish pass)
1. **Grille overhang fixed** — grille shrunk to 0.125 × 0.105 m and recentred strictly inside the flat
   front octagon face (x −0.135..−0.01, z 0.070..0.175): visible cedar margin on all 4 sides.
2. **Grille ring removed** — the 3D recess/cone cylinders are gone; the faint circular speaker-cone
   shadow is painted into `speaker_cloth.png` (soft dish + whisper ring, low contrast) over the woven
   cross-hatch cloth grid.
3. **Needle & bezel clip fixed** — no floating 3D needle/tick bars. `dial_b.png` (128×64) paints the
   backlit amber gradient, dark bezel border, curved arch scale, tick marks and the angled red-orange
   needle with pivot hub; the wooden bezel is now a continuous rectangular frame (4 overlapping cedar
   bars, no gaps) around the recessed arch dial.
4. **Knobs stepped** — reviewer round 2: the near-black base disc (`knob_collar_dark`, r 0.026) is
   WIDER than the beveled brass step (cone r 0.021→0.016) and the brass face cap (r 0.016), so a dark
   ring frames the brass head-on and the knob reads as a chunky stepped protrusion, not a flat disc.
5. **Cord coil & foot gap fixed** — reviewer round 2: the coil is 4 horizontal loops stacked on a
   vertical spring axis (tilted 20° about X, rotated in place about each loop centre), so it reads
   side-on as a short coiled cord like the reference (not three face-on rings); a 16 mm plug tail hangs
   just behind the bottom loop. Coil hangs at world x 0.085 (rear-view lower-left), clear of the
   lower-left foot; feet pulled inside the chamfers (0.040 m boxes at ±0.118, ±0.052) so no gap shows
   at the lower-right chamfer/foot.
6. **Textured** — `cedar_wood.png` (64×64, tiled 0.35 m/repeat box-projected grain + chamfer edge wear),
   `speaker_cloth.png` (64×64, 0..1 fit on the grille), `dial_b.png` (0..1 fit on the dial),
   `rear_b.png` (128×64, 0..1 fit on a single back panel: vents upper-right + cord socket lower-left in
   the REAR view, u flipped for rear-view orientation). All `ShaderNodeTexImage`, `interpolation =
   'Closest'`, packed into the GLB. Note: blendkit `finish()` box-projects over custom UVs when a
   material carries `bk_tile`, so the script assigns UVs itself and leaves `bk_tile` unset.

## Dimensions & counts
- Cabinet: chamfered octagonal-corner prism (45° cuts, C = 0.042 m), 0.36 × 0.19 × 0.196 m; with feet
  the cabinet+feet height is 0.22 m as specced. Overall with rear antenna: **0.360 × 0.241 × 0.376 m**
  (VERIFY PASS; depth = knob protrusion forward + coil/antenna rearward).
- **1084 tris** (budget ≤ 2200), 29 parts, 0 detached, **6 materials** (budget ≤ 6): `cedar_wood`,
  `speaker_cloth`, `dial_amber` (emission strength 0.35 per the v2 spec), `brass_dark`,
  `knob_collar_dark`, `rear_panel`.
- Review loop: 7 iterations in this pass (VERIFY fixes: coil torus only spans its tube radius along its
  axis → `forward_is_plus_y` FAIL twice, fixed by pulling the knob faces in and pushing the coil back;
  coil rings rotated about the world origin instead of their own centres → one detached tail, fixed with
  an in-place rotation `location = c − R·c`). Reviewer round 2 (flat-disc knobs + face-on coil rings)
  → knob base widened past the brass step, coil re-oriented side-on → 2 vision reviews since the last
  final (7, 8) → `bk-final` → READY → `tools/model-install` + `godot --headless --path . --import`.

## What the frames actually show (all opened)
- **Iter-15 draft sheet:** FRONT view — octagonal chamfer silhouette, woven cloth grille strictly inside
  the flat face with the faint circular cone shadow, amber arch dial with painted scale + ticks +
  red-orange needle inside the continuous cedar bezel (no floating bars), two knobs with a visible dark
  ring framing the beveled brass face (zoomed crop confirms the stepped read), 4 tight feet, antenna
  upper-right. REAR view — cedar grain, two columns of vent slots upper-right, cord socket + side-on
  coiled cord (stacked horizontal loops + plug tail) at lower-left, antenna upper-left (rear-view).
  Cedar grain tiles cleanly on the cabinet.
- **`tools/model-shot --area town --at "0,0.2,0,3.0;1.5,0.2,180,3.0"`** (scale 3.0, spacing 1.5, 05:01
  town light): both instances in frame. Left (rot 0, front to camera): cedar grain + woven grille
  visible, dial glows warm amber (needle detail not resolvable at this distance), dark knob rims read
  around the pale brass faces, chamfered silhouette + feet tight. Right (rot 180, back to camera): wood
  grain, vent slots upper-right and the coiled cord hanging at the lower-left all visible. No blown-out
  materials. Labels: **TESTED** (frames opened).

## Known nits (accepted)
- Dial needle detail washes into the amber glow at scale 3.0; emission 0.35 per v2 spec.
- Coil reads dark-on-dark against the shadowed rear panel at contact-sheet scale (clear in the town crop).