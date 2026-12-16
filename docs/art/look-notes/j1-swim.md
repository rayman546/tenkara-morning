# J1 swim install — look note (orchestrator rewrite 2026-12-16, after the still-scale fix)

Frames: `~/Games/vibes/tenkara-reference/review/2026-12-16-j1-swim/` (scenario `tests/scenarios/j1_swim.json`,
re-shot after commit b576a5c). Opened by the orchestrator.

- **01_catch_minnow_a / 02_catch_minnow_b:** Pond Minnow swim loop on the catch card, crisp NEAREST pixels,
  same art scale as the old 2x still. a/b differ mostly in the tail and pectoral fin (a still frame cannot show
  motion; the loop itself is covered by tests/test_fish_swim_anim.gd).
- **03_catch_bluegill:** Gemini bluegill loop, fits the box (the tallest fish, ~81 px art) without clipping.
- **04_catch_ito_still:** Ito has no swim sheet: the still shows at the SAME 2x scale and the catch panel is the
  SAME height as 01 (fixed: before b576a5c the still drew at 1x because SwimIcon used node scale, which
  Containers reset on sort).
- **05_notebook:** catalog rows align for swim and still cards (equal footprint). In frame: lit Oikawa and Ito
  stills, silhouettes for uncaught fish; the lit Golden Pond Koi card is scrolled out (only its caption shows at
  the top). One frame cannot prove the notebook icons animate.

Rough edges: captions sit under their icons, so a scrolled view starts with orphan captions at the top; the
koi swim card should be in view in a future shot. pond_shiner sheet unused (no species).
