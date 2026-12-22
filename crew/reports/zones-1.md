# Crew report: zones-1

Run 2026-12-22T12:49:10.940 to 2026-12-22T14:27:59.072 (1h38). merged 7.
Tokens (in/out) by worker: msi 38,254/22,222, tomato 186,352/94,377.

## Jobs

- **dressing-spec-test** merged | msi | attempts 1 | 6m | review skipped | tools/tests/test_place_dressing.py
- **dressing-spec-impl** merged | tomato | attempts 1 | 4m | review skipped | tools/terraced_pool/place_dressing.py, tools/tests/test_place_dressing.py
- **cascade_steps-test** merged | msi | attempts 1 | 13m | review skipped | tests/test_cascade_steps.gd
- **cascade_steps-dress** merged | tomato | attempts 1 | 3m | review skipped | data/areas/cascade_steps.json, tools/terraced_pool/data/cascade_steps_dressing.json, tools/terraced_pool/zones/cascade_steps_spec.json
- **reed_marsh-test** merged | tomato | attempts 1 | 3m | review skipped | tests/test_reed_marsh.gd
- **reed_marsh-dress** merged | tomato | attempts 1 | 5m | review skipped | data/areas/reed_marsh.json, tools/terraced_pool/data/reed_marsh_dressing.json, tools/terraced_pool/zones/reed_marsh_spec.json
- **reed_marsh-tune** merged | tomato | attempts 1 | 13m | review skipped | data/areas/reed_marsh.json

## Timeline

```
       │12:49                                      13:38                                      14:27
msi    │▓▓▓▓▓▓·▒▒▒▒▒▒▒▒▒▒▒▒▒·······································································│
tomato │·············▓▓▓▒▒▒▒▒▓▓▓▒▒▒▒▒··················································▓▓▓▓▓▓▓▓▓▓▓▓│
busy msi 20%  busy tomato 31%
```

## Needs orchestrator

- nothing
