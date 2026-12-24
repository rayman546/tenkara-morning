# zone-perf-audit — real per-zone GPU ms / draw calls / prims (perf-probe, 2026-12-24, rev 2)

`tools/perf-probe` (script `tools/perf_probe.gd`) loads each area scene in the real windowed
Forward+ renderer at 2560x1440 (RX 6700 XT, Ryzen 5 3600, Tomato), clock frozen at 08:00
(`Clock.hour = 8.0`, `Clock.paused`), weather forced `clear` (`Weather.set_override`), vsync
off. Per zone: **60 warm-up frames** (cold-start exclusion: shader compiles + GPU clock ramp,
default `PERF_WARMUP=60`), then 30 sampled frames (`PERF_SAMPLES=30`). Reported per zone:
frame ms avg/p95 (wall time of a full frame — CPU process + draw + `RenderingServer.force_sync()`
GPU drain; Godot 4 has no native GPU timer, so this forced-sync frame period is the honest
CPU+GPU cost), `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` avg/max, `RENDER_TOTAL_PRIMITIVES_IN_FRAME`
avg/max (incl. shadow cascades), `RENDER_TOTAL_OBJECTS_IN_FRAME` avg/max, shadowed sun and
shadowed local light counts (separate), and unique scene triangles summed over visible
`MeshInstance3D` / `MultiMeshInstance3D` (MultiMesh honors `visible_instance_count`), grouped by
node-name category. Visibility = `Node3D.is_visible_in_tree()` plus a `GeometryInstance3D.visible`
ancestor walk (rev 2 fix: hidden parents are no longer counted). Timeout knob: `PERF_TIMEOUT_S`
(honored by both wrapper and script; default 420 s).

Gates (DESIGN.md "Budgets"): hard GPU <= 12 ms p95, <= 450 draw calls, 1 shadowed sun + <= 2
shadowed local lights; soft unique tris <= 1,000,000, rendered prims <= 3,000,000.

**Per-category attribution caveat (read first):** `RENDER_TOTAL_*` are global per-frame engine
counters (post-culling, no per-instance/per-category breakdown API in Godot 4), so exact
per-category draw-call / rendered-primitive attribution is **unavailable**. The tables below are
**scene-geometry attribution** — what the scene holds, pre-culling: unique tris per category and
a draw-call proxy of visible mesh surfaces (one `MeshInstance3D` contributes its surface count,
one `MultiMeshInstance3D` its multimesh surface count). They are the best defensible attribution
and are labelled as such everywhere; they are not exact engine attribution.

## Every pass, every run (8 logged passes; logs in `.crew-scratch/perf-pass1..8.log`, scratch)

Passes 1–3 used the pre-review methodology (warm-up 10, old visibility rule — tris slightly
higher, see rev-1 note below); passes 4–8 the revised one (warm-up 60, `is_visible_in_tree`).
Frame ms p95 per zone per pass; **bold** = exceeds the 12 ms hard gate:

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

**Gate breach on record:** pass 1, terraced_pool, p95 95.67 ms (avg 13.31) — the probe printed
`GATE terraced_pool: HARD ms p95 > 12`. It is recorded here, not excluded. Cause not proven by
the logs (cold GPU clocks / lazy shader compiles at process start are consistent with it; the
revised 60-frame warm-up did not reproduce it in passes 4–8, max p95 there 9.81 ms). Two further
spikes were seen in exploratory runs **before** the logging convention existed and have **no log
file** (unverified, not counted as passes): town avg 13.96 / p95 8.62, and cascade_steps p95
87.36 in one warm-up-10 pass.

Under the revised methodology (passes 4–8): no run of any zone exceeded any gate. Max p95 across
those 30 zone-runs: 9.81 ms (terraced_pool, pass 6) < 12 ms.

## Structural results (representative: pass 8; ranges across passes 1–8)

Draw calls / prims / objects are NOT bit-identical across passes — dynamic content (fish shadows,
NPCs, water) makes them vary frame-to-frame; pass 7 even sampled a low-prims frame for
reed_marsh (avg 1,975,963, max 1,990,102). Ranges: draw calls 111–239 (max zone terraced_pool);
rendered prims terraced 2,157,036–2,157,876, reed 1,975,963–1,990,112, cascade 1,172,363–
1,189,021, stream2 202,602, circumference_pond 599,529, town 886,352; objects terraced
4,859–4,860, reed 3,624–3,673, cascade 1,207–1,222, stream2 314, circumference_pond 265, town
202. Shadowed lights: 1 sun + 0 local in every zone of every pass.

| zone (pass 8) | frame ms avg | frame ms p95 | draw calls avg/max | rendered prims avg/max | objects avg/max | shadow sun/local | unique tris |
|---|---:|---:|---:|---:|---:|---:|---:|
| terraced_pool | 1.83 | 2.08 | 239/239 | 2,157,876/2,157,876 | 4,860/4,860 | 1/0 | 660,192 |
| reed_marsh | 1.94 | 2.09 | 222/222 | 1,990,112/1,990,112 | 3,673/3,673 | 1/0 | 573,140 |
| cascade_steps | 1.53 | 1.62 | 197/197 | 1,172,363/1,172,363 | 1,207/1,207 | 1/0 | 303,643 |
| stream2 | 1.38 | 1.42 | 180/180 | 202,602/202,602 | 314/314 | 1/0 | 56,708 |
| circumference_pond | 1.32 | 1.67 | 111/111 | 599,529/599,529 | 265/265 | 1/0 | 149,259 |
| town | 0.92 | 1.28 | 151/151 | 886,352/886,352 | 202/202 | 1/0 | 528,586 |

Unique tris by category (scene-geometry attribution, pass 8):

| zone | terrain | rock | trees | flora | props | water | other |
|---|---:|---:|---:|---:|---:|---:|---:|
| terraced_pool | 102,527 | 4,368 | 99,008 | 290,643 | 134,706 | 12 | 28,928 |
| reed_marsh | 194,209 | 672 | 75,712 | 243,933 | 57,474 | 1,140 | 0 |
| cascade_steps | 129,716 | 672 | 58,240 | 40,461 | 42,498 | 1,080 | 30,976 |
| stream2 | 2,492 | 336 | 11,648 | 2,034 | 30,588 | 1,162 | 8,448 |
| circumference_pond | 0 | 0 | 0 | 2,352 | 51,769 | 95,138 | 0 |
| town | 118,078 | 0 | 0 | 1,960 | 408,536 | 12 | 0 |

Top 3 categories — draw-call proxy (visible mesh surfaces) and unique tris; both are
scene-geometry attribution, see caveat above (pass 8):

| zone | top 3 draw-call proxy | top 3 unique tris |
|---|---|---|
| terraced_pool | flora 1,298; trees 204; terrain 121 | flora 290,643; props 134,706; terrain 102,527 |
| reed_marsh | flora 1,101; trees 156; terrain 127 | flora 243,933; terrain 194,209; trees 75,712 |
| cascade_steps | flora 191; trees 120; terrain 103 | terrain 129,716; trees 58,240; props 42,498 |
| stream2 | trees 24; props 20; flora 9 | props 30,588; trees 11,648; other 8,448 |
| circumference_pond | props 20; flora 18; water 8 | water 95,138; props 51,769; flora 2,352 |
| town | props 140; flora 15; terrain 7 | props 408,536; terrain 118,078; flora 1,960 |

## Gate flags

- **12 ms hard gate:** breached once on record — pass 1 terraced_pool p95 95.67 ms (above, with
  the probe's own GATE line). Passes 2–8: max p95 9.81 ms, no breach. The claim "no zone exceeds
  the 12 ms gate" holds only for the revised methodology (passes 4–8) and is not made about
  pass 1, which is flagged as a breach.
- **450 draw calls:** max observed 239 (terraced_pool, pass 7) — no breach in any pass.
- **Shadowed lights:** every zone runs 1 shadowed sun + 0 shadowed local lights in all passes —
  within "1 shadowed sun + <= 2 local shadowed"; the probe now checks sun/local separately.
- **Soft guides:** max unique tris 660,192 (terraced_pool) < 1,000,000; max rendered prims
  2,157,876 (terraced_pool, pass 7) < 3,000,000 — no breach in any pass.

## Method notes / caveats

- Frame ms is CPU+GPU serial cost with a forced GPU drain each frame (unbounded fps, vsync off);
  it is an upper bound on GPU-bound time and includes CPU submission. On this shared box it
  swings with system load: across the 8 logged passes, zone p95 ranged 0.90–9.81 ms excluding the
  two logged/unlogged spikes above.
- Rev 1 → rev 2: the visibility fix lowered town unique tris 536,908 → 528,586 (hidden nodes no
  longer counted; town "other" 8,320 → 0) and terraced_pool 660,194 → 660,192; passes 1–3 carry
  the old numbers. Rev 2 also added prims_max/objects_max, the sun/local shadow split,
  `MultiMesh.visible_instance_count`, surface-count MultiMesh draw proxy, and `PERF_TIMEOUT_S`
  in the wrapper.
- `RENDER_TOTAL_PRIMITIVES_IN_FRAME` includes shadow-cascade re-renders, which is why it is ~3.3x
  the unique tris in terraced_pool (2,157,876 vs 660,192).
- Categories come from node names (`Water*`, `Terrain`/`Bank`/`FarBank`, `Boulder_*`/`Stone_*`,
  `Tree_*`, `LilyPad_*`/reeds/flowers, `Prop_*`/`SignPost_*`/`Bridge_*`/`Lot_*`, ...); unnamed
  primitives under the area root land in "other" unless an ancestor matches.
- Reproduce: `tools/perf-probe` (all six zones); env knobs `PERF_WARMUP` (60), `PERF_SAMPLES`
  (30), `PERF_TIMEOUT_S` (420). Pass logs: `.crew-scratch/perf-pass1..8.log` (scratch, not
  committed; regenerate with the tool).