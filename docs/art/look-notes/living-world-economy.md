# Living-world economy: catch price + fish market counter look note

Scenario `tests/scenarios/living_world_economy.json`, one `GSHOT_FAST=1 tools/gshot` run into
`~/Games/vibes/tenkara-reference/review/2026-12-16-living-world-economy/`. Frame 01 runs in
`res://game/scenes/stream2.tscn` (Clock paused, `Fishing.set("current_fish_id", "fish_yamame_t2")`
then `Fishing.complete_net()` -> CAUGHT state with a 27.0 cm Tier 2 yamame); frames 02-03 switch
scene mid-run (`{"scene": "res://game/scenes/town.tscn"}` step) after `Fishing.reset()` — so the
stale CAUGHT state from frame 01 does not follow into town — and drive
`Town/ShopPanel.open_mode("fish_market")` at `Clock.hour` 21 and 10, with a literal catch dictionary
added to `Creel` before frame 03. Exit code 0, no WARN/TIMEOUT, no SCRIPT ERROR (only the usual
renderer leak-at-exit ERROR lines gshot always prints). Every frame was opened with the image tool.
Note: `FishingNet.build_catch(...)` inside an eval fails ("Invalid named index 'FishingNet'"), so
the creel fish is added as a plain dictionary literal.

## Frames (one line each)

- **01_catch_price (stream2, CAUGHT, yamame 27.0 cm):** the CatchPanel sits center-screen with the
  yamame sprite, "Landed: Yamame Trout (Tier 2, 27.0 cm)", a "Sells for 19 coins." price line and
  Keep (K)/Release (R) buttons; the price does not crowd the buttons (it sits above them) but the
  price line is noticeably small and low-contrast against the parchment panel compared with the
  Landed line — readable, yet the quietest text in the frame.
- **02_market_closed (town, hour 21, HUD 21:00 moon icon):** the compact "Cedar Town Fish Market"
  counter sits clean in the night scene (no leftover CatchPanel): "Coins: 0", "Fish Market (0 fish
  in creel)", a greyed-out Sell All button and the closed line "The market is closed. Hana opens at
  6 AM." (confirmed by the MessageLabel eval) — clear, the disabled Sell All reads correctly, and
  the frame is correctly dark; the figure in frame is the player angler at the town spawn (Hana is not visible, no lantern pools; orchestrator correction 2026-12-16).
- **03_market_open (town, hour 10, HUD 10:00):** the same counter is now open — Sell All is enabled
  and the MessageLabel reads empty (closed line dropped), the panel has grown to show a yamame creel
  icon row reading "Fish Market (1 fish in creel)", with no panel overlap or clipping anywhere in
  the frame.

## Rough edges

- **Price line is understated:** "Sells for 19 coins." is a small dark line on parchment; on a busy
  frame it is easy to miss next to the bigger "Landed:" label. Fine, but worth a contrast/size pass
  if prices become a core loop signal.
- **CatchPanel state must be reset in scenarios:** `Fishing` is an autoload, so a CAUGHT state
  carries across a mid-run scene switch and the stale CatchPanel overlaps town UI; `Fishing.reset()`
  after shot 01 clears it and frames 02-03 are clean.
- **Eval limitation:** gshot evals resolve identifiers against one root node only, so class-name
  helpers (`FishingNet.build_catch`) and multi-root expressions can't be used; drive state with
  literals or single-node chains.
- **No price on the counter's creel row:** the fish icons show which fish you carry but not what
  Sell All would pay; selling is a blind total until the "Sold catch for N coins!" message lands.
