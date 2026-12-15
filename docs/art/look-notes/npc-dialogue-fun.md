# NPC dialogue review frames — look notes (dialogue-review-frames)

Scenario `tests/scenarios/npc_dialogue_review.json` (gshot, 1600×900, GSHOT_FAST): town
(`town.tscn`, offline NpcClient, day 1 spring 06:30) greeting chips + replies for Hana
(fishmonger) and Dot (shopkeeper), then `stream2.tscn` for Old Wren (old_ranger). All 6
frames opened. `NpcClient.last_reply` evals, in order:

- Hana: `"A Tier 3 fish weighs in at 60 coins base, scaled by size."`
- Dot: `"A better rod: the 3.9m Keiryu Master Rod runs 200 coins."`
- Old Wren: `"Best time is the spring hatch—6:00 to 11:00; 15:00 to 20:00."`

The Dot reply contains a decimal (`3.9m`) and the subtitle bar rendered it whole — no
`9m...` sentence-split fragment. All three subtitle bars show complete sentences matching
`last_reply` exactly.

## Frame-by-frame (what I see)

- **npc_dialogue_01_hana_greeting_chips** — town market street, sharp focus: cobble sides,
  green grass strip, loaded stall/crate centre-frame, market stalls upper right, square stone planter with flowers at lower left beside the panel. HUD top-left `Idle ··· Sakasa Kebari` + coin 0; top-right
  cherry blossom icon, sun, `06:30`, `0/8`, `none`. Ask panel: name **Hana**, four orange chips
  reading "Where can I sell my fish?", "What do you pay for a Tier 3 fish?", "Which fish is
  worth the most?", "What's your biggest catch?", input `Ask a question...` + `Ask` button,
  reply label "Early rise, fresh fish. Bring them in and I'll take a look.", orange **Sell Fish**
  button, subtitle bar repeating the same greeting line. No Hana sprite and no angler sprite
  visible in frame.
- **npc_dialogue_02_hana_reply** — same view; reply label and subtitle bar both read "A Tier 3
  fish weighs in at 60 coins base, scaled by size." Chips unchanged. No character sprite visible.
- **npc_dialogue_03_dot_greeting_chips** — a sharp strip of town is visible along the top edge
  (stone path, green grass strip and stone building edges upper-left), below which the rest of
  the view behind the Dot panel falls off into heavy grey/white blur with a green patch left of
  centre; **no Dot, no angler and no Hana is visible** in this frame or 04. Panel: name **Dot**, chips "What's working?",
  "How much does a better rod cost?", "What rod do I need for the pond?", "What's your biggest
  catch?", reply label "Fresh air and good tackle. Come in, take a look at the shelves.",
  **Buy Tackle** button, subtitle bar repeats the greeting.
- **npc_dialogue_04_dot_reply** — same blurred background; reply label and subtitle bar both read
  "A better rod: the 3.9m Keiryu Master Rod runs 200 coins." Full sentence with the `3.9m`
  decimal intact, no fragment.
- **npc_dialogue_05_wren_greeting_chips** — stream2: misty conifer bank over a dark stone wall
  and blue water; two pixel sprites stand at the waterline just above the panel's top edge —
  a smaller blue-clothed figure left and a larger hatted figure right (consistent with an angler
  and Old Wren standing side by side; partly cropped by the panel). HUD top-right now
  `Blue-Winged Olive, Stream Midge`. Panel: name **Old Wren**, chips "What's working?",
  "Where's the hot water?", "When is the best time to fish?", "Is there a trophy fish around
  here?", reply label "Forty autumns on this brook, and she still keeps her secrets. Cast
  gentle.", subtitle bar repeats it.
- **npc_dialogue_06_wren_reply** — same view; reply label and subtitle bar both read "Best time
  is the spring hatch—6:00 to 11:00; 15:00 to 20:00." Em-dash and both time ranges render whole.

## Observations (no fixes proposed)

- The greeting appears twice before any question is asked: once in the panel's reply label and
  once in the bottom subtitle bar (frames 01, 03, 05). Same duplication for answers (02, 04, 06).
- Old Wren's 4-chip row fits the panel width in 1600×900 with no clipping; Hana's chips fit on
  one line too. No text clipping or overlap seen in any frame.
- In frames 03–04 the town background behind the panel is blurred to near-abstract and neither
  Dot nor the angler is visible; in 01–02 the town view is sharp but no NPC or angler sprite is
  visible either. Only frames 05–06 clearly show character sprites (two figures at the waterline).
- `state_summary` after the run: `area_id stream2`, `fishing_state IDLE`, `hour 6.5`,
  `season_id spring` — consistent with the scripted steps.

**Labels:** all six frames TESTED (opened and transcribed above); scenario JSON CHANGED.