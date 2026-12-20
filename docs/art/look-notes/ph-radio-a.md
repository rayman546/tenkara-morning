# ph_radio_a — look notes (Tier A blendkit, 2026-12-19)

Player-house weather radio **A**, built to `docs/design/2026-12-19-ph-radios.md` from the `radioA`
turnaround reference. Category `small_prop` (bk-start's bare `prop` is rejected by plan validation).

## Dimensions & budget (verify PASS, `out/draft`/`out/final` report)
- Bounding box **0.360 × 0.221 × 0.377 m** (X width, Y depth incl. antenna tilt/back details, Z height).
  Cabinet 0.36 × 0.20 × 0.22 m incl. 0.03 m feet; antenna reaches ~0.37 m (spec range 0.34–0.38).
- **936 tris / 4 materials** (budget 1400 / 4), 29 parts, 0 detached islands, GLB 46 KB.
- Front faces **-Y in Blender** → +Z in Godot, toward the camera at rot 0.

## Materials (matte, restrained albedos per design spec)
1. `cedar_wood` (0.22, 0.12, 0.06) r 0.9 — body, frame rim, feet, tick bars, vent/battery panels.
2. `speaker_cloth` (0.48, 0.42, 0.30) r 0.95 — recessed grille panel.
3. `dial_amber` (0.62, 0.40, 0.14) r 0.45, emission strength 0.35 — dial window.
4. `brass_dark` (0.36, 0.28, 0.12) metal 0.4 r 0.55 — knobs, antenna + ball, vent slats, seam, cord block.

## Construction
Beveled cabinet body (bevel 0.002) + 4-piece front frame rim (bevel 0.004, front at y=-0.10); grille and
dial recessed 4 mm behind the rim; 2 chunky brass knob cylinders (r 0.023, 10 verts) protruding 8 mm;
4 feet; 3-segment cylinder antenna (radii tapering 0.009→0.0034, tilted out/back ~12°) with ball tip on the
top back-right corner; back: vent panel + 5 slats (rear-view right), battery plate + seam (rear-view left),
cord block (rear-view lower right).

## Review iterations (2 vision reviews → READY → bk-final)
1. Iteration 1 vs reference: grille filled too little of the left half; vent slats too proud/gold; antenna
   base too thin; body/rim shelf step; knobs small. Fixes: grille 0.13→0.145, body bevel 0.006→0.002,
   antenna radii up, knobs r 0.020→0.023, slats sunk.
2. Iteration 3 (final): battery seam and cord block enlarged for rear-view readability. Remaining diff vs
   reference is lighting only (neutral studio lamp washes cream→sage, brass→gold); albedos locked by spec.

## What the pixels actually show
- **Contact sheet (`out/draft`/`out/final/ph_radio_a_sheet.png`, opened)**: front view — cream grille left,
  amber dial with 3 dark tick bars upper right, two brass knobs lower right, beveled rim around the opening;
  rear view — 5 vertical slats upper right, battery seam lower left, cord block lower-right corner;
  top view — antenna at back-right corner with ball tip; underside — 4 feet at corners; three-quarter —
  proportions match the reference turnaround. Antenna visible in every view, no floating parts.
- **`model-shot --area town --at "0,0.2,0,3.0;1.5,0.2,180,3.0"` (`shots/models/ph_radio_a_town.png`, opened)**:
  left instance (rot 0) faces the camera — cream grille and amber dial block read on the front; right
  instance (rot 180) shows the back with the dark vent slats. Orientation correct, cedar/cream/amber read
  warm and not blown out under the strong town sun. Antenna too thin to resolve at this framing/scale
  (geometry confirmed on the contact sheet).

Status: **TESTED** (bk-run VERIFY pass, bk-status READY, sheet + model-shot frames opened). UNVERIFIED:
in-room lighting inside `player_house.tscn` (that capture belongs to the A/B comparison step, not this job).