# m12 wading visuals: boots submerged + waterline ripples on stream2 (VERIFY)

Job "wading-visual-verify" (pillar 2). Scenario `tests/scenarios/wading_verify.json` on
`res://game/scenes/stream2.tscn`: an eval step places the angler at **(8.5, 1.45)** — the lower
gravel edge at the `gravel_dropoff` lane — then calls `_update_wading()`, waits 0.5 s, and shoots
`wade_stream2.png` (`GSHOT_FAST=1 tools/gshot ... shots/m12/v-1`, exit 0, no WARN/TIMEOUT).

## Measured state (from the run's EVAL lines)

- `geo.ground_y(8.5, 1.45)` = -0.313 m (from `data/areas/stream2_height.json`; lower water body
  "lower" has level 0.0 there), so **wade_depth = 0.3132** — inside the briefed 0.22-0.40 band.
- `is_wading` eval printed `true`. `_update_wading()` re-grounded y to -0.313 and put the ripple
  collar at local y = wade_depth + 0.02 (terrain branch), i.e. ~0.02 m above the water plane.

## wade_stream2.png — one literal line per frame

- `wade_stream2.png`: the angler stands mid-frame in the lower brook (frame is 1600x900); the
  teal, foam-speckled water plane cuts him flat at mid-shin (screen y≈713): the water shader is
  opaque (`render_mode cull_back`, no ALPHA in `water.gdshader`), so the submerged ~0.31 m of
  legs — his feet project to y≈753 — are hidden beneath the water surface, not tinted through
  it; the sprite colours above the waterline stay unchanged right down to the cut (pixel check
  at x≈805: olive/brown through y≈712, water colour only from y≈718 down), and a faint pale
  ripple ring arcs around his legs at the waterline (the standing collar, amp 0.45 — the outer
  ring reads clearly on both sides of his legs; the inner staggered rings are much fainter, as
  the shader intends for move_boost = 0). The dark cliff bank fills the top band, cedar trunks
  crown it, the HUD shows "Idle - Sakasa Kebari, 06:30".

Zoom evidence (crops of the same frame, opened): the crop around the legs
(`shots/m12/v-1/wade_legs.png`, region 720,620-900,780) shows the legs cut off flat where the
opaque water plane crosses them, with the soft bright ripple ring hugging that waterline on
both sides; a full-width strip crop (0,680-1600,840) confirms the waterline runs level across
the whole figure and the near-bank band starts just below it.

## Visual issues noticed

1. The standing ripple collar is faint (by design: amp 0.45 when idle). It reads as ONE soft ring
   at this size, not the "2-3 concentric rings" the shader draws; the older, younger rings fade
   into the water sparkle. Fine while idle, but worth re-checking on a moving-wade frame —
   move_boost = 1 should make the three rings clearly visible.
2. A dim pale ring-shaped patch sits on the water left of the angler (~px 300, 710 in the
   1600x900 frame), partly clipped by the near-bank band at its lower edge. The zoom crop could
   not resolve it as anything but a bright ring/foam shape (possibly a sub-surface rock or a
   stray glint); it does not touch the wading visuals.
3. The submersion reads correctly: the measured water depth at his spot is 0.313 m, so the
   opaque water plane crosses him at mid-shin (screen y≈713) and the boots below it are simply
   not visible — no floating gap, no over-sink, and nothing drawn on top of the surface.

## Verification trail

- `godot --headless --path . -s tests/run_tests.gd`: **245 passed, 0 failed** (no SCRIPT ERROR).
- `GSHOT_FAST=1 tools/gshot tests/scenarios/wading_verify.json shots/m12/check`: `wade_stream2.png`
  written, EVAL lines `wade_depth = 0.313199884223934`, `is_wading = true`, exit 0.
- Golden/regression side: stream/pond/hub re-rendered into `shots/m12/golden` and
  `tools/frame-diff tests/golden/look shots/m12/golden` reports **FRAME-DIFF OK, changed px 0,
  all 4 frames** — the dry idle frames are byte-identical to `tests/golden/look`.