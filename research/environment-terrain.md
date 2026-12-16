# Environment building & terrain tools — research digest

Sources: "HD-2D Tenkara Environment Pipeline" (2026-12-09),
raw `../../tenkara-reference/research/2026-12-09-env-pipeline.md`,
https://docs.google.com/document/d/1bKvHO7rxvhKjWLz88ryjdpjHPsXmicg-pvGd6aEQG2Y/edit
(already mined into DESIGN look canon; archived copy `docs/archive/research/GEMINI-HD2D-ENVIRONMENT.md`) ·
"AI Tools for Video Game Terrain Map Generation" (2026-12-12),
raw `../../tenkara-reference/research/2026-12-12-terrain.md`,
https://docs.google.com/document/d/1krfAj4HMb-7j5ZSB0GrdVPdCvZBKjR9hBq-gx7HsjGw/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins.

## Adopted (→ backlog / spec D-number)

- Nothing new into canon; both feed areas 3–10 and interiors.

## Already done

- Hand-modelled Blender terrain + `.glb`, one shared flow field (`StreamField`), alpha-scissor wading,
  16-slot ripple buffer, low raking sun + sky ambient + local FogVolume mist, narrow-FOV perspective
  camera, ≤ 450 draw calls budget (DESIGN look & camera canon).

## Parked (→ backlog)

- **Areas 3–10 terrain:** hybrid route — real elevation data (USGS 3DEP / Copernicus GLO-30) or
  procedural macro shape, then erosion/cleanup in Blender, hand-finished; AI only for blockout ideas.
  No Steam AI disclosure needed for non-AI procedural terrain.
- **Stream level design:** build each stream as linked ~4.5 m "tenkara squares" covering tailout, run,
  pool + undercut bank, pocket water, riffle, plunge pool — every holding spot readable from the bank.
- **Interiors (m28 house, fish market):** baked `LightmapGI` with JNLM denoiser suits static rooms;
  test on RADV first. (Avoid AreaLight3D on RDNA2 — see `hd2d-lighting.md`.)
- **Ground shimmer:** compare `filter_nearest` vs `filter_nearest_mipmap_anisotropic` on panning slopes.

## Rejected (why)

- 3D world models / Gaussian splats for playable ground — no real geometry or relighting.
- Gaea with an AI agent — its EULA bans agents/MCP control and training on outputs.
- Depth Anything 3 GIANT/LARGE weights — CC BY-NC (only DA3MONO-LARGE is Apache-2.0).
- Hunyuan3D-2.1 — licence excludes EU/UK/South Korea.

## Stale — ignore

- 32/40 px/m, "restrained DOF" (DESIGN now: heavy Octopath tilt-shift), Mirror Pond planar reflection,
  Cedar Trading Post hub, ≤ 250k triangles (DESIGN: ≤ 1,000,000).

## Recipes worth keeping

- Six smoke tests (raw 12-09 §9) — reuse the method when a new rendering feature lands.
