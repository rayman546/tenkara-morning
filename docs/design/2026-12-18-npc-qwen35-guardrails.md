# NPC model switch to Qwen3.5-2B: guard rails (approved by Topher 2026-12-18)

**Decision (Topher, 2026-12-18, after blind judging, `research/npc-models.md`):** the NPC model is now
**Qwen3.5-2B Q4_K_M** (`tools/npc-model.env`, orchestrator change). Raon-1 Nano stays on disk as the
fallback (`~/npc/models/raon-1-nano-Q4_K_M.gguf`); switching back is a one-line edit of `NPC_MODEL`.

Why: Topher picked it best in 9 of 14 blind rounds (avg 4.0 vs Raon 3.14). It is Apache 2.0, runs on
upstream llama.cpp (no KRAFTON fork) and is the smallest file (1.3 GB). It costs truth: truth suite 81/108
vs Raon 99/108; gauntlet-20 17/20. Known failures: it invents claims that are not on the sheet (tomorrow's
weather, "never lost a single sale"), it denies people who are on its sheet ("I don't know what you mean
by Hana") and it runs long (4 of 14 replies over 45 words).

## Guard rails (crew work, test first, in this order)

### G1. Claim-level truth check (tooling)
The current checks only catch invented NAMES. Add claim checks to the NPC scoring tools
(`tools/gauntlet-npc.py` truth path and `tools/liveliness-npc.py`, the latter on
`crew/npc-trials/integration`; merging that branch needs Topher's OK first):
- **Numbers:** every number in a reply (prices, cm, hours like 5:00, tiers) must appear in the sheet.
- **Future:** "tomorrow", "next week" and similar fail unless the sheet has a line for that time.
  (When the forecast lands in G3, the sheet has a "tomorrow" line and this passes on its own.)
- **Denied townsfolk:** a reply that says it doesn't know a person or place named on the sheet fails.
- Unit tests over fixed reply strings (no model needed) come first as an `expect_red` job.

### G2. Prompt and length for Qwen3.5 (game code)
`FactSheet.format_system_prompt` (`game/scripts/npc/factsheet.gd`) and the request in
`game/scripts/npc/npc_client.gd`. Make it hold the 1-2 sentence / about 35 word form and stop inventing,
without killing its liveliness. Ideas to try: an explicit word cap, "only say things the facts state; you
may chat about them warmly", and a lower `max_tokens`. Keep the game's real prompt and the test prompts
the same text (the tools copy the game's prompt; check they still do).
**Gate (live, on the GPU, run by the orchestrator):** truth suite >= 95/108, gauntlet-20 >= 18/20,
liveliness "alive" not below the 42% from the trial, every reply <= 45 words. If two prompt rounds can't
reach the gate, report to Topher (the fallback is Raon) instead of a third round.

### G3. NPC life content (needs Topher; already approved, high priority)
Week events, each NPC's opinion of the others, a story or two each (keyed by season), and the forecast:
every NPC knows **today's and tomorrow's** weather, each from an in-character source (the morning radio,
"Hana told me"). Draft it with Topher first: the facts are content he owns. Then build it as sheet data
plus a FactSheet change, and rerun G1 and G2's gate.
