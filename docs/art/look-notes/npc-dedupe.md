# NPC dedupe frames — 2026-12-16

Scenario `tests/scenarios/npc_dedupe.json`, town at Clock.hour 10.0, shots in
`/home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-npc-dedupe/`.

- **01_hana_greeting** — Talk panel open with Hana: name "Hana", four question chips,
  "Sell Fish" button, and the greeting "Early rise, fresh fish. Bring them in and I'll take
  a look." shown ONCE in the reply row under the question input; no subtitle bar anywhere.
  HUD clock reads 10:00. The fish-market stall fills the centre of frame; the Hana sprite is
  not clearly visible (camera looks down over the stall, no character figure legible).
- **02_dot_greeting** — Talk panel open with Dot: name "Dot", fresh chips ("What's working?",
  rod/prayer questions), "Buy Tackle" button, greeting "Fresh air and good tackle. Come in,
  take a look at the shelves." shown ONCE in the reply row; no leftover Hana greeting, no
  subtitle bar. Background is the town square, blurred; no NPC sprite legible in frame.
- **03_panel_closed_subtitle** — AskPanel closed: only the bottom subtitle bar is visible,
  carrying the single line "Well met. The river is running clear this morning." — exactly
  once, readable, no duplicate copy in a panel (none on screen). No NPC sprite visible; the
  town path behind is blurred.
