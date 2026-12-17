# Fight cues, fish-loss trials, rod/line physics — research digest

Source: "In-World Fight Cues, Fish-Loss Trials, and Procedural Rod-Line Physics - Deep Research"
(Gemini daily job, 2026-12-16) · https://docs.google.com/document/d/1TjklhPSwyNXK7DjESpuy8ooSH_6SJ9wIA8jZuuRe0p4/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins. Most of the dossier restates
`fishing-feel.md` and `procedural-animation.md` (it cites them); only the new parts are below.
**Wrong in the dossier:** "zero procedural rod/line deformation" — the rod and line were already
procedural bezier ribbons bending with tension (area_base.gd).

## Adopted (→ 3a rod/line v2, `docs/design/2026-12-16-rod-line-v2.md`)

- **Taut line must not stretch:** iterative XPBD/Jacobi chains show ~25 % length error under high
  tension (Liu et al. 2022, arXiv:2202.09714); a direct solve or a blend to the exact taut shape gets ~2 %.
  → 3a blends the chain to straight from load 0.5 → 0.8.
- Substeps beat iterations (Müller, Ten Minute Physics XPBD): 6 substeps × 1 iteration. (Already in
  procedural-animation.md; confirmed.)
- Tip spring starting values ω 28, ζ 0.45; hookset/surge impulses.

## Adopted for 3b (fight cues + fish loss)

- **Tension audio = two crossfaded looping layers** (low hum / high taut creak) driven by
  `pitch_scale` + `volume_db` through baked curves. Avoid `AudioStreamGenerator` (≈0.5 s default
  buffer latency in GDScript) and `AudioEffectPitchShift` (FFT warble/smear). Never let pitch_scale
  reach 0 (clamp ≥ 0.05) and avoid step jumps (clicks). Starting map: pitch 0.75 → 1.85, volume
  −40 → −8 dB over tension 0 → 1.1.
- **Rumble:** weak motor 0.10–0.35 for head-shakes in the sweet spot, strong motor 0.40–0.85 above
  0.75, pulse while over-tension accrues. **Always `Input.stop_joy_vibration` on landed/escaped/
  pause/state exit.** Guard with `Input.has_joy_vibration`.
- **Accessibility: keep an optional minimal tension arc** (setting: diegetic / minimal arc / full) so
  colour- or hearing-limited players are never without feedback; never colour-only cues (pair shape +
  sound + rumble). Default mode = Topher's call in 3b.
- Hook slip starting value: slack (tension < 0.12) sustained ~1.4 s → `hook_slipped` (fly and line kept,
  pool spooked 60–120 s). Reserve `snapped` for sustained redline.
- Cozy counter-evidence (Stardew threads): tier 1–2 fish need generous recovery windows; consider a
  relaxed-fight assist alongside the existing Relaxed Cast.

## Parked / rejected

- Billboard line shader with custom AABB + min pixel width: our `RibbonMesh` already faces the camera;
  revisit only if the line aliases at distance.
- C# rope plugins (verlet-rope-4): rejected, project is GDScript-only.
