# Angler v2 frames (Nano Banana repaint of the Blender poses), 2026-12-09
- **Built and wired:** the 250 frames below are normalized, palette-snapped and installed into
  `game/assets/characters/angler/` (128x128 cells, anchor [64,127], ppu 64, feet on row 126,
  torso centred on x=64, max opaque height 112 px) via `tools/char-build all
  art/characters/angler_v2/build.json`. The palette (40 colours, mkpalette Oklab k-means +
  Aseprite snap) lives at `art/characters/angler_v2/palette.gpl`; the rod-hand sockets are
  preserved from the old rig in `art/characters/angler_v2/hand_r.json` and written into the new
  `manifest.json`. The pipeline (`tools/char-build` + a per-character `build.json`) is generic:
  drop an `<anim>_<view>_<i>.png` set in a `src` dir, point `out` at
  `game/assets/characters/<name>`, run `tools/char-build all <build.json>` — reusable for NPCs.
- 128x128 cells, feet on y=127, torso centred at x=64. Facing follows the game's convention: side/3-4 views face LEFT (right = mirrored in CharacterSprite).
- Done: idle x5 views (4 frames), walk, run, wade, fight x5 views (6 frames). fight v1 reads as a boxing guard (fists up, a jab in side 4-5): judge it with the code-drawn rod in the hand before rerolling. run/wade cut with `tools/anim-chop` (2026-12-10). Source sheets: art/incoming/strip_*_v1.jpeg (+ p2_repaint_walk_v1 for walk_side).
- Source frame heights varied 105-127 px between sheets (Nano Banana drew each sheet at its own density); `tools/char-build` now normalizes every sheet to 112 px, so the variance is gone in the installed frames.
- walk_front34 frames 4-5 were drawn facing the other way and are mirrored here; a reroll would be cleaner.
- Review: art/review/angler_v2_views.png, art/review/angler_v2_<anim>_<view>.gif
- net: hoop came out thin in the front views (strands too thin, lost with the magenta); fine from behind.
- Tests: tests/test_angler_v2.gd covers manifest, 250 frames, palette cap and hand_r wiring.