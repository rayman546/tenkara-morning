# ph_radio_b — look notes (Tier A blendkit, 2026-12-19)

Built with blendkit (`bk-start prop` → `bk-run` → `bk-review` → `bk-final`) against
`.crew-scratch/refs/radioB.jpeg` (Nano Banana turnaround, kept out of git) per
`docs/design/2026-12-19-ph-radios.md`. Source: `assets-src/models/ph_radio_b/ph_radio_b.py`.

## Dimensions & counts
- Cabinet: chamfered octagonal-corner prism (45° cuts, C = 0.042 m), 0.36 m wide × 0.19 m deep ×
  0.196 m tall; with 0.03 m feet the cabinet+feet height is 0.22 m as specced.
- Overall with rear antenna: **0.360 × 0.236 × 0.376 m** (VERIFY PASS; depth includes knob protrusion
  forward and coil/antenna rearward). 1036 tris (budget 1400), 42 parts, 4 materials.
- Materials: `cedar_wood` (0.22, 0.12, 0.06) r0.9, `speaker_cloth` (0.48, 0.42, 0.30) r0.95,
  `dial_amber` (0.54, 0.33, 0.10 — deepened from the spec's 0.62/0.40/0.14 per review so the dark
  needle stays readable) r0.45 with emission strength 0.12 (lowered from 0.35 per review),
  `brass_dark` (0.36, 0.28, 0.12) for knobs/antenna/needle pivot only.

## Review iterations (7 bk-run iterations, 4 reviews, final = 2 vision reviews since last change)
1. **Iter 1–3** — chamfered octagon cabinet, grille, arch dial, knobs, feet, rear antenna, back vents
   + coil. VERIFY fixes along the way: `forward_is_plus_y` (knob protrusion outran coil depth), louvered
   cedar vent slats so slots read dark. Reviews 1–2 → READY → `bk-final` (first install).
2. **Reviewer round (iters 4–6)** — five points: dial stuck on instead of inset, emission washed the
   dial pale yellow and hid the needle, grille torus read as a bold dark "O", brass coil read as a
   bright spring, and look-notes claimed pixels not in the frame. Fixes: dial prism now sits 2 mm proud
   of the cabinet face (the cabinet cap is solid, a truly sunken dial would be hidden) inside a thin
   cedar bezel frame standing 8 mm proud → true inset read; emission 0.35 → 0.12; torus replaced by a
   cedar step + smaller cream centre step (subtle two-step recess); socket + coil switched from brass to
   dark cedar; bezel top bars dropped to sit on the arch.
3. **Iter 7 (final)** — dial albedo deepened to (0.54, 0.33, 0.10); `bk-final` 1036 tris, 2 vision
   reviews (3 and 4), `model-install` ok.

## What the frames actually show (all opened)
- **Iter-6/7 draft sheet + dial crop:** front view shows the octagonal chamfer silhouette (distinct
  from `ph_radio_a`), cream grille with a subtle two-step circular recess, amber arch meter framed by
  a cedar bezel with a readable angled dark needle + pivot + tick nubs, two brass knobs lower-right,
  4 feet, antenna upper-right; rear view shows two columns of dark louver slots and the dark cedar
  cord socket + coil at lower-left (no more brass spring).
- **`model-shot --area town` (scale 6, radios at dx 0 and 2.4, one at rot 180):** both instances in
  frame. Left (rot 0) faces the camera: cream grille + circle recess, warm (not washed-out) amber dial
  with visible needle, knobs, chamfered silhouette, antenna. Right (rot 180) shows its plain back with
  the dark coil hanging at its lower-left. No blown-out materials under the 05:01 town light.
  Labels: **TESTED** (frames opened).

## Known nits (accepted)
- Chamfers read subtle at game distance; knob/dial value contrast is low under dawn lighting.
- Bezel top bars cast a soft shadow band over the arch top (reads as bezel depth).
- Vent louvers read as dark slots only from directly behind.