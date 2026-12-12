# stream2 area first look (m8, area_base terrain + waters)

Frame: `shots/m8/area/stream2_idle.png` from `.crew-scratch/stream2_area.json`
(scene `res://game/scenes/stream2.tscn`, one 0.8 s wait, then a shot). READ by the crew agent.

## Camera
The camera is still the inherited default from AreaBase (offset (0, 6.4, 9.2) behind the
angler, fov 32, tilt-shift DOF, foreground blur strip at the bottom). It is NOT tuned for
this area — a later job will reframe it. From this spawn the view is dominated by the
gravel spit; the stream channel crosses the top third of the frame and the rock tiers are
at the very top edge.

## What I see
- **Terrain model is there and reads as the diorama.** The baked
  `stream_area_01_terrain.glb` loads at the origin ("Terrain" child). Visible: the flat
  gravel spit under the angler with its mottled gravel texture, the dark streambed band
  beyond the spit's water edge with glitter specks on it, the stepped rock/grass terraces
  (trail terrace and tier 1/2) across the top of the frame, and a near-side dark step in
  the bottom-right (the lower pool's near edge). Dawn lighting: warm light on the spit,
  the channel sits in shadow, so the water planes read dark teal.
- **The angler stands on the gravel spit** at spawn (2.5, ~0.25, 5.0): feet on the flat
  gravel, not floating, not sunk; the cast-reach ring and aim marker draw normally around
  him. The heightmap snap (AreaGeo.for_area().ground_y) put him exactly on the spit top.
- **Water planes at plausible heights.** Three dark bands of `water_material` boxes
  (Water_upper / Water_riffle / Water_lower) lie in the channel: the riffle box is a
  visibly sloped strip between the upper run and the lower pool, with the glitter shader
  on it. Their exact levels are proven numerically by tests/test_area_stream2.gd
  (tops ~0.55 / ~0.275 / ~0.0) — at this fixed camera the perspective makes the upper
  run and the pool hard to tell apart, so I judge heights by the test numbers, not the
  pixels.
- **No old stream furniture:** no bank / far_bank boxes, no boulders, stones or trees;
  the frame is terrain + water + angler only. The signpost to the hub is far away at
  (16, 1.1, 8.5), off the right of this frame.
- HUD (top bars, hint strip) renders over the scene as usual; the bottom ~60 px are the
  blurred foreground strip (no foreground props configured for this area yet).

## Camera notes (do not tune now, for the later camera job)
- The default offset puts the spit mid-frame and pushes the whole channel to the top:
  the fishable water is a thin dark band. A higher/farther or angled camera (and probably
  a sun/ambient lift for the shadowed channel) will be needed to sell the upper run,
  riffle and lower pool.
- The dark water in shadow loses most of its colour; worth re-checking the look once the
  camera and lighting are addressed.

Labels: terrain + waters + spawn TESTED (test_area_stream2.gd passed and the frame above
was read); the numbers in it are from the test, not measured off the pixels.