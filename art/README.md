# art/: AI-generated source sheets (Nano Banana 3, Gemini app)

- `incoming/` original downloads, never edited (sheetA_stream_v1.jpeg = 6 stream fish, sheetB_pond_v1.jpeg = 6 pond fish, 2026-12-09).
- `review/` contact sheets (4x, neutral background) for Topher to judge by eye.
- Pipeline: `tools/sheet-chop SHEET --names id1,id2,... --out game/assets/fish` (magenta background, reading order).
  It uses proper-pixel-art from the venv `~/.local/share/pixelart-venv` (`python3 -m venv ...; pip install proper-pixel-art`) to snap to the true pixel grid, removes magenta fringe, keeps 32 colours (libimagequant), centres on a 160x80 canvas and never shrinks the art.
- Fish standard: 160x80 canvas, facing LEFT, ~135-140 art px long. The prompt that produced sheet A is in the Claude session of 2026-12-09; the reusable rules: 3x2 grid, flat #FF00FF, no text, "about 120 pixels long in art pixels", side view facing left, colored dark outline, 3-4 tone cel shading, light upper left. Ask for PNG when the download offers it (JPEG bleeds pink into outlines; the tool copes).
