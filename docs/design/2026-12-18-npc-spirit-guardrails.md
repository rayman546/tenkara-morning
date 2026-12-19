# NPC Spirit & Mechanical-Truth Guard Rails (Topher 2026-12-18 evening)

Updates `docs/design/2026-12-18-npc-qwen35-guardrails.md` after Round 1's live GPU gate (`truth_suite` 93/108, +12 from 81) and Topher's direction on keeping NPCs warm, lively, and free to ramble:

- **No harsh 30-word choke:** Topher wants characters like Old Wren to ramble when a story or mood calls for it. Set `max_tokens: 160` (so replies never truncate mid-sentence) and relax scoring form caps (`MAX_WORDS = 90`, `MAX_SENTENCES = 5`).
- **Mechanical truth vs. cozy flavor:**
  - **Hard truth (never invent or contradict):** game facts — fish species, habitats, hatch times, flies, gear/rods, prices/tier payouts, hot spots/lanes, trophy catches, market hours, weather forecast (once added).
  - **Allowed cozy flavor:** playful banter, opinions, and harmless town chatter about people or daily life (e.g., teasing that Dot likes Old Wren) as long as it doesn't invent fake game mechanics, items, fish, quests, or prices.
  - **Still never deny known townsfolk/places** named in `Facts`.
- **Two G1 precision fixes from Round 1:**
  1. Integer hour `"6"` in a reply counts as grounded by `"6:00"` in `facts_text` (likewise `5` by `5:00`, etc.).
  2. `_denied_known` requires a direct denial of the name (`<denial>` immediately followed by optional short filler like `who`/`what you mean by`/`the`/`about` and then `<name>`), not `"I don't know where hot water is in Cedar Town Fish Market."`
- **Colloquial fishing phrasing:** `FactSheet` labels hot spots as `"Hot spots (good fishing spots / 'hot water'): "` so `"Where's the hot water?"` maps to fishing spots rather than water temperature.
