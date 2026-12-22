# Crew report: zones-1

Run 2026-12-22T12:49:10.940 to 2026-12-22T13:20:31.075 (31m). merged 6.
Tokens (in/out) by worker: msi 38,254/22,222, tomato 149,142/75,745.

## Jobs

- **dressing-spec-test** merged | msi | attempts 1 | 6m | review skipped | tools/tests/test_place_dressing.py
- **dressing-spec-impl** merged | tomato | attempts 1 | 4m | review skipped | tools/terraced_pool/place_dressing.py, tools/tests/test_place_dressing.py
- **cascade_steps-test** merged | msi | attempts 1 | 13m | review skipped | tests/test_cascade_steps.gd
- **cascade_steps-dress** merged | tomato | attempts 1 | 3m | review skipped | data/areas/cascade_steps.json, tools/terraced_pool/data/cascade_steps_dressing.json, tools/terraced_pool/zones/cascade_steps_spec.json
- **reed_marsh-test** merged | tomato | attempts 1 | 3m | review skipped | tests/test_reed_marsh.gd
- **reed_marsh-dress** merged | tomato | attempts 1 | 5m | review skipped | data/areas/reed_marsh.json, tools/terraced_pool/data/reed_marsh_dressing.json, tools/terraced_pool/zones/reed_marsh_spec.json

## Timeline

```
       │12:49                                      13:04                                      13:20
msi    │▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓···▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒·····························│
tomato │·········································▓▓▓▓▓▓▓▓▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▓▓▓▓▓▓▓▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒│
busy msi 64%  busy tomato 55%
```

## Needs orchestrator

- nothing
