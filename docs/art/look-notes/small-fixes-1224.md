# Frame check — small fixes in all three zones (2026-12-24)

Rendered with `GSHOT_FAST=1 GSHOT_TIMEOUT=300 tools/gshot tests/scenarios/<scene>.json ./shots/small-fixes-1224`.
Every PNG below was opened and read. Every frame is 936×501 px (the gshot window is 1280×720; the saved
frames come out at 936×501). Godot printed its usual exit-time RID-leak ERRORs on shutdown; no SCRIPT ERROR
and no gshot WARN/TIMEOUT.

Frames in `shots/small-fixes-1224/`:

| file | scene | px |
|---|---|---|
| tp_0800.png | terraced_pool (Cloudstep Pool) 08:00 | 936×501 |
| tp_1700.png | terraced_pool 17:00 | 936×501 |
| cascade_steps_0800.png | cascade_steps (Stairstep Falls) 08:00 | 936×501 |
| cascade_steps_1700.png | cascade_steps 17:00 | 936×501 |
| reed_marsh_0800.png | reed_marsh (Heron Reach) 08:00 | 936×501 |
| reed_marsh_1700.png | reed_marsh 17:00 | 936×501 |

## What I see per frame

- **tp_0800.png (Cloudstep Pool 08:00):** stone-terraced pond with a wooden footbridge centre-frame,
  god rays from upper right, grass/reed band at the bottom. The angler (tan wide-brim hat, olive-brown vest, orange-tan trousers) stands
  clearly visible on the near bank in front of the bridge, full body in frame. **The angler IS visible
  at Cloudstep Pool.**
- **tp_1700.png (Cloudstep Pool 17:00):** same layout in dusk light, warm rim light on the bridge and
  trees, water darker. Angler still clearly visible at the same spot, full body.
- **cascade_steps_0800.png (Stairstep Falls 08:00):** three-tier waterfall centre-frame dropping into a
  round pool; several god-ray streaks cross in front of and through the falls. The white stepped falls
  read clearly through the rays — the rays thin over the water but never hide it. Angler visible standing
  on the near bank in front of the pool, below the falls.
- **cascade_steps_1700.png (Stairstep Falls 17:00):** dusk; scene is dark but the tiered falls are still
  readable through the ray streaks (they are the brightest element in the middle of the frame). Angler
  visible on the near bank in front of the pool.
- **reed_marsh_0800.png (Heron Reach 08:00):** reed beds, stone islands, wooden bridge centre; the angler
  stands clearly visible on the near bank in front of the bridge (same spot as Cloudstep). The ground
  edge is closed: grass tufts and reeds run to the bottom, left and right frame edges with no void gap.
  The north-east (upper-right) corner IS still near-black at 08:00: dark canopy clumps over a near-black background (measured mean
  luminance ~13, ~80% of pixels <20), which can still read as a hole; the lit stone wall, reed islands and ray light sit
  below the corner, not in it.
- **reed_marsh_1700.png (Heron Reach 17:00):** dusk; ground edge still closed at bottom/left (dark grass
  to the frame edge, no void). The north-east corner is also dark canopy at the very corner, with the
  lit wall and rays below it; the near-black upper-LEFT region is likewise canopy shade, not a hole.
  Angler stands on the near bank in front of the bridge.

## Plain answers

- **Is the angler visible at Cloudstep Pool?** Yes — in both 08:00 and 17:00 frames the angler stands
  full-body, unobscured, in front of the bridge.
- **Can the falls be read through the rays at Stairstep Falls?** Yes — the tiered falls are readable
  through the god rays at both hours; at 17:00 the scene is dark but the falls remain the clear focal
  point.
- **Is the ground edge closed at Heron Reach?** Yes — at both hours the ground plane closes against the
  frame edges (grass/reeds to the bottom and sides); no void gap seen.
- **Is Heron Reach's north-east corner still near-black at 08:00?** Yes — the upper-right corner itself
  is near-black at 08:00 (and at 17:00). It shows dark canopy but can read as a hole; the lit stone wall and ray
  light sit below the corner in both frames.

## Flaws (reported, not fixed)

- Heron Reach north-east corner is near-black dark canopy at both hours (mean luminance ~13 at 08:00,
  ~80% of pixels <20); it still reads as a dead corner against the lit
  wall below.
- 17:00 frames are overall very dark (reed_marsh_1700 loses most of the left half to shade; the near-black
  upper-left of reed_marsh_1700 reads as a void-like patch even though it is canopy).
- reed_marsh_0800: the dark tree band across the top is a hard, near-black mass against the lit wall.
- Saved PNGs are 936×501, not the 1280×720 window size — noting in case golden-frame tooling expects the
  window resolution.

## Orchestrator edge check (08:00, angler placed at the map edges)

- **East edge [12.0, 6.5]:** grass now continues past the terrain edge. The dark corner is bigger than it looks from spawn: the raised ground and trees on the north-east side sit in full shadow and read as one near-black slab across the right half of the frame. **Not fixed.**
- **South edge [3.0, 12.5]:** closed. A faint horizontal seam shows where the terrain meets the apron.
