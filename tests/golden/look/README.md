# Golden look frames

Reference frames for the old areas (stream, pond, hub). Jobs that touch shared look or scene code must leave
them unchanged (within `tolerance.json`).

**Always render them with `GSHOT_FAST=1`** (fixed 60 fps game time): water and foliage animate on `TIME`, and in
real-time mode the shot lands on a slightly different moment each run (the pond failed 1 run in 5 on unchanged
code, 2026-12-11). With `GSHOT_FAST=1` repeated renders are pixel-identical.

```bash
for a in stream pond hub; do GSHOT_FAST=1 tools/gshot tests/scenarios/look_golden_$a.json shots/golden-check || exit 1; done
tools/frame-diff tests/golden/look shots/golden-check
```

To update a golden on purpose (an intended change), render it the same way and copy it over the old one.
