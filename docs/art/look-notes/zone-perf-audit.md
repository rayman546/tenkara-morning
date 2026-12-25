# zone-perf-audit — per-zone frame period (CPU+GPU sync, ms) / draw calls / prims (perf-probe, 2026-12-24, rev 3)

## Rev 6 — the render target really is 2560x1440 now (true-1440p job): the Rev 1–5 "passes" are void

**The root render target of the old probe was never 2560x1440 on this desktop: it measured
936x501** while Hyprland reported a 2560x1440 window. Rev 1 to Rev 5 did not record their render
size, so every "at 2560x1440" claim in those sections — and their "within all gates" 12 ms
conclusions — are **void**: the numbers were measured at 936x501, not at 2560x1440. The old tables
below are kept as history only.

Fix: `tools/perf_probe.gd` now forces the render target independent of the window before any scene
loads (`root.content_scale_mode = VIEWPORT`, `content_scale_aspect = IGNORE`,
`content_scale_size =` target; target from env `PERF_SIZE` 'WxH', default 2560x1440), reads
`root.get_texture().get_size()` after warm-up and again after sampling, and on mismatch prints an
ERROR line naming both sizes, does not report that zone, and exits non-zero. `render_w`/`render_h`
(measured size) are in PROBE_JSON, `render=WxH` in the PERF line, and a render size column in the
markdown table. SubViewport measurement now uses `render_target_update_mode != UPDATE_DISABLED`
(SubViewport is not a CanvasItem/Node3D and has no `is_visible_in_tree()`).

Three full six-zone runs at the default size (logs `.crew-scratch/rev6-run1..3.log`, scratch).
**Measured render size: 2560x1440 in every zone-run** (verified by the probe itself). GPU ms
avg/p95 per run:

| zone | render | run 1 gpu avg/p95 | run 2 gpu avg/p95 | run 3 gpu avg/p95 | exceeds 12 ms? |
|---|---|---|---|---|---|
| terraced_pool | 2560x1440 | 33.19 / 33.40 | 32.69 / 33.06 | 33.34 / 33.97 | **yes, all 3 runs** |
| reed_marsh | 2560x1440 | 34.06 / 35.35 | 33.93 / 35.03 | 34.56 / 35.49 | **yes, all 3 runs** |
| cascade_steps | 2560x1440 | 31.07 / 32.25 | 30.89 / 31.15 | 30.80 / 31.13 | **yes, all 3 runs** |
| stream2 | 2560x1440 | 25.72 / 26.00 | 25.73 / 26.04 | 25.57 / 25.66 | **yes, all 3 runs** |
| circumference_pond | 2560x1440 | 27.81 / 28.17 | 27.76 / 27.90 | 27.69 / 27.74 | **yes, all 3 runs** |
| town | 2560x1440 | 26.56 / 26.65 | 26.57 / 26.63 | 26.66 / 26.85 | **yes, all 3 runs** |

**All six zones exceed the 12 ms GPU gate in all three runs** (every zone-run printed `GATE <zone>:
HARD gpu_ms_p95 > 12`; p95 range 25.66–35.49 ms). That is the honest result at the real 2560x1440
render target — the game, the gate, the warm-up and the size were NOT tuned to make it pass.

**GPU sharing state:** the language model was loaded on the same GPU with nearly all VRAM in use
during these runs, so a run with the model server stopped is still needed before drawing any
final conclusion about the 12 ms gate.

## Rev 5 — real GPU milliseconds (gpu-timestamps job, 2026-12-24): the 12 ms gate is now judged on GPU ms p95

`tools/perf_probe.gd` now enables `RenderingServer.viewport_set_measure_render_time()` on
`root.get_viewport_rid()` before warm-up and reads
`viewport_get_measured_render_time_gpu()` / `viewport_get_measured_render_time_cpu()` per sample
(read only after warm-up; zeros ignored, since results lag a frame or more; if every GPU sample
were 0 the probe would print an ERROR line and exit non-zero rather than pass on 0). Visible
`SubViewport`s would also be enabled and summed — **the current game scenes contain none**, so
only the root viewport is measured today. The **HARD 12 ms gate (DESIGN.md "Budgets") is judged
on `gpu_ms_p95`**; the old frame-period (CPU+GPU sync) numbers are kept as an informational flag
only. New keys: `gpu_ms_avg`, `gpu_ms_p95`, `cpu_render_ms_avg`, `cpu_render_ms_p95` in
PROBE_JSON, the PERF line and the table. The false "Godot 4 exposes no native GPU timestamps"
claim was removed from both tool files.

Three full six-zone runs (2560x1440, warm-up 60, 30 samples; logs
`.crew-scratch/gpu-audit-run1..3.log`, scratch). GPU ms avg/p95 per run:

| zone | run 1 gpu avg/p95 | run 2 gpu avg/p95 | run 3 gpu avg/p95 | cpu render p95 (r1/r2/r3) | frame period p95 r1/r2/r3 (info) | headroom vs 12 ms (12 − max p95) |
|---|---|---|---|---|---|---:|
| terraced_pool | 8.27 / 8.41 | 8.30 / 8.42 | 8.37 / 8.47 | 1.23 / 1.08 / 1.39 | 8.55 / 8.53 / 8.59 | 3.53 ms |
| reed_marsh | 8.13 / 8.25 | 8.15 / 8.28 | 8.20 / 8.32 | 1.10 / 1.44 / 1.11 | 8.41 / 8.47 / 8.54 | 3.68 ms |
| cascade_steps | 7.81 / 7.92 | 7.81 / 7.93 | 7.83 / 7.94 | 0.64 / 0.54 / 0.64 | 7.97 / 8.00 / 8.10 | 4.06 ms |
| stream2 | 5.66 / 5.78 | 5.68 / 5.83 | 5.69 / 5.87 | 0.40 / 0.40 / 0.52 | 5.86 / 5.84 / 5.91 | 6.13 ms |
| circumference_pond | 7.08 / 7.21 | 7.13 / 7.25 | 7.10 / 7.22 | 0.50 / 0.48 / 0.28 | 7.32 / 7.35 / 7.28 | 4.75 ms |
| town | 10.28 / 10.40 | 10.32 / 10.42 | 10.35 / 10.46 | 0.50 / 0.51 / 0.50 | 10.45 / 10.52 / 10.55 | **1.54 ms** |

Every zone printed `GATE <zone>: within all gates` in all three runs (max p95 10.46 ms < 12 ms;
draw calls max 243 < 450; 1 shadowed sun + 0 local everywhere). **No spikes in these 18
zone-runs** — nothing dropped. **Tightest zone: town** (gpu p95 10.40–10.46 ms, only ~1.54 ms /
~12.8% of the 12 ms gate unused, ~87% used), then terraced_pool and reed_marsh at ~8.4 ms p95
(~3.6 ms headroom). stream2 is the loosest (5.78–5.87 ms p95, ~6.1 ms headroom). CPU render time
is tiny everywhere (<= 1.44 ms p95): at 1440p the frame is GPU-bound, as DESIGN assumes.

**Superseded:** the frame-period (CPU+GPU sync) p95 numbers in the sections below (passes 1–9,
rev-4 verification) are superseded **for the GPU gate** — they measured wall time between
`force_sync()` sample points, not GPU time; keep them as history/informational only. Note the
real GPU ms here run higher than the old frame-period numbers (e.g. town ~10.4 vs 7.2–8.5 ms;
terraced ~8.4 vs ~4.0). **Rev 6 correction:** the frame-period metric does NOT understate GPU
cost — the old probe and the new probe give the same frame period on the same build (terraced_pool
about 8.5 ms avg with both). The cause of the lower morning numbers (passes 1–9 / Rev 1–4) is not
established; Rev 6 shows those runs rendered at 936x501, not 2560x1440.

**GPU sharing state:** the local language-model server (`strata-qwen4swift-256k-vision`, :8083,
VRAM-resident) shares this GPU and was running throughout all three runs; no other inference
load was issued during them (the probe runs were the only GPU work besides this session), i.e.
it was effectively idle apart from its resident VRAM. If town's ~1.5 ms headroom becomes a
problem, re-measure with the model server stopped before concluding anything.

`tools/perf-probe` (script `tools/perf_probe.gd`) loads each area scene in the real windowed
Forward+ renderer at 2560x1440 (RX 6700 XT, Ryzen 5 3600, Tomato), clock frozen at 08:00
(`Clock.hour = 8.0`, `Clock.paused`), weather forced `clear` (`Weather.set_override`), vsync
off. Per zone: **60 warm-up frames — orchestrator-approved** (cold-start exclusion: shader
compiles + GPU clock ramp; default `PERF_WARMUP=60`), then 30 sampled frames (`PERF_SAMPLES=30`).
Reported per zone: **frame period (CPU+GPU sync, ms)** avg/p95 — wall time between consecutive
`RenderingServer.force_sync()` sample points. This is the frame period under a forced command-queue sync (CPU work + sync
wait combined), not pure GPU time. *(Superseded: the old claim that "Godot 4 exposes no native
GPU timestamp query from GDScript" was false — see Rev 5 above; GPU time is now measured with
`viewport_get_measured_render_time_gpu()` and the 12 ms gate is judged on it.)* Also `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` avg/max, `RENDER_TOTAL_PRIMITIVES_IN_FRAME`
avg/max (incl. shadow cascades), `RENDER_TOTAL_OBJECTS_IN_FRAME` avg/max, shadowed sun and
shadowed local light counts (separate; rev 3 fix: checked with `is_visible_in_tree()`, not the
raw `visible` flag), and unique scene triangles summed over visible `MeshInstance3D` /
`MultiMeshInstance3D` (rev 3 fix: `visible_instance_count < 0` is treated as `instance_count`,
never multiplied by the raw -1; zero-visible MultiMeshes are skipped), grouped by node-name
category (rev 3 fix: the ancestor walk stops BEFORE the scene root, so root names like
`ReedMarsh` / `CircumferencePond` no longer categorize their own subtree). Visibility =
`Node3D.is_visible_in_tree()` plus a `GeometryInstance3D.visible` ancestor walk (rev 2 fix:
hidden parents are no longer counted). Timeout knob: `PERF_TIMEOUT_S` (honored by both wrapper
and script; default 420 s).

Gates (DESIGN.md "Budgets"): hard GPU <= 12 ms p95, <= 450 draw calls, 1 shadowed sun + <= 2
shadowed local lights; soft unique tris <= 1,000,000, rendered prims <= 3,000,000.

**Per-category attribution caveat (read first):** `RENDER_TOTAL_*` are global per-frame engine
counters (post-culling, no per-instance/per-category breakdown API in Godot 4), so exact
per-category draw-call / rendered-primitive attribution is **unavailable**. The tables below are
**scene-geometry attribution** — what the scene holds, pre-culling: unique tris per category and
a draw-call proxy of visible mesh surfaces (one `MeshInstance3D` contributes its surface count,
one `MultiMeshInstance3D` its multimesh surface count). They are the best defensible attribution
and are labelled as such everywhere; they are not exact engine attribution.

## Every pass, every run (9 logged passes; logs in `.crew-scratch/perf-pass1..9.log`, scratch)

Passes 1–3 used the pre-review methodology (warm-up 10, old visibility rule — tris slightly
higher, see rev-1 note below); passes 4–8 the revised one (warm-up 60, `is_visible_in_tree`);
pass 9 the rev-3 one (category + MultiMesh + shadow-light fixes, warm-up 60). Frame period
p95 (CPU+GPU sync, ms) per zone per pass; **bold** = exceeds the 12 ms hard gate:

| pass | method | terraced_pool | reed_marsh | cascade_steps | stream2 | circumference_pond | town |
|---|---|---:|---:|---:|---:|---:|---:|
| 1 | warmup 10 | **95.67** (avg 13.31) | 4.07 | 4.13 | 1.58 | 1.54 | 1.14 |
| 2 | warmup 10 | 1.97 | 2.81 | 1.55 | 1.51 | 1.71 | 0.90 |
| 3 | warmup 10 | 1.90 | 5.98 | 6.14 | 2.11 | 2.18 | 0.95 |
| 4 | warmup 60 | 4.04 | 3.74 | 3.63 | 2.52 | 3.76 | 9.20 |
| 5 | warmup 60 | 4.21 | 3.73 | 3.66 | 2.50 | 3.49 | 7.52 |
| 6 | warmup 60 | 9.81 | 4.71 | 4.78 | 3.03 | 3.65 | 7.71 |
| 7 | warmup 60 | 4.10 | 9.34 | 8.82 | 5.79 | 4.28 | 6.66 |
| 8 | warmup 60 | 2.08 | 2.09 | 1.62 | 1.42 | 1.67 | 1.28 |
| 9 | warmup 60 (rev 3) | 4.07 | 3.72 | 3.70 | 2.54 | 3.74 | 8.54 |

**Gate breach on record:** pass 1, terraced_pool, p95 95.67 ms (avg 13.31) — the probe printed
`GATE terraced_pool: HARD ms p95 > 12`. It is recorded here, not excluded. Cause not proven by
the logs (cold GPU clocks / lazy shader compiles at process start are consistent with it; the
revised 60-frame warm-up did not reproduce it in passes 4–8, max p95 there 9.81 ms). Two further
spikes were seen in exploratory runs **before** the logging convention existed and have **no log
file** (unverified, not counted as passes): town avg 13.96 / p95 8.62, and cascade_steps p95
87.36 in one warm-up-10 pass.

Under the revised methodology (passes 4–9): no run of any zone exceeded any gate. Max p95 across
those 36 zone-runs: 9.81 ms (terraced_pool, pass 6) < 12 ms.

## Structural results (representative: pass 9, the rev-3 run; ranges across passes 1–9)

Draw calls / prims / objects are NOT bit-identical across passes — dynamic content (fish shadows,
NPCs, water) makes them vary frame-to-frame; pass 7 even sampled a low-prims frame for
reed_marsh (avg 1,975,963, max 1,990,102). Ranges: draw calls 111–239 (max zone terraced_pool);
rendered prims terraced 2,157,036–2,157,876, reed 1,975,963–1,990,112, cascade 1,172,363–
1,189,021, stream2 202,602, circumference_pond 599,529, town 886,352; objects terraced
4,859–4,860, reed 3,624–3,673, cascade 1,207–1,222, stream2 314, circumference_pond 265, town
202. Shadowed lights: 1 sun + 0 local in every zone of every pass.

| zone (pass 9) | frame period CPU+GPU sync (ms) avg | p95 | draw calls avg/max | rendered prims avg/max | objects avg/max | shadow sun/local | unique tris |
|---|---:|---:|---:|---:|---:|---:|---:|
| terraced_pool | 3.95 | 4.07 | 239/239 | 2,157,876/2,157,876 | 4,860/4,860 | 1/0 | 660,192 |
| reed_marsh | 3.67 | 3.72 | 221/221 | 1,990,102/1,990,102 | 3,672/3,672 | 1/0 | 573,140 |
| cascade_steps | 3.62 | 3.70 | 197/197 | 1,172,363/1,172,363 | 1,207/1,207 | 1/0 | 303,643 |
| stream2 | 2.47 | 2.54 | 180/180 | 202,602/202,602 | 314/314 | 1/0 | 56,708 |
| circumference_pond | 3.42 | 3.74 | 111/111 | 599,529/599,529 | 265/265 | 1/0 | 149,259 |
| town | 8.24 | 8.54 | 151/151 | 886,352/886,352 | 202/202 | 1/0 | 528,586 |

Unique tris by category (scene-geometry attribution, pass 9):

| zone | terrain | rock | trees | flora | props | water | other |
|---|---:|---:|---:|---:|---:|---:|---:|
| terraced_pool | 102,527 | 4,368 | 99,008 | 290,643 | 134,706 | 12 | 28,928 |
| reed_marsh | 194,209 | 672 | 75,712 | 235,355 | 57,474 | 1,140 | 8,578 |
| cascade_steps | 129,716 | 672 | 58,240 | 40,461 | 42,498 | 1,080 | 30,976 |
| stream2 | 2,492 | 336 | 11,648 | 2,034 | 30,588 | 1,162 | 8,448 |
| circumference_pond | 0 | 0 | 0 | 2,352 | 51,769 | 86,690 | 8,448 |
| town | 118,078 | 0 | 0 | 1,960 | 408,536 | 12 | 0 |

Top 3 categories — draw-call proxy (visible mesh surfaces) and unique tris; both are
scene-geometry attribution, see caveat above (pass 9):

| zone | top 3 draw-call proxy | top 3 unique tris |
|---|---|---|
| terraced_pool | flora 1,298; trees 204; terrain 121 | flora 290,643; props 134,706; terrain 102,527 |
| reed_marsh | flora 1,085; trees 156; terrain 127 | flora 235,355; terrain 194,209; trees 75,712 |
| cascade_steps | flora 191; trees 120; terrain 103 | terrain 129,716; trees 58,240; props 42,498 |
| stream2 | trees 24; props 20; flora 9 | props 30,588; trees 11,648; other 8,448 |
| circumference_pond | props 20; flora 18; water 5 | water 86,690; props 51,769; other 8,448 |
| town | props 140; flora 15; terrain 7 | props 408,536; terrain 118,078; flora 1,960 |

## Gate flags

- **12 ms hard gate:** breached once on record — pass 1 terraced_pool p95 95.67 ms (above, with
  the probe's own GATE line). Passes 2–9: max p95 9.81 ms, no breach. The claim "no zone exceeds
  the 12 ms gate" holds only for the revised methodology (passes 4–9) and is not made about
  pass 1, which is flagged as a breach.
- **450 draw calls:** max observed 239 (terraced_pool, pass 7) — no breach in any pass.
- **Shadowed lights:** every zone runs 1 shadowed sun + 0 shadowed local lights in all passes —
  within "1 shadowed sun + <= 2 local shadowed"; the probe now checks sun/local separately.
- **Soft guides:** max unique tris 660,192 (terraced_pool) < 1,000,000; max rendered prims
  2,157,876 (terraced_pool, pass 7) < 3,000,000 — no breach in any pass.

## Method notes / caveats

- Frame period is CPU+GPU serial cost measured between forced `force_sync()` sample points
  (unbounded fps, vsync off); it includes CPU submission and the sync wait. It is NOT a pure
  GPU-time measurement — Godot 4 exposes no native GPU timestamp query from GDScript — and the
  probe no longer claims it "drains the GPU". On this shared box it swings with system load:
  across the 9 logged passes, zone p95 ranged 0.90–9.81 ms excluding the two
  logged/unlogged spikes above.
- Rev 1 → rev 2: the visibility fix lowered town unique tris 536,908 → 528,586 (hidden nodes no
  longer counted; town "other" 8,320 → 0) and terraced_pool 660,194 → 660,192; passes 1–3 carry
  the old numbers. Rev 2 also added prims_max/objects_max, the sun/local shadow split,
  `MultiMesh.visible_instance_count`, surface-count MultiMesh draw proxy, and `PERF_TIMEOUT_S`
  in the wrapper.
- Rev 2 → rev 3 (cloud-review fixes, pass 9): (a) the metric is relabeled "frame period
  (CPU+GPU sync, ms)" and the "GPU drain" claim removed (no native GPU timestamps in Godot 4);
  (b) MultiMesh `visible_instance_count < 0` is now treated as `instance_count` (never multiplied
  by -1) and zero-visible MultiMeshes are skipped in the draw-call proxy (note: current game scenes hold no MultiMeshInstance3D nodes, so this fix was not exercised by pass 9; circumference_pond water proxy 8 → 5 came from stopping the root-category walk before `CircumferencePond`, moving 3 unnamed surfaces to `other`); (c) the category ancestor walk stops before the scene root — the root
  names `ReedMarsh` / `CircumferencePond` previously swallowed their whole subtrees: reed_marsh
  flora 243,933 → 235,355 ("other" 0 → 8,578) and circumference_pond water 95,138 → 86,690
  ("other" 0 → 8,448); per-zone tris totals are unchanged (660,192 / 573,140 / 303,643 /
  56,708 / 149,259 / 528,586); (d) shadow-light counting uses `is_visible_in_tree()` (no
  change in results: 1 sun + 0 local in every zone). Warm-up stays 60 frames, orchestrator-
  approved, to exclude cold GPU clock / shader-compile noise.
- `RENDER_TOTAL_PRIMITIVES_IN_FRAME` includes shadow-cascade re-renders, which is why it is ~3.3x
  the unique tris in terraced_pool (2,157,876 vs 660,192).
- Categories come from node names (`Water*`, `Terrain`/`Bank`/`FarBank`, `Boulder_*`/`Stone_*`,
  `Tree_*`, `LilyPad_*`/reeds/flowers, `Prop_*`/`SignPost_*`/`Bridge_*`/`Lot_*`, ...); unnamed
  primitives under the area root land in "other" unless an ancestor matches.
- Reproduce: `tools/perf-probe` (all six zones); env knobs `PERF_WARMUP` (60, orchestrator-
  approved), `PERF_SAMPLES` (30), `PERF_TIMEOUT_S` (420). Pass logs: `.crew-scratch/perf-pass1..9.log`
  (scratch, not committed; regenerate with the tool).

## Rev 4 verification (batch-drawcalls job, 2026-12-24): all zones within the hard gates — area_base.gd untouched

The batch-drawcalls job re-ran `tools/perf-probe` (revised methodology, warm-up 60 / 30 samples)
before deciding on any batching. Result: **every zone printed `GATE <zone>: within all gates`** —
no zone exceeds the hard gates (draw calls > 450, frame period > 12 ms, or the shadowed-light
budget), so per the job brief `game/scripts/area_base.gd` was **left untouched** (no MultiMesh
batching, no `visibility_range_end` culling added). Before == after; the numbers below are the
verification run itself:

| zone | frame period avg | p95 | draw calls avg/max | prims avg/max | objects avg/max | shadow sun/local | unique tris |
|---|---:|---:|---:|---:|---:|---:|---:|
| terraced_pool | 3.89 | 3.96 | 238/238 | 2,157,036/2,157,036 | 4,859/4,859 | 1/0 | 660,192 |
| reed_marsh | 3.62 | 3.68 | 222/222 | 1,990,112/1,990,112 | 3,673/3,673 | 1/0 | 573,140 |
| cascade_steps | 3.54 | 3.60 | 197/197 | 1,172,363/1,172,363 | 1,207/1,207 | 1/0 | 303,643 |
| stream2 | 2.46 | 2.54 | 180/180 | 202,602/202,602 | 314/314 | 1/0 | 56,708 |
| circumference_pond | 3.55 | 4.13 | 111/111 | 599,529/599,529 | 265/265 | 1/0 | 149,259 |
| town | 7.17 | 7.41 | 151/151 | 886,352/886,352 | 202/202 | 1/0 | 528,586 |

**Exact headroom against the DESIGN.md hard gates:**

- **Draw calls (<= 450):** max observed 238 (terraced_pool) — **212 calls of headroom**, i.e.
  47.1% of the gate still unused (238 calls = 52.9% used); the tightest zone is terraced_pool,
  then reed_marsh at 222 (228 calls / 50.7% headroom).
- **Frame period (<= 12 ms hard):** max avg 7.17 ms and max p95 7.41 ms, both town — **4.83 ms
  avg / 4.59 ms p95 of headroom**, i.e. ~40.3% avg / ~38.3% p95 of the gate still unused (town
  uses ~59.8% avg / ~61.8% p95); tightest zone is town, then terraced_pool at 3.96 ms p95.
- **Shadowed lights (1 shadowed sun + <= 2 shadowed local):** every zone runs **1 shadowed sun +
  0 shadowed local lights** — 2 local lights of headroom in every zone (the probe counts sun and
  local separately; `tests/test_zone_perf_config.gd` now pins this from both the area data and the
  instantiated scenes).
- **Soft guides (not hard blockers):** max unique tris 660,192 (terraced_pool) vs 1,000,000 —
  339,808 tris of headroom; max rendered prims 2,157,036 (terraced_pool) vs 3,000,000 — 842,964
  prims of headroom. Per the 2026-12-24 Topher note, no Octopath detail was stripped and no 1M
  rendered-prim cap was chased.

The one recorded breach (pass 1, terraced_pool p95 95.67 ms, cold-start suspicion) did not
reproduce: this run and passes 4–9 (37 zone-runs under the revised methodology) stay under every
gate. Regression guard added by the same job: `tests/test_zone_perf_config.gd` (fishing-zone light
budget from area data + scenes; terrain glb invariants via `tests/test_terrain_budget.gd`).