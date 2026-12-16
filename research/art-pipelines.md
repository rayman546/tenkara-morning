# Pixel-art & image pipelines — research digest

Sources: "Local AI Pixel Art & Animation Pipeline for Godot HD-2D - Deep Research" (2026-12-08),
raw `../../tenkara-reference/research/2026-12-08-pixel-anim-pipeline.md`,
https://docs.google.com/document/d/1N3fZZlRQ--DSPh4iyOYmI-EkNzMgLDatv74xapRqbN0/edit ·
"Local LLM + ComfyUI to HD-2D Pixel Art Pipeline" (2026-12-12),
raw `../../tenkara-reference/research/2026-12-12-comfy-pipeline.md`,
https://docs.google.com/document/d/1eKkJFAalY8yniJuVCX_f_ZTIWiHMS-SLERSnV3zreZg/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins. The 12-08 dossier was already mined into
the archived `docs/archive/GEMINI-SPRITE-RESEARCH.md`.

## Adopted (→ backlog / spec D-number)

- **Commercial-safe model swap for placeholder replacement (D9):** FLUX.2-klein-4B (Apache-2.0) +
  an Apache-2.0 pixel-art LoRA, or Qwen-Image-2512 / Qwen-Image-Edit-2511 (Apache-2.0), in place of
  Qwen-Image-2.1-Turbo in `tools/comfy-repaint`. Do the swap when replacing placeholders.

## Already done

- Never bake rod/line into sprites; hand socket per frame (`hand_r` in manifests).
- Blender 3D → 2D and Nano Banana + `tools/char-build` (chop, normalise, palette, manifest).
- Deterministic post-processing after AI (proper-pixel-art, palette snap, sprite-check gate).

## Parked (→ backlog)

- **Unified master palette** (backlog item): map every asset to `data/palette_master.gpl` in **Oklab**
  space with no dithering (perceptual nearest colour beats RGB distance).
- **Cleaner chroma-key matte:** lossless PNG in (no JPEG — its colour subsampling bleeds magenta),
  flood-fill the #FF00FF border, gate interior holes, unmix edge pixels, binarise alpha.
- **Batch generation flow:** model writes a validated JSON manifest for 10–30 assets, unload the model,
  run ComfyUI headless over its REST API, `POST /free`, finish on CPU — never swap models per sprite
  on 12 GB VRAM.
- **Normal maps for sprites** from Blender camera-space normal AOVs → sprite lighting
  (`hd2d-lighting.md`).
- **PixelOE** (Apache-2.0) for turning smooth renders/textures into pixel art; proper-pixel-art for
  fixing pseudo-pixel AI output.

## Rejected (why)

- Running the LLM inside ComfyUI nodes — forces a model swap per image on 12 GB.
- Pure 2D diffusion for animated characters — frame-to-frame drift (already learned the hard way).

## Stale — ignore

- Windows/Zluda/DirectML ComfyUI setup notes; 64×64 npc-sprite sizes; 32 px/m texel figures.

## Recipes worth keeping

- Keep-on-Nano-Banana vs move-to-local split (raw 12-12 §6): hero turnarounds/key art on Nano Banana;
  high-volume variants, icons and tileable textures local.
