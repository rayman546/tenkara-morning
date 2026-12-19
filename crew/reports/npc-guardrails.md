# Crew report: npc-guardrails

Run 2026-12-18T19:57:46.202 to 2026-12-18T20:34:47.205 (37m). merged 5.
Tokens (in/out) by worker: tomato 346,770/62,242.

## Jobs

- **ph-cutaway-tweak** merged | tomato | attempts 1 | 0m | review APPROVE | data/areas/player_house.json
- **g1-claim-tests** merged | tomato | attempts 1 | 3m | review APPROVE | tools/tests/test_npc_claim_checks.py
- **g1-claim-impl** merged | tomato | attempts 1 | 4m | review CHANGES | tools/gauntlet-npc.py, tools/liveliness-npc.py, tools/npc_claims.py
- **g2-prompt-tests** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_npc_qwen35_prompt.gd
- **g2-prompt-impl** merged | tomato | attempts 1 | 5m | review APPROVE | game/scripts/npc/factsheet.gd, game/scripts/npc/npc_client.gd, tests/npc/liveliness_suite.json, tests/test_town_fish_market.gd, tools/gauntlet-npc.py, tools/liveliness-npc.py, tools/tests/test_liveliness_npc.py

## Needs orchestrator

- nothing
