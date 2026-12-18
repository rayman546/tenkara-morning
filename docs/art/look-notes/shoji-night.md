# Shoji at 02 / 06 / 12 / 19 — what the frames show

Scenario: `tests/scenarios/shoji_night.json`, player house, Clock paused, hour set to 2, 6, 12, 19;
all four frames from the same camera (tatami/bedroom room, camera yaw 90°). Frames in
`.crew-scratch/shoji/` (01_hour02, 02_hour06, 03_hour12, 04_hour19); every frame opened.

## What is in frame

The bedroom/tatami room seen from the entry side: angler standing on the tatami edge, orange futon on a
blue mat to the right, shelf and chest along the right wall, dark plank walls, pale plaster panels on the
left side wall, and — across the top of the frame, behind the bed — one band of shoji: a lattice grid of
paper panes, 8 lattice columns × 3 rows (clearest in 03_hour12), with a pale, foggy/translucent band under
the sill. A dark ceiling beam crosses the band and partly obscures the shoji in every frame. The entry-room
camera at spawn does not show any shoji; only this view does.

## Shoji vs surrounding surfaces, per frame (sampled from the 1600×900 frames)

Luminance means over the pane area / dark plank wall / tatami / left plaster panels:

| hour | shoji band L | mean rgb | plank wall L | tatami L | plaster L | shoji vs surfaces |
|---|---|---|---|---|---|---|
| 02 | 40 | (48, 39, 26) | 19 | 58 | ~80 (strip x≈410-440) | lighter than plank wall, **dimmer than plaster and tatami** |
| 06 | 127 | (143, 126, 91) | 35 | 82 | — | brighter than plank wall and tatami |
| 12 | 179 | (193, 179, 140) | 43 | 95 | — | brightest surface in frame |
| 19 | 78 | (89, 77, 55) | 27 | 69 | ~107 (same strip) | lighter than plank wall, **dimmer than plaster** |

The plaster numbers were re-measured on the frames for this revision (strip at x≈410-440, y≈280-330:
L≈80 at 02:00, L≈107 at 19:00); the wider plaster panel field (x≈290-330) reads L≈78 / 95, same ordering.

## Per-frame description

- **02:00** — panels read as flat dull olive grey-brown (48, 39, 26); the lattice lines are only faintly
  visible. The shoji is lighter than the dark plank wall it is set into, but the pale plaster side-wall
  panels (L≈80) and the tatami (L≈58) are clearly brighter than the panes (L≈40): it reads as unlit paper
  at night. A warm orange light falls on the bed and the right side of the tatami; the HUD shows the moon
  icon.
- **06:00** — the grid jumps to a soft pale warm cream/khaki (143, 126, 91), the lattice silhouetted in
  dark brown. Panels are clearly the brightest surface group in the room, but stay muted — no glow.
- **12:00** — warm pale cream-yellow (193, 179, 140), the middle panes reading almost white-yellow
  (backlit look); the shoji is unmistakably the lightest thing in the frame, standing out hard against the
  dark plank wall. The ceiling beam cuts across the top of the band.
- **19:00** — muted warm beige-yellow (89, 77, 55); lattice visible, panes clearly lighter than the plank
  wall and tatami but distinctly dimmer than the plaster side-wall panels (L≈107) and dimmer than 06. The
  room carries the same warm orange light on the bed and right side of the tatami as 02.

## Verdict on the pixels

The shoji band follows the clock monotonically in brightness: 02 < 19 < 06 < 12 (L 40 / 78 / 127 / 179).
The four mean RGB values keep nearly the same warm ratio (e.g. 143/126/91 vs 89/77/55), so the frames show
a brightness change, not a warmth change. In all four frames the shoji is lighter than the plank wall and
furniture it sits in; at 02 and 19 it is dimmer than the pale plaster walls, so at night it does not read
as the brightest surface in the room. Nothing in these frames shows the "midday look all night" failure the
spec describes.