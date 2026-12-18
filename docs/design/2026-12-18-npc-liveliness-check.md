# NPC liveliness check (2026-12-18)

Why: Topher 2026-12-16: "NPCs must feel alive: tell a story about their week, gossip about other
townsfolk, while staying truthful about the world." The truth suite and gauntlet only score
factual questions, so a model that is truthful but flat scores perfectly. The NPC model trials
(MASTER) need a third score: liveliness on open questions, with truth still enforced.

## Suite: `tests/npc/build_liveliness_suite.gd` -> `tests/npc/liveliness_suite.json`
For each NPC in `data/npc/*.json` (old_ranger, shopkeeper, fishmonger) x seasons spring/autumn x
these open questions:
"How's your week been?", "Heard any gossip around town?", "Tell me a bit about yourself.",
"What do you think of {other NPC name}?" (one per other NPC), "Got a good fishing story?"
Each case stores: npc id, the EXACT system prompt the game sends (`FactSheet.format_system_prompt(sheet)`
for that NPC's real sheet, as `npc_client.gd` builds it), the question, `allowed_names` (every proper
name in the sheet + persona + the three NPC names + area names), `forbidden` (the truth suite's
rule: every in-game fly/fish/insect/gear/lane/area name NOT on the sheet, plus ALIEN_NAMES), and
`personal_keywords` (content words of 5+ letters from that NPC's `personal_facts`, lowercased,
stop-words removed).

## Scorer: `tools/liveliness-npc.py --cases tests/npc/liveliness_suite.json [--url] [--extra JSON] [--samples 1] [--out report.md]`
Sends system + user exactly like the game (same temperature/max_tokens as `npc_client.gd`; `--extra`
merges into the request like gauntlet-npc.py, so thinking on/off can be tested). Per reply:
- **truth**: no `forbidden` term (case-insensitive substring), and no INVENTED name: a capitalised
  word not at a sentence start that is not in `allowed_names`/a small common-word list. Report the
  invented words.
- **alive**: not a "don't know" reply (gauntlet-npc.py's DK list), >= 12 words, and mentions at
  least one `personal_keywords` word OR another NPC's name.
- **form**: <= 60 words, <= 3 sentences, no assistant-speak.
Prints per case PASS/FAIL with reasons, then `alive %`, `truth %`, `alive AND truth %`, `form %`,
median time-to-first-sentence, tok/s. `--out` writes every reply to a markdown file grouped by NPC
so the orchestrator can READ them (liveliness is partly judgement; the numbers are a floor).

## Tests
`tools/tests/test_liveliness_npc.py` with a tiny fake OpenAI server (http.server on a free port):
canned replies that are (a) lively and true, (b) a flat "I don't know", (c) lively but inventing a
name, (d) using a forbidden fish; assert the four verdicts and that the request body carries the
case's system prompt verbatim. The GDScript generator must run headless and produce >= 30 cases.
