# Sub-4B NPC models — research digest

Source: "Sub-4B Local LLMs for Tenkara Morning NPCs - Deep Research" (Gemini daily job,
2026-12-16) · https://docs.google.com/document/d/1nuP8pzmAvP783Cq8Ne0gY6-OiBjOxd2DO5sIZyFKgog/edit
Read `DESIGN.md` and `npc-voice.md` first. Benchmark numbers are vendor/secondary claims until our
own gauntlet scores them (`tools/gauntlet-npc.py`, truth suite `tests/npc/truth_suite.json`).

## Findings about Raon-1 Nano (current model)

- KRAFTON's model card: Raon-1 Nano **is designed for thinking mode; disabling it is not
  recommended** (recommended temp 0.1, presence_penalty 1.5, thinking on). We run thinking **off**.
- Raon needs **KRAFTON's llama.cpp fork** (or community forks), not upstream llama.cpp — a shipping
  maintenance cost across Windows/SteamOS/macOS.

## Topher 2026-12-16

- **Try Raon with thinking ON** (latency vs truth vs liveliness).
- **The fork is "no bueno"** for shipping; if Raon still wins, cross that bridge then.
- **Gauntlet IBM Granite 4.2 3B and Qwen3.5-2B** (both Apache 2.0, upstream llama.cpp).
- **Unscripted player questions are wanted. NPCs must feel alive:** tell a story about their week,
  gossip about other townsfolk — while staying truthful about the world. The conversation UI also
  needs work (separate pass).

## Candidates (claims to verify)

| model | why | claims |
|---|---|---|
| IBM Granite 4.2 3B (Aug 2026) | first-class non-thinking mode, dense, upstream llama.cpp | Q4_K_M 2.24 GB, IFBench 74.3 |
| Qwen3.5-2B (Feb 2026) | non-thinking by default, light (Steam Deck / CPU tier) | ~1.3 GB Q4_K_M, IFEval 61 non-think |
| Nemotron 3 Nano 4B (Mar 2026) | card targets game NPCs | 2.84 GB, NVIDIA licence (not Apache) — not chosen |
| LFM3-1.7B | fastest CPU | already rejected 2026-12-15 (licence revenue cap, thinking leaks) |

## Other ideas

- **Hybrid routing:** answer the suggested-question chips from deterministic FactSheet templates
  (100 % true, instant), keep the model for typed questions. Tension with "feel alive": templates are
  flat — a middle path is templates for the fact, model for the flavour line. Not decided.
- Shipping: default to offline replies, the model as an opt-in download sized by hardware tier.
  (Steam-time decision.)
- Academic caveat: 3B-class models flatten persona at low temperature; liveliness needs personal
  material in the prompt (stories, relationships), not just a bigger model.

## Our trial, 2026-12-18 (orchestrator, overnight)

All Q4_K_M, KRAFTON llama.cpp fork build already on Tomato (`~/npc/llama.cpp`), RX 6700 XT, ctx 4096,
temp 0.1, the game's own fact sheets from `crew/overnight-1216/integration` (Circumference Pond text).
Script: scratchpad `npctrial.sh`; tools `tools/gauntlet-npc.py`, `tests/npc/*.json`.

| config | heldout | game_gauntlet | truth_suite (108) | gauntlet-20 | first sentence |
|---|---|---|---|---|---|
| Raon-1 Nano, thinking OFF (current) | 10/10 | 7/8 | **99** | 20/20 | 0.17-0.22 s |
| Raon-1 Nano, thinking ON (temp 0.1, presence 1.5, 1024 max) | 10/10 | 7/8 | 95 | 19/20 | 0.32 s; 1.07 s on truth, 4 empty after ~9 s |
| Granite 4.2 3B, thinking OFF | 10/10 | 6/8 | 76 | 17/20 | 0.13-0.16 s |
| Qwen3.5-2B, thinking OFF | 10/10 | 5/8 | 81 | 16/20 | 0.23-0.27 s |

- Granite 4.2 **thinks by default** (the dossier's "non-thinking mode" needs `--reasoning off`);
  without it every reply was empty (all tokens in reasoning_content).
- Raon thinking ON is not better on truth and is 5x slower on the truth suite; some replies time out
  empty. Model-card advice does not pay off for one-to-two-sentence NPC lines.
- Granite/Qwen3.5 failures are mostly FORM (too long, > 3 sentences) and wrong "I don't know"s,
  not invention; prompt tuning could close some of that gap. Raon follows the length rule best.
- Suite quirk: the truth suite still asks "What lives in Mirror Pond?" (the shelved area); echoing
  the name is scored as forbidden for every model. Fix the question list, not the scoring.
- Liveliness (open questions) scored separately: see below when run.

### Liveliness (2026-12-18), `tools/liveliness-npc.py`, 36 open questions from the game's real prompts

| config | alive | truth (name check) | form | first sentence |
|---|---|---|---|---|
| Raon thinking OFF | 28% | 100% | 100% | 0.17 s |
| Raon thinking ON | 42% | 100% | 100% | 0.35 s |
| Granite 4.2 3B OFF | 25% | 100% | 86% | 0.11 s |
| Qwen3.5-2B OFF | 42% | 100% | 94% | 0.22 s |

Orchestrator read of every reply (reports in the scratchpad `lively-*.md`, not kept):
- Raon: in voice, true, terse ("Forty autumns on it, and the water is holding steady"); declines
  gossip; "I don't know anything about Dot" (Dot is a townsperson, the sheet has no relationships).
- Qwen3.5-2B: the only one that tells stories, but it invents CLAIMS the name check cannot see
  (Old Wren "never been" to Hana's market; trophy window "five to eight" vs "only in the morning";
  "Hana sells her catch") and runs long (cut off mid-sentence).
- Granite: mostly "I don't know."
- **Verdict: keep Raon-1 Nano, thinking OFF.** No candidate is both truthful and lively. The
  bottleneck is MATERIAL: the fact sheets have no week events, opinions of other townsfolk, or
  stories, so a truthful model has nothing alive to say. Next lever is content (per-NPC "life"
  facts: this week's small events, a view of each other NPC, one or two stories, season-keyed),
  then re-run this suite. A claim-level truth check (not just names) is needed before any livelier
  model can be trusted.

## Topher's blind judging, 2026-12-18 afternoon

Live side-by-side page (scratchpad harness, not kept): the same question went to all four models in a
random order, and the answers came back in shuffled columns A-D. Topher scored each one 1-5 and picked a
best, then the page revealed the models. The prompts and sampling were the game's own, with fact sheets
rebuilt from `crew/overnight-1216/integration` (Circumference Pond, weather line). 14 rounds: 13 with Dot
(spring), 1 with Old Wren. Raw votes are in `tenkara-reference/npc-judging/2026-12-18/votes.jsonl`.

| model | avg score | picked best | median s | > 45 words |
|---|---|---|---|---|
| **Qwen3.5-2B** | **4.00** | **9 / 14** | 0.40 | 4 / 14 |
| Raon-1 Nano thinking ON | 3.14 | 2 | 0.46 | 0 |
| Raon-1 Nano thinking OFF (current) | 3.14 | 1 | 0.24 | 0 |
| Granite 4.2 3B | 2.36 | 2 | 0.12 | 1 |

Orchestrator read of the replies:
- **Qwen3.5-2B won on liveliness.** It never answers a flat "I don't know"; it turns a dead end into
  something it does know, e.g. Tokyo → "the Golden Pond Koi trophy hasn't been caught yet!" Facts I
  checked were right (Keiryu Master Rod 200 coins; Old Cedar Char autumn 5:00-8:00).
  **What it invented:** tomorrow's weather ("stay clear all day, just like today"; the sheet only has today,
  and Topher scored that 5), "never lost a single sale", and "I don't know what you mean by Hana" while its
  own sheet names Hana's market. It also runs long: 4 of 14 replies were over 45 words.
- Raon thinking ON and OFF read almost the same: short, true and flat. Raon ON once said "I can't do that,
  Dot!" (it called the player by the NPC's own name).
- Granite answered "I don't know." to almost everything open-ended.
- Small sample (one NPC, mostly one season). It agrees with the scripted liveliness run (Qwen3.5 42% alive,
  the only one that tells stories) and the truth run (Qwen3.5 81/108 vs Raon 99/108).
- Practical upside: Qwen3.5-2B is Apache 2.0 and runs on upstream llama.cpp (no KRAFTON fork), and at 1.3 GB
  it is the smallest of the three.
