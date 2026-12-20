# Handoff: 3D prop pipeline for the Antigravity orchestrator (written 2026-12-20 by Claude)

Antigravity orchestrates from here. Claude owns the tools (`tools/part-*`, `tools/crew`, `~/Projects/crew`) and any
Blender/Colab generation work. If a tool misbehaves or lacks a feature, write it in your hand-off to Topher and stop;
do not patch `tools/`. Put a dated line for this in `MASTER.md` yourself (Claude does not edit MASTER).

## What exists (all on `main`, pushed at `2edd3cc`; suite: 38 tool tests in `tools/tests/test_part_*.py`)
Multi-part prop pipeline, default generator = **OmniPart** (Colab), TRELLIS for single-piece props:

| Step | Tool | Runs where | Notes |
|---|---|---|---|
| 1 mask | `tools/part-masks SPEC.json` | Tomato CPU | spec of rects/polygons/strips/colour rules -> `NAME_rgba.png` + `NAME_labels.png` + preview. Open the preview. |
| 2 generate | OmniPart on Colab L4 | Colab (needs Topher) | recipe: `tenkara-reference/trellis-test/colab/omnipart/` (private). Needs Topher's runtime, upload click, download Allow. **Claude runs this, not you.** Not yet run start-to-finish on a fresh runtime. |
| 3 prep | `tools/part-prep mesh_textured.glb --name N --height H --cutout SRC.png --tris T --split --out DIR` | Tomato CPU | lift, bake-down, pixelify, true height, grounded. Read `N_prep_report.json` flags. |
| 4 assemble | `tools/part-crafter all assets-src/models/N/assembly.json` | Tomato CPU | geometric critic is built in; `errors` = fail, `warnings` = look. `--vision` is advisory only. |
| 5 install | `tools/part-crafter install assets-src/models/N/assembly.json` | Tomato | **only after Topher sees frames and says yes.** `--dry-run` first. |

Everything in steps 1-4 is CPU only: it does not touch Qwen4 on `:8083` or the crew.

## State of the three Colab-batch props (rebuilt 2026-12-20 from OmniPart parts)
`assets-src/models/{trail_lantern,display_rack,signpost}/assembly.json` (untracked on purpose: they point at private
`tenkara-reference/trellis-test/out/op_parts/*.glb`). All three build with 0 errors:

| Prop | Tris | Height | Parts | Critic |
|---|---|---|---|---|
| trail_lantern | 7498 | 2.20 m | post (arm, roof, stone base) + `lantern_body` (separate, swing pivot) | min visibility 0.98 |
| signpost | 5000 | 2.10 m | post + `arrow_board` (separate) | min visibility 0.91 |
| display_rack | 8997 | 1.78 m (frame 0.95 m) | `rack_frame` + `rod0..rod3` (separate) | 1 warning: 3 small detached islands on the frame (330 tris, the tins) |

Review frames (Topher cannot see the scratchpad): `tenkara-reference/review/2026-12-20-omnipart-assemblies/`
(`all_three_sheets.png` + one sheet each). `part-crafter install --dry-run` passes for all three.
**Not installed. Waiting for Topher's look and OK.** Known flaws: rack rods are slightly wobbly (OmniPart mask is 37x37),
rack frame texture is dark-ish (mean 0.23, 11% near-black), signpost/lantern textures are painterly rather than crisp.

## Work you can orchestrate now
1. Ask Topher to look at the frames above. On OK: Claude runs `part-crafter install` (or tell Claude to) and
   `tools/model-shot` frames; then a **crew job** (tests first) wires the props into the areas via `data/areas/*.json`
   (NOT `player_house.json`, which stays off limits) and checks collision/placement with `tools/gshot`.
   Part names are stable ids: `lantern_body` (swing pivot, light socket `light_origin`), `arrow_board` (swappable),
   `rod0..rod3`, sockets in each `.kit.json`.
2. New multi-part props: write the request in `tenkara-reference/ASSET-REQUESTS/`, hand to Claude. Needs 3/4 view image,
   a part list, real height in metres. Claude does masks + Colab + prep + assembly; you review frames with Topher.
3. Do not start Colab yourself, and never run image generation or `local_mesh.sh` while the crew is busy.

## Rules that still apply
- Never commit anything from `../tenkara-reference/` (repo is public). Frames for Topher go in `tenkara-reference/review/`.
- Never touch Topher's real save; private `XDG_DATA_HOME`, `tools/run-tests`.
- Do not touch `assets-src/models/ph_radio_a/`, `ph_radio_b/`, or their `game/assets/models/` files; leave the untracked
  `game/assets/models/ph_radio_a_tb.*` alone (Topher decides).
- Merge to main only with Topher's OK, `--no-ff`, full suite, then push.
- Open every frame yourself and say what you see.

## Lessons baked into the tools (so nobody re-learns them)
- Judge an exported GLB by texture stats (`part-prep` report), not by preview renders: previews hid a broken bake for hours.
- Split OmniPart parts share one frame: place each at `pos [0,0,0]`, no `attach_to`, only the base `merge: true`.
- Details: `docs/design/2026-12-19-part-crafter.md`.
