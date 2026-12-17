# Fight-cues review frames (2026-12-16, crew tomato, all 5 frames opened after re-shoot)

Frames: `tenkara-reference/review/2026-12-16-fight-cues/` (stream2 deep pool, 05:00, clock paused).
Scenario: `tests/scenarios/fight_cues.json`. Run readings: 01 tension 0.66; 02 tension 1.02 with
over_tension_time accruing (0.32); 03 fish_x −1.89; 04 fish_x +1.09; 05 slipped with `weak_hook` false.
In 03/04 the fish runs 1.2 s with no steering and tension pinned to 0.9 just before the shot (unpinned,
tension decays to ~0.16 and the pull-side bend is too small to see — noted below).

- **01 fight sweet spot (tension 0.66):** a green partial arc (roughly a quarter of the semicircle) sits by
  the far tree line; the line runs from the rod tip out to the right onto the water and the rod/line bow to
  the right. Bottom hint "Pull opposite with Left/Right Arrows (ease on surge)". No old FightPanel bars.
  Fish itself not visible (underwater).
- **02 over-tension (tension 1.02, accruing):** a RED semicircle arc sits centred by the tree with the white
  notch at its top; a white ring/boil is on the water to the angler's right; two "SURGE! Ease rod to
  center!" banners show (one world-space bubble at the angler, one at the bottom). No old bars.
- **03 fish running left (no steering, 1.2 s):** the line bows clearly to the LEFT of the angler, toward
  where the fish ran (fish_x −1.89); the rod tip reads left of upright. The arc is a small green sliver
  (tension had decayed toward ~0.3 by the drawn frame). No old bars.
- **04 fish running right (no steering, 1.2 s):** the line bows clearly to the RIGHT of the angler — a long
  taut curve sweeping right across the water (fish_x +1.09) — mirroring 03. The arc is again a small green
  sliver by the tree. No old bars.
- **05 hook slip (normal timing, `weak_hook` false):** back to Idle; the upper banner reads "The hook pulled
  free — keep the line tight." (confirmed via `Fishing.last_escape_message`). No arc, no bars; the aim ring
  is on the ground.

**Gone:** the old debug fight bars are absent from every fight frame (default gauge = Arc). **Rod toward
the fish:** 03 vs 04 show a mirrored, clearly visible lateral bow once tension is held up; with the fight
left to itself the tension decays to ~0.16 within ~0.3 s and the pull-side bend scales with tension
(`area_base.gd`: `pull_side ∝ tension`), so an unsteered run shows almost no bend — the cue only reads
while the line is loaded.
