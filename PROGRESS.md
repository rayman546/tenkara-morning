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
