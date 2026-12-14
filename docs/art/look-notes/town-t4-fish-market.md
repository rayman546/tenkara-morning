# Look notes: town T4 — fish market NPC (Hana) on the L12 porch

Job: fish-market-npc (Pillar 4 "the locals tell the truth", Pillar 3 "a diorama
at dawn"). Frames: `tests/scenarios/town_t4_fish_market.json` -> `shots/`.
Reviewer pass: the angler was re-staged beside Hana (first pass had him 0.7 m
in front, hiding her; now at x -22.0 so both read separately) and the
sell-only shop panel shrinks to a compact 520x128 counter (first pass was the
full 1080x600 box, almost empty; the first fix-up still left a 520x240 slab —
now the height is 128 px and only grows while creel icons are visible).

## 01_fishmonger_porch — TESTED (frame opened)
The angler stands on the green grass strip in front of the cobble porch at
the south edge of the L12 stall, facing it; Hana (navy vest) stands on the
porch itself at the stall's right edge beside the crates and counter. Both
sprites are fully visible with no occlusion: the stall carries crates and
tubs of orange produce, a meal sack and straw bags under the awning, and a
potted cactus in a wooden tub planter (stone slab at its base) stands on the
porch to the left. Context hint reads **"E talk · B sell fish"**
bottom-centre; the bottom edge of the frame is the close foreground road,
out of focus under the tilt-shift blur.

## 02_talk_panel_sell_btn — TESTED (frame opened)
AskPanel titled **"Hana"** in the lower-left: four question chips ("What's
working?", "Where's the hot water?", "What's your biggest catch?", "Where's
the tackle shop?"), a question input with an **Ask** button, and a
full-width **"Sell Fish"** button. The camera has eased toward the pair;
the angler and Hana both stand clear and fully visible above the panel.

## 03_sell_fish_ui — TESTED (frame opened)
Sell-only shop, compacted by `ShopPanel.open_mode("fish_market")`: a small
520x128 brown counter panel in the upper-left of the screen (title **"Cedar
Town Fish Market"** with a close **X**, "Coins: 0" on the header row, then
"Fish Market (0 fish in creel)" beside a **Sell All** button) — one tight
slab, no blank body. The catalog scroll, "Gear Counter" label and item
preview are hidden; the stall, the angler on the green grass strip and Hana
on the porch all stay visible around it. Empty creel -> no creel icons, so the
panel stays at its compact height; it grows only while the creel-icons row
is visible.

## Golden regression — TESTED
`GSHOT_FAST=1 tools/gshot` on look_golden_{stream,pond,hub} into
`shots/m19_golden`, then `tools/frame-diff tests/golden/look shots/m19_golden`:
all four frames **mean 0.000, 0 changed px** (hub, pond, stream idle+drift).
The hub shopkeeper and its full catalog shop are untouched; `open()` restores
the scene's own ShopBox rect (`_box_full`), so the hub panel is
pixel-identical.

## Door-socket collider rule (recorded from the review pass)
`AreaBase._spawn_npcs` skips the NPC body collider when the NPC spawns within
a metre of a lot's `Door_` marker (Hana stands exactly on `Door_L12`). That
exemption is required: `tests/test_town_buildings.gd::test_town_lot_colliders_block_buildings_and_keep_doors_clear`
asserts a radius-0.4 probe at every door position is pushed by no collider.
Do not remove it; the comment in `_spawn_npcs` names this test.