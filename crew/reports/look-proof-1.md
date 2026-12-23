# Crew report: look-proof-1

Run 2026-12-22T00:04:49.818 to 2026-12-22T01:54:06.487 (1h49). merged 15.
Tokens (in/out) by worker: msi 74,670/30,798, tomato 290,127/270,453.

## Jobs

- **texel-check-test** merged | msi | attempts 1 | 9m | review skipped | tools/tests/test_texel_check.py
- **texel-check-impl** merged | tomato | attempts 1 | 2m | review skipped | tools/texel-check, tools/texel_check.py
- **tiles-test** merged | tomato | attempts 1 | 2m | review skipped | tools/tests/test_make_tiles.py
- **tiles-impl** merged | tomato | attempts 1 | 12m | review skipped | tools/terraced_pool/make_tiles.py
- **zone-walk-test** merged | msi | attempts 1 | 10m | review skipped | tests/test_terraced_pool.gd
- **zone-walk-impl** merged | tomato | attempts 1 | 8m | review skipped | data/areas/terraced_pool.json, tests/test_terraced_pool.gd
- **dressing-test** merged | tomato | attempts 1 | 2m | review skipped | tools/tests/test_place_dressing.py
- **dressing-impl** merged | tomato | attempts 1 | 4m | review skipped | data/areas/terraced_pool.json, data/areas/terraced_pool_dressing.json, tools/terraced_pool/place_dressing.py, tools/tests/test_place_dressing.py
- **look-test** merged | msi | attempts 1 | 5m | review skipped | tests/test_terraced_pool_look.gd
- **look-impl** merged | tomato | attempts 1 | 2m | review skipped | data/areas/terraced_pool.json
- **look-tune** merged | tomato | attempts 1 | 14m | review skipped | data/areas/terraced_pool.json, tests/scenarios/terraced_pool_0800.json, tests/scenarios/terraced_pool_1700.json
- **fieldstone-test** merged | msi | attempts 1 | 3m | review skipped | tools/tests/test_make_tiles.py
- **fieldstone-impl** merged | tomato | attempts 1 | 9m | review skipped | tools/terraced_pool/make_tiles.py
- **look-1700** merged | tomato | attempts 1 | 4m | review skipped | data/areas/terraced_pool.json
- **look-retune** merged | tomato | attempts 1 | 29m | review skipped | data/areas/terraced_pool.json, tools/terraced_pool/frame_guard.py

## Needs orchestrator

- nothing
