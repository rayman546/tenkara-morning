# art/: AI-generated source sheets (Nano Banana 3, Gemini app)

- `incoming/` original downloads, never edited (sheetA_stream_v1.jpeg = 6 stream fish, sheetB_pond_v1.jpeg = 6 pond fish, 2026-12-09).
- `review/` contact sheets (4x, neutral background) for Topher to judge by eye.
- Pipeline: `tools/sheet-chop SHEET --names id1,id2,... --out game/assets/fish` (magenta background, reading order).
  It uses proper-pixel-art from the venv `~/.local/share/pixelart-venv` (`python3 -m venv ...; pip install proper-pixel-art`) to snap to the true pixel grid, removes magenta fringe, keeps 32 colours (libimagequant), centres on a 160x80 canvas and never shrinks the art.
- Fish standard: 160x80 canvas, facing LEFT, ~135-140 art px long. The prompt that produced sheet A is in the Claude session of 2026-12-09; the reusable rules: 3x2 grid, flat #FF00FF, no text, "about 120 pixels long in art pixels", side view facing left, colored dark outline, 3-4 tone cel shading, light upper left. Ask for PNG when the download offers it (JPEG bleeds pink into outlines; the tool copes).

## Sprite sets (2026-12-09)
| Sheet | Output | Canvas | Notes |
|---|---|---|---|
| A stream fish, B pond fish | game/assets/fish/ | 160x80 | facing left |
| C flies | game/assets/flies/ | 96x64 | hook eye left |
| D hatch insects | game/assets/insects/ | 160x112 | facing left; ids match data/insects.json (insect_<id>) |
| E rods, net, creel, fly box | game/assets/items/ | 128x128 | rods drawn collapsed-ish, diagonal |
| F level lines, tippets, nippers | game/assets/items/ | 96x96 | v2 (regenerated; v1 was flat and toy-like) |

Known weak spots: the net mesh is thinner than one art pixel in places (some strands drop out); the stream midge lost its feathery antennae; the carbon rod was re-snapped at the sheet scale (sheet-chop does this automatically when an item's scale disagrees with its sheet) and its shaft wobbles by a pixel.
`art/.gdignore` keeps the source sheets out of the Godot project.

## UI, title and player v2 (2026-12-08)
| Sheet | Output | Notes |
|---|---|---|
| UI-1 panels | game/assets/ui/panel_*.png (trimmed) | notebook, shop, label, catch, dialogue, hudstrip; flat centres -> 9-slice |
| UI-2 controls | game/assets/ui/{btn,tab,checkbox,checkmark,bar}_*.png | hover/pressed made in code (modulate) |
| UI-3 HUD icons | game/assets/ui/icon_*.png | ~40 px each |
| UI-4 logo | game/assets/title/title_logo.png (429x116) | the 1 px pale line over magenta was lost in cleanup: draw it in code or regenerate with a thick dark line |
| UI-4 key art | game/assets/title/title_keyart.png (480x270) | exact 4x at 1920x1080 |
| P1 turnaround | art/characters/angler_v2_ref/ | new look, ~122 px tall at 7 px/art px |
| P2 repaint test | art/characters/angler_v2_ref/walk_side_repaint_*.png, art/review/p2_walk_repaint.gif | PASS: outfit and poses held across 6 frames. NB faced him LEFT (mirror) |

`tools/sheet-chop` gained `--canvas trim` (tight crops for UI) and `--pixel-width N` (force a density so separate sheets match).
