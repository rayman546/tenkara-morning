# HD-2D lighting, sprites & shaders — research digest

Source: "Godot 4.7 Forward+ HD-2D Lighting, Sprites & Shaders - Deep Research" (2026-12-13) ·
raw: `../../tenkara-reference/research/2026-12-13-hd2d-lighting.md` ·
https://docs.google.com/document/d/1p2CYVuqPVYAIWLcjHC3aFMZp__1qPQWKLEj6Lc9eg4I/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins.

## Adopted (→ backlog / spec D-number)

- Nothing new into canon now; everything below is parked against existing look items.

## Already done

- **The m10c "blowout"** the dossier diagnoses (base `data/look.json` glow 2.0 / sun 9.5): every live
  area overrides it (sun ≈ 2.55–2.75, glow 0.65, bloom 0.06). Do not re-apply its preset table.
- Alpha-scissor sprites (opaque pass 0.5) — keeps sprites out of DOF blur bleed (Godot #65116).
- No TAA (DESIGN budgets: FXAA or 2× MSAA).

## Parked (→ backlog)

- **Lit sprites (backlog "sprite lighting"):** Sprite3D has no normal maps in 4.7.2 → host sprites on a
  QuadMesh with a custom spatial shader (`NORMAL_MAP`, nearest filter, Y-axis billboard from
  `MAIN_CAM_INV_VIEW_MATRIX`). Low morning sun collapses billboard shadows into slivers → visual quad
  `cast_shadow = OFF` + child **shadow-proxy** quad `SHADOWS_ONLY` facing the light.
- **Outfit layers (backlog "outfits"):** composite body/waders/shirt/vest/hat into one albedo + one
  normal texture at runtime with `DrawableTexture2D.blit_rect_multi()`; always clear-blit first
  (AMD D3D12 uninitialised-memory bug #123507).
- **Water polish:** refraction must re-check depth at the displaced UV and fall back to unrefracted if
  the sample is above the waterline (stops boulders/waders smearing into water, proposal #6025);
  reverse-Z depth reconstruction (Godot ≥ 4.3).
- **DOF/AA rules:** DOF blur amount 0.04–0.06 (halo rings above ~0.06), hexagon bokeh (cheaper),
  `alpha_to_coverage` OFF on pixel sprites, MSAA 2×/4× (+ SMAA 1× optional), TAA off.
- **RDNA2 rules:** avoid AreaLight3D (register spike), keep SDFGI off, develop on Vulkan; for a
  Windows release either Vulkan or D3D12 with Shader Baker run on a Windows GPU host → packaging.

## Rejected (why)

- Its WorldEnvironment preset (sun 2.1, AgX white 7.2, additive glow 0.25) as a target — our tuned
  per-area look already fixed the problem; re-tune only by eye.

## Stale — ignore

- "32 px/m isometric grid", orthographic camera option, Steam Deck as a current target.

## Recipes worth keeping

- Grazing-light shadow-proxy pattern and the refraction depth-reject idea (raw §4.2, §5.2) — read the
  raw shader before building; translate names.
