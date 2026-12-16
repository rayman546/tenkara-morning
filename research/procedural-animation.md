# Procedural animation — research digest

Source: "Procedural Animation for Tenkara Morning - Deep Research" (2026-12-14) ·
raw: `../../tenkara-reference/research/2026-12-14-procedural-animation.md` ·
https://docs.google.com/document/d/11Ry0oDuCx-lHskRjmgOklB_UOje19WyWQ2jIfYxthGw/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins. **The dossier assumes 32 px/m; we are
64 px/m — double every pixel figure** (25 cm trout ≈ 16 px true scale, not 8).

## Adopted (→ backlog / spec D-number)

- **Rod + line upgrade (Next, with D7 trials):** keep the procedural rod, add a 1-spring tip-flex
  response coupled to line tension (presets per rod action, e.g. 6:4, 7:3); upgrade the line to a
  16–20 node substepped XPBD/Verlet chain (≈6 substeps, 1 iteration each, rod tip interpolated per
  substep, analytic water-surface clamp, separate air/water drag so high-sticking reads). Needed for
  the rod–line triangle and a believable hook slip.
- **Rule: never spring-lag logic.** Springs lag only the visible sprite/rod; hitboxes, aim point and
  fight state stay exact (avoids "sloppy" feel).

## Already done

- Rod and line drawn procedurally (never baked into sprites) — DESIGN art conventions.
- Wading waterline/ripple collar, footstep rings (DESIGN look canon).
- Nano Banana authored cycles as the character foundation (angler v2).

## Parked (→ backlog)

- **SecondOrderDynamics helper** (t3ssel8r semi-implicit Euler, f/z/r params, ~60 lines): footstep
  bob (f 5.5, z 0.55, r 1.2, 1 px), movement lean (f 2.5, z 0.75), cast anticipation (r −0.8, f 3.2,
  z 0.4), fly bite-dip, hanging signs/lanterns, catch-card pop → animation pass. Starting values.
- **Fish as shader-animated cards** (subdivided PlaneMesh + MultiMeshInstance3D, sine wave with
  quadratic amplitude envelope `A(s) = L·(0.05 − 0.13 s + 0.28 s²)`, tail-beat frequency driven by
  speed/acceleration, not amplitude) **+ streambed shadow offset** as the main depth cue → J1 decision
  + R7. An alternative to sprite-kit sheets; Topher decides J1.
- **Fish behaviour states** (hold behind boulder facing upstream, dart to intercept fly, burst/coast
  when hooked) driven by the existing `StreamField` → R4/R7.
- **Foliage wind shader:** bake vertex colours in blendkit (R = height^1.5, G = tip, B = phase), one
  world-space wind uniform for all trees/ferns/reeds → seasonal art pass.
- **Wildlife:** 2–3 frame frogs/salamanders that hop away when you approach; noise-path dragonflies
  and a visible mayfly hatch → atmosphere + read-the-water clue.
- **Decal contact shadows** (Nearest filter, ray-snapped) under characters → look polish.
- **Dual-rate motion** (camera/water/rod/line at 60 Hz, sprites/critters at 12–15 fps stepped) →
  animation pass; A/B before adopting.

## Rejected (why)

- Cosserat quaternion rod — twist invisible on a thin rod.
- Skeleton2D / SubViewport layered sprite compositing — experimental, alpha halos, shadow flicker.
- Raycast-IK salamander legs, Kármán-vortex fish gaits — invisible at our scale.
- Per-clump interactive foliage displacement — root tearing, popping.
- Post-process palette quantizer over 3D lighting — banding strobe in motion.

## Stale — ignore

- 32 px/m pixel maths, 48–56 px characters, Mirror Pond hero koi spine, Cedar Trading Post, Wren,
  68-colour palette (we use per-character 40-colour + `palette_master.gpl`).
- Godot 4.8 classes (Trail3D etc.) — we are on 4.7.2.

## Recipes worth keeping

- Frame-rate-independent smoothing: `x = lerp(x, target, 1 − exp(−k·dt))`.
- Authored-vs-procedural table (raw §6.2): characters authored + whole-sprite springs; rod/line/water/
  foliage procedural; small critters authored 2–3 frames.
