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

## MPFB angler build (2026-12-08 evening)
- Asset packs (all CC0) unpacked into `~/.config/blender/5.3/extensions/.user/user_default/mpfb/data/` (zips kept in ~/Downloads/mpfb-packs): system assets, hats01, shirts01, pants01, shoes01, hair01. No vest/straw hat exists: model them.
- `assets-src/sprites/angler3d/build_angler.py`: `build(spec)` makes a clothed human (spec {"assets":[(kind,name)...]}); `HumanService.create_human(scale=0.1)` (scale is in DECIMETRES: 1.0 gives a 13 m giant); clear the default Cube/Light/Camera first (the "grey slab" bug); run Blender without --factory-startup.
- Division of labour (Topher): Claude models the MAIN angler by hand; Qwen4/Pi makes NPCs + other assets, so build a spec-driven NPC tool for it (JSON: outfit/hair/colours/anim schedule -> sprite sheets -> sprite-check gate).
- Tenkara cast reference (Topher's teaching + Tenkara USA): false-cast 12 o'clock (vertical) <-> ~2 o'clock (forward, ~60 deg), ABRUPT stops, compact stroke, cast hard enough to flex the rod, then hold at 2 and release. Rod is procedural in Godot (bend + line), not baked.
- NEXT: rig (add_builtin_rig game_engine), real materials/colour override, model straw hat + vest, poses (walk/run/cast), pixel pass (PixelOE or own), then NPC spec tool.

## Angler rig + poses WORKING (2026-12-08)
`assets-src/sprites/angler3d/`: `angler_rig.py` (MPFB human + game_engine rig + cut-down sweater vest + modelled straw hat + procedural rod; poses by aiming bones: walk 6, run 6, cast 12 x front/back/side), `paint.py` (pixel pass), `preview/*.gif` (watch these), `cells/` (64x64 frames + sheets). Run: `blender -b -P angler_rig.py -- raw walk run cast && python3 -I paint.py cells raw` (NOT --factory-startup). ~10 s total.
GOTCHAS: (1) the game_engine rig is built around the pelvis, ~0.855 m too low: shift the BONES in edit mode (moving the rig OBJECT also moves the child meshes and hides the bug). (2) pose bones via `aim(rig, bone, direction)` (rotate about head so y axis points along target), no axis maths; (3) foot aim removed: it stretched the boots; (4) hat/vest are modelled, not from packs; (5) rod is a separate mesh placed at hand_r each frame (Godot will replace it with a bending procedural rod + socket).
Cast = Topher's drill: rod 12 o'clock (vertical) <-> 2 o'clock (~60 deg forward), twice, then hold at 2, release.
KNOWN WEAKNESS: no face features, 1px rod, thin low-contrast figure, only 3 tone bands. NEXT: face/eyes + richer palette, idle, wade, hookset/play/net anims, then the spec-driven NPC tool for Qwen4.

## 2026-12-08 late: characters in Godot (Topher approved the angler as the starting skeleton, refine later)
DONE: 8 animations (idle walk run wade cast hookset fight net); spec-driven `tools/npc-sprite` (+ tools/sprite3d/{spec,character_rig,paint,gate}.py, tests test_npc_spec.py 10/10, test_npc_gate.py 7/7); data/characters/{angler,old_ranger}.json built; `CharacterSprite` + look-dev scene `game/scenes/angler_preview.tscn`, shots in shots/angler/ (gshot, opened and checked). Character standard in data/sprite_standard.json ("character": 64x64, 40 colours, foot rules).
OPEN: face features, thin props, grey hair covering face; NPC persona->spec for Qwen4 (B4); water/fog look; Sprite3D has no normal maps (HD-2D light on sprites needs a spatial shader later).
NEXT: launch Pi on B1 (starter prompt), review at Checkpoint 1.
