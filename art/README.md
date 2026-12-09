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
| F level lines, tippets, nippers | game/assets/items/ | 96x96 | STYLE MISMATCH (flatter, toy-like): regenerate with sheet A attached as reference |

Known weak spots: the net mesh is thinner than one art pixel in places (some strands drop out); the stream midge lost its feathery antennae; the carbon rod was re-snapped at the sheet scale (sheet-chop does this automatically when an item's scale disagrees with its sheet) and its shaft wobbles by a pixel.
`art/.gdignore` keeps the source sheets out of the Godot project.
