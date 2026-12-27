# Heron Reach camera lock — reed_marsh 45 deg / tilt, bank + pier report

2026-12-24, crew job `camera-lock`. The locked fishing view: `data/areas/reed_marsh.json`
`camera.fishing.pitch_deg` 45.0 (distance_m 12.0 and fov 32.0 untouched) and
`data/tuning.json` `"fishing_sprite_mode": "tilt"`. Rendered with
`tools/two-view reed_marsh -5 5.5 shots/camera-lock/bank` and
`tools/two-view reed_marsh -5 0 shots/camera-lock/pier` (hour 8, weather clear, hidden
window, real renderer). Every frame below was opened and is described from what I saw.
Report only — nothing was fixed.

## Frames opened

- `shots/camera-lock/bank/reed_marsh_walk.png`, `_mid.png`, `_fishing.png`
- `shots/camera-lock/pier/reed_marsh_walk.png`, `_mid.png`, `_fishing.png`

(shots/ is never committed; the orchestrator copies them.)

## Bank spot (-5, 5.5)

- **walk:** unchanged low camera. Angler standing on the bank grass in front of the wooden
  pier, tree line and stone wall behind, pond islands and reeds on the water. No clipping,
  no voids, nothing covering the angler.
- **mid:** mid-blend angle. Angler fully visible in front of the pier, water band above
  reads normal. No clipping into scenery or the water line, no voids, nothing covering him.
- **fishing (45 deg, tilt):** water band across the top, bank grass past the bottom edge —
  no voids. Angler tilted (leaning away from the camera; hat, vest and legs readable) standing
  on the grass right at the waterline — feet on grass, not clipping into the water. The pier
  runs up behind him. Faint white aim circle and a fly swirl read on the water to his right.
  Right-side reed clumps are soft (tilt-shift blur); a pale foreground blur blob sits left.
  Nothing covers the angler; no scenery over the water.

## Pier spot (-5, 0)

- **walk:** unchanged low camera. Angler at the head of the pier, big white aim circle on the
  water, tree line and stone wall behind. No clipping, no voids.
- **mid:** pier runs toward the camera; angler at its head inside the aim circle, shore grass
  at the bottom. No clipping, no voids.
- **fishing (45 deg, tilt):** near top-down along the pier; angler tilted at the pier head
  (reads as a person leaning away from the camera), feet on the planks, not clipping into the
  water. Big aim circle, fly swirl at the pier's lower end. Blurred out-of-focus foreground
  grass/railing blobs cover the water at the bottom-left and bottom-right corners and the
  bottom shore grass covers the bottom band — these are foreground blur/shore, not voids.
  Upper water band clean; no fish shadows visible at this spot in these frames. Nothing
  covers the angler.

## Report summary

- **Angler clipping into scenery or water line:** none seen in any of the six frames. At both
  spots the tilted angler stands on solid ground (bank grass / pier planks).
- **Anything covering water or angler:** only tilt-shift foreground blur at frame edges
  (pale blob left on the bank spot; blurred grass/railing at the bottom corners on the pier
  spot) plus the UI aim circle and fly swirl. No scenery over the water or the angler.
- **Voids / see-through:** none in any frame; ground, water and bank run past the frame edges.