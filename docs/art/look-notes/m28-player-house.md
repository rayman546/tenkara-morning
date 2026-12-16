# m28: player house interior — walk-through look note

Scenario `tests/scenarios/m28_player_house_walk.json`, one `GSHOT_FAST=1 tools/gshot` run into
`~/Games/vibes/tenkara-reference/review/2026-12-15-m28-player-house/`. Scene
`res://game/scenes/player_house.tscn` (area `data/areas/player_house.json`, room shell
`player_house_interior.glb`). Every frame below was opened with the image tool.
Eval log: spawn yaw **0.0°**, spawn pos (0.9, 0.0, −0.7); frame 03 mid-blend yaw **47.5°** at
(2.22, 0.54, −5.98); frames 04/05 yaw **90.0°**; frame 06 back at yaw **0.0°** pos
(0.91, 0.0, −0.47). No gshot WARN/TIMEOUT, no SCRIPT ERROR in the run output.

## Frames

- **01_room1_front** (yaw 0.0°, spawn doma): angler stands on the grey flagstone doma in front of
  the "E exit to Cedar Town" door prompt; plank floor and posts to the right, warm irori glow
  spilling in from the right edge, white plaster wall with dark timber framing ahead-left and a
  green-lit doorway straight ahead. Shell reads correctly (posts, beams, textured floor/walls,
  nearest-pixel textures, no flat grey). Rough edge: the whole left ~40% of frame is near-black
  (unlit/outside the shell) and a blurry dark roof-beam blob sits at top-center, close to camera.
- **02_front_room_deck** (yaw 0.0°, pos 2.65, 0.36, −2.67): angler on the raised deck with the
  sunken irori to his right — stone kerb, dark pit, kettle tripod with a glowing kettle, clear
  warm fire pool on the stones; wall unit with pots/jars against the back wall, herb-rail and
  wall cards visible on the left plaster (alpha cut-outs, not opaque rectangles), fern pots at
  left, tatami room glimpsed through the north doorway. Rough edges: heavy blurry dark blobs in
  the corners/right edge (desk/beams within DOF blur range of the camera), plaster crack speckle
  reads slightly dirty-white.
- **03_threshold_mid_blend** (yaw 47.5°, mid-blend crossing north): camera caught mid-ease —
  angler stepping off the plank deck onto the yellow-green tatami, futon with blue mat entering
  frame right, cracked plaster + dark wainscot band left, warm tatami light pool. The yaw ease
  itself looks smooth (no snap); foreground beams blur into a dark band across the top.
- **04_tatami_room_yaw90** (yaw 90.0°, settled): the 90° room-2 camera works — view looks west
  across the textured tatami; shoji window with warm daylight glow top-right, futon and small
  chabudai bottom-right, angler fully visible through the tight (0.22) occlusion bubble facing
  screen-left. Rough edges: the camera sits outside the east wall (offset +6.2 m > max_x 6) so
  the left third is a big dark blur of the cut-away east wall/beam; the fish-print card near the
  wall corner reads as a tilted floating oval rather than a wall-hung print; roof-beam blur blobs
  top-right.
- **05_tatami_north** (yaw 90.0°, pos 2.35, 0.54, −9.59): north end of the tatami room — lit
  shoji window top-left, tansu chest with drawers ahead of the angler with a thin rod-rack tip
  beside it, red box on a shelf unit to his right, chabudai mid-room, futon filling the whole
  foreground. The futon (x 3.3) sits between the east-side camera and the angler, so it crowds
  ~40% of the frame and clips his legs; the hanging scroll is edge-on to this camera and barely
  identifiable. Rough edge: the futon top is a large flat saturated-orange area.
- **06_doma_exit_door** (yaw 0.0°, pos 0.91, 0.0, −0.47): back on the south doma — angler under
  the beam shell on the flagstone, exit prompt up, plank deck/steps and warm irori room to the
  right, plaster wall with timber posts left. Same character as 01 (walk is closed); same rough
  edges: dark left half, blurry beam blob top-center.

## Verdict / flags for Topher

- **Holds up:** textured floors (flagstone, planks, tatami), plaster walls with visible crackle,
  timber posts/beams, warm light pools (irori fire, shoji windows, lantern), wall cards with
  clean alpha, angler visible in every frame through the 0.22 bubble, yaw-0 → 90 blend smooth
  with hysteresis behaving (47.5° captured mid-blend, 90.0° settled). No missing/black/magenta
  surfaces, no obvious nearest-vs-lerp texture mistakes (all crisp pixel-scale).
- **Rough edges:** (1) dark blurry near-camera geometry (roof beams, east wall at yaw 90) eats
  the frame corners in every interior shot — DOF blur on shell parts inside ~1 m of the camera;
  (2) frame 05 futon dominance — camera-side of the futon blocks the angler and the scroll;
  (3) fish-print card at yaw 90 reads as a floating tilted oval; (4) kettle/irori pit placement
  looks right (kettle centered over the pit, glow pool contained by the stone kerb); (5) room-2
  camera x-offset places the eye outside the east wall, leaving the cut-away wall as a dark smear
  instead of a clean frame edge.
- **Not judged here:** roof shingles/cutaway hollowness from outside (no exterior view in this
  walk); plaster tone against the master palette (needs a side-by-side sheet, not this note).