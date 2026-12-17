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
