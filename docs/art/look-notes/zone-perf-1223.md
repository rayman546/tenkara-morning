# Zone perf probe — 2026-12-23 (zone-perf-1223)

How heavy are the new zones? Measured with the real renderer via `tools/gshot`
(1280×720, `GSHOT_FAST=1` = fixed 60 fps uncapped), at 08:00 (`Clock` paused,
`hour` 8.0) in **clear** and **rain** (`Weather.set_override` + `blend` 1.0,
verified via `Weather.current_id()`), at the area spawn in the walking view,
plus reed_marsh in the fishing view (`set_view_override("fishing")`).

Each window: 51 samples of `Game.debug_fps()` (`Time.get_ticks_msec()` +
`Engine.get_process_frames()`) over ~0.1 s intervals ≈ 5 s, then
`<Area>.perf_summary()` for draw calls / primitives. "Worst" is the worst
100 ms-window mean (the finest per-frame resolution the scenario evaluator
can reach), not a single-frame spike.

> **Pessimistic:** the crew's language model (npc-serve / Qwen4) is running on
> this GPU right now, so every number below includes GPU sharing. Real idle-GPU
> frame times should be better; treat these as upper bounds.

## Results

| zone | condition | mean ms | worst 100 ms mean | draw calls | primitives |
|---|---|---:|---:|---:|---:|
| town | 08:00 clear, walk | 13.83 | 14.00 | 152 | 882,698 |
| town | 08:00 rain, walk | 13.85 | 14.00 | 152 | 882,698 |
| stream2 | 08:00 clear, walk | 8.30 | 8.43 | 180 | 191,922 |
| stream2 | 08:00 rain, walk | 8.28 | 8.43 | 179 | 191,082 |
| circumference_pond | 08:00 clear, walk | 9.67 | 9.86 | 113 | 591,369 |
| circumference_pond | 08:00 rain, walk | 9.65 | 9.86 | 112 | 590,529 |
| terraced_pool | 08:00 clear, walk | 13.99 | 14.14 | 221 | **3,507,056** |
| terraced_pool | 08:00 rain, walk | 13.96 | 14.14 | 220 | **3,506,216** |
| cascade_steps | 08:00 clear, walk | 12.37 | 12.57 | 203 | **2,761,408** |
| cascade_steps | 08:00 rain, walk | 12.34 | 12.57 | 202 | **2,760,568** |
| reed_marsh | 08:00 clear, walk | 13.92 | 14.14 | 223 | **3,324,026** |
| reed_marsh | 08:00 rain, walk | 13.86 | 14.00 | 221 | **3,323,176** |
| reed_marsh | 08:00 clear, fishing | 12.59 | 12.71 | 215 | **3,344,898** |
| reed_marsh | 08:00 rain, fishing | 12.49 | 12.57 | 214 | **3,344,058** |

## Flags (> 1,000,000 primitives or > 16.6 ms)

- **Primitives over 1 M:** terraced_pool (3.51 M), cascade_steps (2.76 M),
  reed_marsh (3.32–3.34 M). Town (0.88 M) and circumference_pond (0.59 M) are
  under; stream2 (0.19 M) is the lightest.
- **Frame time:** nothing over 16.6 ms — worst window mean is 14.14 ms
  (terraced_pool / reed_marsh walking), mean 8.3–14.0 ms everywhere. All
  windows hold ≥ 60 fps at spawn on this shared GPU.
- Rain costs ~nothing vs clear (≤ 0.03 ms, ≤ 1 draw call / ~1 k primitives
  difference) — the weather FX layer is cheap at these zones.
- reed_marsh fishing view is slightly cheaper than its walking view
  (12.5–12.6 ms vs 13.9 ms) despite ~20 k more primitives.

## Method notes / caveats

- Spawn = the area's default spawn point; nothing teleported, no input.
- Draw calls / primitives are `Performance.RENDER_TOTAL_*_IN_FRAME` via
  `area_base.gd perf_summary()` (last completed frame at sampling end).
- 08:00 was forced by pausing the clock; seasons were left at default.
- Numbers are wall-clock frame cost under GPU sharing (see pessimism note);
  they say "headroom is fine even shared", not "this machine's true fps".