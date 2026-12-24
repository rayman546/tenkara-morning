# Edge-transition smoke (Forward+ rendered, windowed gshot) — 2026-12-24

Job: `edge-rendered-smoke`. Headless unit tests cannot catch the Godot 4.7.2 threaded-load
deadlock (#125989) or a frozen Forward+ swap, so this job ran the real windowed renderer via
`tools/gshot` (real-time, 60 fps cap, hidden 1280×720 window) and walked the angler off the
walk-off exit boxes of **circumference_pond ↔ reed_marsh** in both directions, watching the
TransitionManager fade, the spawn, and the camera. No game code or data was touched; the probe
scenario lives in `.crew-scratch/edge-rendered-smoke/scenario.json`.

## Method

- Scenario loads `circumference_pond.tscn` directly, teleports the angler (eval) next to the
  `to_heron_reach` exit box, walks off it with `move_right`, then walks off reed_marsh's
  `to_circumference_pond` box with `move_left`.
- `is_transitioning` / current-scene-name polled every ~50 ms around each press; `_transition_count`,
  `Game.is_traveling`, edge-guard state, `Game.state_summary()` and camera position sampled at both
  arrivals. Frames captured pre-walk, mid-fade (×2 per leg), arrival and settled (×2 per leg).
- Every PNG below was opened with the image reader (one line per frame at the end).

## Results (final run, exit 0, no SCRIPT ERROR, no TIMEOUT)

| Check | circumference_pond → reed_marsh | reed_marsh → circumference_pond | Verdict |
|---|---|---|---|
| Fade swap rendered | scene name flipped mid-window; 02a/02b show reed_marsh under the black overlay | flipped mid-window; 05a/05b show the pond under the overlay | PASS |
| Transition window (polled, ~50 ms resolution) | first `is_transitioning=true` → scene flip at +7 polls (~360 ms ≈ 300 ms fade-out + latency); guard released at +14 polls + 2 shots ≈ 0.73–0.88 s | flip at +5 polls (~260 ms); release at +13 polls + shots ≈ 0.68–0.83 s | PASS, ≈800 ms observed (design 0.3 s out + 1 idle frame + 0.5 s in ≈ 0.82 s) |
| Freeze / deadlock | frames kept advancing 85 → 354 → 639 across both swaps; evals answered every poll; gshot exited 0 | same run | PASS — no freeze, no deadlock, no hang |
| Ping-pong / bounce-back | `_transition_count` 0 → 1 (exactly one accepted fade); after arrival `is_traveling=false`, guard ARMED, no re-trigger over ~1.5 s of later polls; spawn 19.4 m from reed_marsh's return box | count → 2; spawn 5.4 m from the pond's return box, guard ARMED, no re-fire | PASS — no bounce-back |
| Clean spawn | angler at (9.0, −0.37, −3.0): target_spawn (9.0, 0.3, −3.0) with terrain snap; stands wading in marsh shallows (ripples in frames) | angler at (9.0, 0.26, −3.0) on grass under the big tree | PASS |
| Camera settled | two samples 0.8 s apart identical (9.0, 4.627, 8.0); 03 vs 04 framing identical | (9.0, 5.264, 8.0) identical; 06 vs 07 identical | PASS |

## Observations (not failures, flagged for Topher/orchestrator)

- **Exit-time Forward+ RD leak warnings**, reproduced on all three gshot runs of this job:
  `Pages in use exist at exit in PagedAllocator: RenderForwardClustered…`,
  `3 shaders of type SceneForwardClusteredShaderRD were never freed`, and a handful of leaked
  Mesh/Material/Shader/Texture/Instance RIDs at process exit. Exit code was 0 and every frame
  rendered, so this is quit-time cleanup noise (possibly `change_scene_to_file` under Forward+
  at quit), **not** the #125989 freeze/deadlock and not a gameplay freeze. Worth a ticket if it
  ever grows.
- reed_marsh's incoming target_spawn (9.0, −3.0) sits inside the marsh water rect, so arrivals
  wade in shallows (y snapped to −0.37). Data-level choice, unchanged by this job.
- Four PNGs dated 14:26 in `shots/edge-rendered-smoke/` are from an earlier probe run with a
  broken poll eval; the final-run evidence is the nine 14:30 files listed below (`rm` is
  guard-blocked for crew, so the stale ones remain on disk, uncommitted).

## Frames opened (final run; READ every one)

- `shots/edge-rendered-smoke/01_pond_walkoff_start.png` — circumference_pond, dawn rain 05:02, angler on the east bank by the big tree, pond/bridge/signpost visible, HUD intact.
- `02a_fade_dark.png` — reed_marsh under a heavy black fade overlay (mid fade-in): angler silhouette wading, reed islets, dark bank; HUD above the overlay.
- `02b_fade_darker.png` — same reed_marsh frame, overlay slightly lighter (fade progressing), rain streaks visible.
- `03_reed_marsh_arrival.png` — reed_marsh fully lit 05:08: angler wading in the shallow east end of the marsh, ripples at feet, reed islets left, clean.
- `04_reed_marsh_settled.png` — identical framing to 03 at 05:10 (camera settled).
- `05a_fade_dark.png` — circumference_pond under a heavy black overlay (mid fade-in): angler under the big tree, pond/bridge left.
- `05b_fade_darker.png` — same pond frame, overlay lighter (fade progressing).
- `06_pond_return_arrival.png` — circumference_pond fully lit 05:16: angler on grass at the return spawn under the big tree, clean.
- `07_pond_return_settled.png` — identical framing to 06 at 05:17 (camera settled).

## Verdict

PASS on all six checks for the circumference_pond ↔ reed_marsh link under the real Forward+
renderer: fade swap renders, no freeze/deadlock, no ping-pong bounce-back, clean spawns, camera
settled, observed transition ≈800 ms at 50 ms polling resolution. The exit-time RD leak warnings
above are the only anomaly and are not a freeze.