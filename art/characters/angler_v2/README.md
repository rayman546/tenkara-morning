# Angler v2 frames (Nano Banana repaint of the Blender poses), 2026-12-09
- 128x128 cells, feet on y=127, torso centred at x=64. Facing follows the game's convention: side/3-4 views face LEFT (right = mirrored in CharacterSprite).
- Done: idle x5 views (4 frames), walk, run, wade, fight x5 views (6 frames). fight v1 reads as a boxing guard (fists up, a jab in side 4-5): judge it with the code-drawn rod in the hand before rerolling. run/wade cut with `tools/anim-chop` (2026-12-10). Source sheets: art/incoming/strip_*_v1.jpeg (+ p2_repaint_walk_v1 for walk_side).
- Height varies 105-127 px between sheets (Nano Banana drew each sheet at its own density; ppa can only snap to whole-pixel widths). Normalise in the next pass or accept.
- walk_front34 frames 4-5 were drawn facing the other way and are mirrored here; a reroll would be cleaner.
- NOT wired into the game yet (needs a manifest with cell 128, anchor, ppu 64, hand_r points for the rod).
- Review: art/review/angler_v2_views.png, art/review/angler_v2_<anim>_<view>.gif

- net: only `back` so far (2026-12-10). The mesh came out as a bare hoop (strands too thin, lost with the magenta). Fine from behind; watch it in the other views.
- STILL TO GENERATE (strips in art/outgoing/angler/): casta_* , castb_* , hookset_* (5 views each), net_front, net_front34, net_side, net_back34. Add the 'this is FISHING' line to cast/hookset prompts. Then wire the skin in (manifest: cell 128, anchor, ppu, new hand_r points).
