# Look notes: town T4 — fish market NPC (Hana) on the L12 porch

Job: fish-market-npc (Pillar 4 "the locals tell the truth", Pillar 3 "a diorama
at dawn"). Frames: `tests/scenarios/town_t4_fish_market.json` -> `shots/`.
Reviewer pass: the angler was re-staged beside Hana (first pass had him 0.7 m
in front, hiding her; now at x -22.0 so both read separately) and the
sell-only shop panel shrinks to a 520x240 counter (first pass was the full
1080x600 box, almost empty).

## 01_fishmonger_porch — TESTED (frame opened)
The angler stands on the L12 porch west of the fishmonger: both sprites are
fully visible side by side in front of the market stall (baskets, crates,
awning), the fishmonger (ponytail + vest, idle) at the door with the cobble
porch under her. Context hint reads **"E talk · B sell fish"**. Morning mist
at the bottom edge; no occlusion of either character.

## 02_talk_panel_sell_btn — TESTED (frame opened)
AskPanel titled **"Hana"** (four question chips, question input, full-width
**"Sell Fish"** button). The camera has eased toward the pair; Hana stands
clear of the angler at the stall edge and is fully visible above the panel.

## 03_sell_fish_ui — TESTED (frame opened)
Sell-only shop, compacted by `ShopPanel.open_mode("fish_market")`: a small
centre panel (title **"Cedar Town Fish Market"**, coins, "Fish Market (0 fish
in creel)", **Sell All**) sized to its content, not the full 1080x600 box —
the catalog scroll, "Gear Counter" label and item preview are hidden and the
porch, angler and fishmonger stay visible around it. Empty creel -> no creel
icons; the panel reads as a market counter rather than an empty window.

## Golden regression — TESTED
`GSHOT_FAST=1 tools/gshot` on look_golden_{stream,pond,hub} into
`shots/m19_golden`, then `tools/frame-diff tests/golden/look shots/m19_golden`:
all four frames **mean 0.000, 0 changed px** (hub, pond, stream idle+drift).
The hub shopkeeper and its full catalog shop are untouched; `open()` restores
the scene's own ShopBox rect, so the hub panel is pixel-identical.