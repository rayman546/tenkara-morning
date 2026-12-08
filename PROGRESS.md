# PROGRESS.md

Pi: log each milestone here (What changed / What I ran / Label per item / Could not verify). Add "Tool requests" for anything missing in tools/.

## Tool requests
(none yet)

## Session handoff 2026-12-08 (end of night)
DONE: toolchain A0-A5 (gshot, kokoro-say, npc-serve + gauntlet 20/20, sprite-check, GODOT-NOTES), design + plan, project folder. Pi NOT launched yet.
SPRITES = UNSOLVED (Topher: "real bad, very boring"). Findings:
- AI edit chains (tools/sprite-loop.py, scorer tools/sprite_score.py): identity OK, poses barely change, ghosting/lost rod. Base frames at 512x768 (18 s turbo) fixed the 3-arm problem. Static art only.
- 3D->pixel (assets-src/sprites/proto3d/angler.py + paint.py): crisp, consistent, walk/run/cast x 3 views work, but looks like a boring mannequin. NOT chibi (Topher's call), ~4.5 heads, 64x64 cell.
- Research: PixelLab / Retro Diffusion RD-Animation are hosted+paid; RD Flow 64 is local but static-only; FLUX.2-klein 32x32 walk LoRA exists (hf svntax-dev/pixel_spritesheet_4walk_small_lora_v1).
- Ideas not yet tried: hand-authored pixel cutout parts (AI-generated parts, bone-animated in Godot); 3D render as pose guide + AI repaint per frame at 64px; paint pass with dithering/hand highlights; local pixel LoRA.
- Octopath specifics (direction/frame counts) unverified; convention = 3 directions + mirror.
NEXT: decide sprite route with Topher (look at proto3d/cells/*_x3.png first), then give Pi launch cmd + starter prompt.

## Gemini sprite research (read 2026-12-08, saved as GEMINI-SPRITE-RESEARCH.md; Drive doc 1N3fZZlRQ--DSPh4iyOYmI-EkNzMgLDatv74xapRqbN0)
Written for WINDOWS (stale: we are Linux). Agrees 3D->2D wins for animated characters. New useful ideas: (1) MPFB2 (CC0 Blender addon) real-proportion human + Rigify; Mixamo clips (needs Adobe login = Topher step); (2) paint UV TEXTURES with ComfyUI once, apply to the 3D mesh (consistent AND richer than my box mannequin); (3) PixelOE / pixfix / alpha-bleed for the pixel pass instead of my majority vote; (4) tenkara rod rendered procedurally in Godot (Verlet line), not baked in sprites; (5) camera-space normal-map AOV for HD-2D lighting, Godot Sprite3D has NO normal-map support (use QuadMesh + spatial shader); (6) 64x64 cell, ~56px figure, PPU 32 (Sprite3D.pixel_size 0.03125). Qwen-Image 2.1 licence = non-commercial. Many claims tagged [MY ESTIMATE]: smoke-test before trusting.

## MPFB2 installed (2026-12-08, Topher approved)
v2.0.18 from extensions.blender.org (sha256 c075b3e9...a2dad verified), installed via `blender -b --command extension install-file -r user_default --enable mpfb.zip` (the `extension sync` command fails: Blender online access off). Module: `bl_ext.user_default.mpfb`; API `services.humanservice.HumanService.create_human(...)`. Run Blender WITHOUT --factory-startup or the extension is ignored. Smoke test creates a 19158-vertex human headless. Asset packs (clothes/hats) are a separate download, not yet fetched.
