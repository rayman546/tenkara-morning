# MASTER — Tenkara Morning state, queue, and history

**The only "where are we" file. Edited ONLY by the orchestrator (never by crew agents).**
Topher owns every decision. Last updated: **2026-12-27 ~23:30 — overnight `systems` run approved (until 8 AM; park blockers, keep going).** Queue:
`crew/queue/systems/`. Topher: cook at home, innkeeper sells recipes; museum takes a first fish per
species, then only strictly longer ones, pays coins; museum milestones unlock wild-card pets for now;
pets only accompany (bonuses later). Keeper names/personalities and recipes are placeholders Topher edits;
dishes from tenkara tradition plus fishermen's food. Swim sheets later, in one go. **Topher: let Qwen4
handle as much as possible, including asset installs** (catfish swim, `gogi2` still and seven keeper
sprites were installed by the orchestrator this once).

**2026-12-27 night — Topher: systems first, maps later.** All maps will be remade; Topher judges them
at the next playtest, so no map polish now (Cedar Brook may be used if it helps a system). Priority:
NPCs and businesses in town and the missing game features, over audio plumbing and fish feel. Split
work into small jobs so Tomato and msilaptop both stay busy and neither blocks the other. Overnight
plan to be proposed for approval (supersedes the 6-block plan of the same evening).

**2026-12-21 (playtest-1220 + rod-anchor-fix built, play/playtest-1220 awaiting Topher; Claude orchestrating)**; before that 2026-12-20 (Claude took over orchestration from Antigravity; main bc9a259); before that 2026-12-19 evening (day-1218 MERGED, main d74c437, suite 619/0; handoff to a fresh orchestrator: docs/design/2026-12-19-evening-handoff-prompt.md)**; older line: 2026-12-18 evening (npc-guardrails merged, 602/0; npc-spirit BUILT on `crew/npc-spirit/integration` @ `b01fb0f` (602/0, awaiting Topher OK to merge); weather visuals right after; see "Topher 2026-12-18 evening"). The "Current state (2026-12-16)" block below is older history.

Read order for any agent: **`MASTER.md`** (this) → **`DESIGN.md`** (what/why/rules) →
**`AGENTS.md`** (tools, verification, crew contract). Anything older lives frozen in `docs/archive/`.

## 2026-12-29 00:10: overnight run `night-1229` until 08:00 (Topher: systems that need no eyes; Tomato takes most, MSI some, Beelink little)
Controller support in the new screens, save round-trip and corruption, whole-game soak, frame hitch, audio buses/cues/crossfade, tier landing rule, idle fishing, four-season NPC facts, late fishmonger (placeholder unlock), weather bite weights, data checks, balance report, placeholder-writing list, edge tests.

## 2026-12-28 evening: Topher playtest (F1 notes 19:06-19:17)
- Zone transitions: wrong arrival ends (pond->town lands west) and choppy, esp. Heron Reach -> pond. Queued: arrival-points, smooth-transitions.
- Queued: confirm on every purchase; Dot = beginner counter (tier 1 + tippet); only Hana buys fish; dish descriptions + empty-kitchen hint; tying hint; talk-button wording.
- Not queued, needs a design talk: equipment screen with the angler model in the middle and visible gear.

## 2026-12-27 evening (`heron-lock` MERGED, suite 932/0; apron seam parked; orchestrator: Claude)
- **Merged:** Heron Reach fishing view 45 deg with tilted angler; placeholder ambience for Heron Reach, Stairstep Falls, Cloudstep Pool; midnight moon sun energy down (all areas; Heron 00:00 now within 3% of 21:00); six fern clumps moved out from between camera and angler. Notes: `docs/art/look-notes/heron-lock-*.md`, `night-levels.md`.
- **Rejected by orchestrator:** swapping the west signpost for a fern; moving the trail lantern 2 m.
- **Parked for polish (`apron-seam`, job file still queued, do not run blind):** dark band across the mid/fishing views from (0, 13). Ruled out: apron/terrain gap (a weld did not change it), apron or terrain casting. It disappears with sun shadows off (crew's probes; unverified by orchestrator). Unused weld patch: `tenkara-reference/handoff/2026-12-27-apron-weld-attempt.patch`.
- **Also for polish:** soft foreground blur blobs in the pier fishing view.
- **Waiting on Topher:** confirm tilt (vs stretch) on the frames in `tenkara-reference/review/2026-12-27-heron-lock/`.

## 2026-12-27 (Topher: camera pitch is 45 deg; orchestrator: Claude)
- **Camera pick: fishing view 45 deg.** Sprite mode taken as **tilt** (the recommendation he was given; he named only the angle, confirm with him). Not built yet. Unblocks the Heron Reach scenery pass.
- **Qwen4 on Tomato upgraded** (Topher: significantly faster). No crew run on it yet.
- **Swim strips for the six new fish:** collab session with Topher once the crew is running.
- No playtest for now.
- **Research read:** 12-26 visual regression (4 golden frames are dead; replace with live zones; FLIP optional) and 12-27 audio (verified in repo: Heron Reach, Stairstep Falls and Cloudstep Pool have no ambience).

## 2026-12-27 (`heron-lock` approved; orchestrator: Claude)
- **Approved:** camera lock at 45 deg tilt, ambience for the three silent zones, midnight level fix, Heron Reach working from both views. Queue `crew/queue/heron-lock/`.
- **Topher: make it work, polish later.** Areas are not final; no finish passes until the meat and bones of the project is built.
- **Music: generate with the Fantasi app on Tomato, between crew runs** (it needs the GPU). Ambience beds above are placeholders.

## 2026-12-25 17:5x (`hud-coins` + `hud-width` MERGED, suite 930/0; crew idle, queue empty; orchestrator: Claude)
- **Coin counter no longer hidden by long hatch names.** The right strip takes only the width its text needs and the left strip ends 12 px before it. Status text shortens first, then hatch names. Coins, clock, weather and creel never shrink. Note: `docs/art/look-notes/hud-coins.md`.
- **`hud-width` (follow-up):** the layout measures the viewport, not the window, so content scaling cannot hide the coins again.

## 2026-12-25 17:1x (`honest-tools` MERGED, suite 927/0; HUD coin fix is next; orchestrator: Claude)
- **`tools/gshot` now saves exactly 1600x900**, whatever size the hidden window gets. `GSHOT_SIZE=WxH` overrides it; a wrong-sized frame exits 3 instead of being saved. 1600x900 is what `look_compare.py`, the zone gates and the golden frames already expected. Note: `docs/art/look-notes/gshot-size.md`.
- **`tools/bite_sim.gd` rolls separate dice at every point** (optional base seed after `--`), sampling 05:30, 13:00 and 20:00. Trophies measure 2.91 to 3.31% in their windows; no stock species is above 40% or missing.
- **Found:** `TopRightPanel` grows left over the coin counter when hatch names are long (Heron Reach, Stairstep Falls at 08:00).
- **Known:** the four golden look frames are obsolete. Stream and hub scenes are gone; the pond one is the shelved Mirror Pond. Replace them with live zones once the look settles.

## 2026-12-25 16:0x (`trophies-and-shade` MERGED; rarer trophies, Gogi, spot names, Heron's hillside; orchestrator: Claude)
- **Trophy rarity (Topher approved about 3%):** an active trophy has its own roll, `trophy_bite_share` 0.03 in `data/tuning.json`, before the normal draw. Stock and species count no longer change it. Measured 3.00% over 218,400 in-window picks. No pity timer or cooldown: the 2026-12-25 research doc suggests both plus 6 to 8% for short windows; Topher decides after a playtest.
- **Gogi:** Stairstep Falls trophy, spring 17:00-20:00. **Stand-in sprite** (near copy of the Iwana); Topher redraws it later under the same file name. 39 species.
- **Spot names:** the three new zones have their own (table in `docs/design/2026-12-25-zone-ecology.md`). Lane ids unchanged.
- **Heron Reach hillside FIXED:** the cause was `ambient_energy` 0.06. It is now 0.7 by day, with a new optional look key `ambient_energy_night` (0.06) that follows `moon_glow`, so night looks as before. Areas without the key are unchanged. Note: `docs/art/look-notes/heron-shade.md`.

## 2026-12-25 01:0x (`zone-ecology` MERGED; every water now has its own fish; orchestrator: Claude)
- **Built (4 jobs + 2 fix-ups; code and data all APPROVE by `cloud`, the simulation report accepted by the orchestrator after wording fixes):** Heron Reach, Stairstep Falls and Cloudstep Pool have their own `ecology_id`, stock and hatches (they used to drain the pond's stock); five new species with Topher's art (38 total); trophies Lake Biwa Giant Catfish (Heron Reach, 20:00-24:00) and Kunimasu (Cloudstep Pool, spring 05:00-08:00). Spec `docs/design/2026-12-25-zone-ecology.md`.
- **NPC facts:** a new test holds the live NPCs to true fish and insects for every water; no script change was needed.
- **Found by `tools/bite_sim.gd` (`docs/design/2026-12-25-zone-bite-sim.md`):** trophies bite far too often in their window: catfish about 50% of bites, Kunimasu 36%, koi 21%, Old Cedar Char 18%. Old rule (fixed weight 1.0), not new code. Topher decides how rare.
- **Waiting on Topher:** trophy rarity; new Gogi art (Stairstep Falls has no trophy until then); names for the zones' borrowed fishing spots; Heron Reach's black hillside.

## 2026-12-24 23:4x (`small-fixes-1224` MERGED, suite 903/0; zone ecology is next; orchestrator: Claude)
- **Built (3/3; two APPROVE by `cloud`, the frame note accepted by the orchestrator after wording fixes):** Cloudstep Pool's "orange marker glow" was the `to_town` signpost standing between camera and angler, now moved to x 3.2; walking into Heron Reach now arrives on the dry west bank instead of in water on the far side; `god_ray_intensity` 0.55 -> 0.25; Heron Reach has an `edge_apron`.
- **Still open:** Heron Reach's north-east hillside is a near-black slab at 08:00, worst seen from the east edge. Faint apron seam on its south edge. Cloudstep's sign arrow points right while its exit is to the south (no south-pointing model).
- **`tools/gshot` frames come out 936x501**, not 1280x720: same window trap as the old perf probe. Not fixed.
- **Topher:** performance work waits until later in development. Next is separate fishing for Heron Reach, Stairstep Falls and Cloudstep Pool; Topher makes the new fish art.

## 2026-12-24 21:1x (`perf-gpu-time` MERGED; the 12 ms gate FAILS in every zone at real 1440p; orchestrator: Claude)
- **Built (2/2, attempt 1, both APPROVE by `cloud`):** `tools/perf-probe` reads real GPU timers, forces its render size (`PERF_SIZE`, default 2560x1440), and refuses to report a zone rendered at any other size.
- **The old probe asked for 2560x1440 and never checked. The one time it was checked, it rendered 936x501.** Every earlier 12 ms pass is void, including "huge headroom" in the 10:0x entry below.
- **Real 2560x1440, GPU p95, worst of 3 runs:** reed_marsh 35.49 ms, terraced_pool 33.97, cascade_steps 32.25, circumference_pond 28.17, town 26.85, stream2 26.04. Draw calls and shadow lights still pass.
- **Not a regression:** the 10:41 build, the `edge-transitions` build and `main` measure within about 0.7 ms of each other with the same probe.
- **Caveat:** Qwen4 was idle but held nearly all VRAM. `launch.sh` stops it for play, so a run without it is still owed.
- **Waiting on Topher:** the target resolution, and an OK to stop Qwen4 for that run. The AA shootout waits for frame time to spend.

## 2026-12-24 18:5x (`suite-green` MERGED & PUSHED to `main`, suite 901/0; orchestrator: Claude)
- **Found on takeover:** the last full-suite count on record was 831/0, five milestones ago. It was really 898/2. Neither was a game bug: `test_scene_budgets` still demanded the retired 1M-triangle wording, and `test_rock_shader` read Heron Reach's look left behind by `test_reed_marsh` (`SceneLook._area_look` is static).
- **Built (2/2, attempt 1, both APPROVE by `cloud`):** budget test follows the revised DESIGN gates; rock test clears and restores the area look, plus a new test that per-area overrides reach `rock_material()`.
- **Lesson:** targeted tests cannot see order leaks. Run the FULL suite, in one serial run, on every merge.
- **Crew tool:** `adc8ab0` (local, `~/Projects/crew`) blocks recursive `grep` that crawls `.godot/`.
- **Running next:** `perf-gpu-time`. Godot 4.7.2 does expose GPU timers (`viewport_get_measured_render_time_gpu`); the probe said otherwise, so the 12 ms gate was judged on CPU+GPU frame period.

## 2026-12-24 17:2x (`atmosphere-falls` MERGED & PUSHED to `main`; orchestrator: Antigravity)
- **Built (5/5 jobs, ALL `review: APPROVE` by `cloud`):** `rock.gdshader` `light_tone` lowered `1.5 -> 1.15` + optional `splash_wetness` band; zero-texture additive `fake_god_rays.gdshader` (double-alpha bug + inverted `ray_contrast` caught & fixed by `cloud` in `god-rays-kit-fix`); `cascade_steps` curved waterfall crest lip + two-sheet parallax + plunge boil foam (walkable lanes untouched); localized `FogVolume` plunge/reed mist (`volumetric_fog_density: 0.0` global, `volumetric_fog_enabled` on only when a pocket exists); unified world-space canopy dapple phase in `ground.gdshader` + `rock.gdshader`; cached look in `god_ray_intensity()` (per-frame disk I/O caught & fixed by `cloud` in `local-mist-and-dapple-fix`).
- **Checks:** `godot --headless --path . --import` run; `test_rock_shader`, `test_god_rays`, `test_atmosphere_kit`, `test_cascade_falls` verified green on main. Look notes: `docs/art/look-notes/atmosphere-falls.md` (18 frames opened).
- **Playtest tuning notes:** (1) `god_ray_intensity` (`0.55`) blows out the centre of `cascade_steps` falls at `08:00` — consider dialing to `~0.20-0.28` in `data/look.json`; (2) `terraced_pool` has a pre-existing bright orange spawn/exit marker glow bottom-centre; (3) `00:00` midnight frames read brighter than `21:00` in all 3 zones.

## 2026-12-24 14:4x (`edge-transitions` MERGED & PUSHED to `main`; orchestrator: Antigravity)
- **Built (4/4 jobs, ALL `review: APPROVE` by `cloud`):** `TransitionManager` (`game/scripts/world/transition_manager.gd`, lazy `ensure_instance()`, `0.3s` out / swap at alpha `1.0` + 1 settle frame / `0.5s` in fade, `ResourceLoader.load_threaded_request()` hard-capped at `MAX_IN_FLIGHT=2` avoiding Godot 4.7.2 `#125989`); `exits[]` schema across all 6 area JSONs (`town`, `stream2`, `circumference_pond`, `reed_marsh`, `cascade_steps`, `terraced_pool`); 3-state walk-off edge guard (`DISARMED_ON_SPAWN -> ARMED -> TRANSITIONING`, outward dot `> 0.2`, Pillar 5 `open` check, `reset_physics_interpolation()` *after* spawn, `E` at signposts preserved as fallback); race-condition fix in `edge-guard-wiring-fix` caught by `cloud` review.
- **Forward+ rendered smoke (`docs/art/look-notes/edge-transitions.md`):** walked `circumference_pond <-> reed_marsh` in both directions under windowed Forward+ — **PASS** (~800 ms transition, zero deadlock/freeze, zero ping-pong bounce-back, clean spawns & settled cameras, zero `SCRIPT ERROR`).
- **Tiny data note for playtest:** `reed_marsh` incoming `target_spawn (9.0, -3.0)` sits in marsh shallows (wading on arrival).

## 2026-12-24 10:0x (`zone-perf-audit` MERGED & PUSHED to `main`; overnight wrap-up; orchestrator: Antigravity)
- **Built (`perf-probe`, `perf-probe-fix`, `batch-drawcalls` — cloud review enabled & APPROVE on `batch-drawcalls`):** `tools/perf-probe` + `tools/perf_probe.gd` measuring 2560x1440 Forward+ frame period (CPU+GPU sync ms), draw calls, rendered prims, objects, shadow-light counts, and unique scene tris across all 6 zones; `tests/test_zone_perf_config.gd` regression test; full report `docs/art/look-notes/zone-perf-audit.md` (two prose lines from `cloud`'s `perf-probe-fix` review corrected on merge).
- **[VOID for the 12 ms gate, see 21:1x: render size was never checked]** Measured headroom at 2560x1440 (RX 6700 XT, 60-frame warmup, pass 9): EVERY zone clears both hard gates with huge headroom (`DESIGN.md` revised): `terraced_pool` 239 draw calls / 660k unique tris / 2.16M rendered prims; `reed_marsh` 222 / 573k / 1.99M; `cascade_steps` 197 / 304k / 1.17M; `stream2` 180 / 57k / 0.20M; `circumference_pond` 111 / 149k / 0.60M; `town` 151 / 529k / 0.89M; 1 shadowed sun + 0 local shadowed lights everywhere. No geometry stripping or flora batching needed yet.
- **Crew tooling fixes shipped in `~/Projects/crew`:** `80b0006` (fail fast on SSH errors with stderr; force crew-only `--thinking high`), `8a6b61b` (match model ID in `server_modalities()` fixing false OpenRouter no-vision warning — `cloud` and `tomato` both report `['text', 'image']`).
- **Pre-staged & lint-clean (`0 errors`, `review: true` on every job), NOT yet run:** `crew/queue/edge-transitions/` (4 jobs: `TransitionManager` with `MAX_IN_FLIGHT=2`, `exits[]` schema, 3-state walk-off guard, rendered smoke) and `crew/queue/atmosphere-falls/` (5 jobs: rock highlight/wetness, additive god rays, curved waterfall crests + two-sheet parallax + boil foam, localized `FogVolume` + dapple, proof frames).
- **Waiting on Topher:** Moonlight playtest notes on `water-rework` / `water-rework-r2`; go-ahead to launch `edge-transitions` and `atmosphere-falls`; earlier open decisions (camera pitch, casts outside lanes, trophies, unreachable pockets).

## 2026-12-24 01:2x (`water-rework-r2` MERGED & PUSHED to `main`; orchestrator: Antigravity)
- **Built (3/3 jobs, attempt 1, 18m):** `waters[].kind` read in `area_base.gd` (`reed_marsh`/`circumference_pond`/`terraced_pool`/`cascade_steps` pool = `"pond"`, flowing channels = `"stream"`); sun glitter & `sun_band` gated by `(1.0 - moon_glow)` so midnight water is calm & noise-free; moon column damped inside disc core (`<= 1.15`, zero halo); `moon_direction` nudged to `[-0.12, 0.468, -0.875]`; SSR boosted (`pond 0.85`, `stream 0.52`, `pond_darken 0.52`).
- **Checks:** `test_water_kinds` 3/0, `test_water_rework` 9/0, `test_moon_glow` 8/0, zero `SCRIPT ERROR`. Opened PNGs (`docs/art/look-notes/water-rework-r2.md`): night speckle completely gone, soft lantern & moonlit shimmer visible, distinct pond vs stream presets, soft Octopath SSR bleeds under islets/pier/angler.
- **Note for morning Moonlight playtest:** moon reads as a soft sheen patch rather than a crisp disc on `circumference_pond`; daytime glitter density can be tuned down over fish-shadow lanes if wanted.

## 2026-12-23 20:4x (`water-rework` MERGED to local `main`, NOT pushed; awaiting Topher Moonlight playtest; orchestrator: Antigravity)
- **Built (7/7 jobs merged on attempt 1):** decoupled `moon_glow` curve + `moon_direction` (`data/daylight.json`, `SceneLook`), seamless `256x256` `wave_normal.png` + `caustic_foam.png` (`tools/make_water_tiles.py`), dual-scrolling wave normals, reverse-Z depth gradient + lacy shoreline foam + shallow caustics (`blend_mix, depth_draw_never`), custom view-space rippled SSR (`ssr_enabled` toggle) + `fishing_view_mix` damping from `area_base.gd` so dark fish shadows stay crisp.
- **Checks:** `--import` run on main checkout for the new PNGs; `test_water_rework` 8/0, `test_moon_glow` 6/0, `test_scene_look` 3/0, zero `SCRIPT ERROR`. Visual notes: `docs/art/look-notes/water-rework.md`.
- **Known polish items for `water-rework-r2` (after Topher playtest notes):** (1) `area_base.gd:3711` hard-codes `"stream"` for `waters[]` bodies (so Heron Reach / Circumference Pond / Cloudstep Pool do not yet get `"pond"` presets); (2) night glitter speckles eat the moon disc/column at 00:00 (gate glitter down by `moon_glow`); (3) boost rippled SSR contrast in the low walking view.

## 2026-12-23 14:4x (`stuck-fix` MERGED to local `main`, suite 831/0; NOT pushed; crew idle; orchestrator: Claude)
- Heron notch cell repaired; `AreaGeo` lets a truly boxed-in angler step out in the pressed direction (never at ordinary walls); replayed Topher's exact spot with real keys: frozen on the old build, walks free on the new one.
- `!v.is_finite()` flood solved: a refilled fish shadow under the pier got no water height and a NaN position; now hidden there (1029 errors -> 0).
- **Waiting on Topher:** push; camera (liked the swing at Heron's 50 deg) and stretch vs tilt; casts outside lanes; trophies; unreachable spots.

## 2026-12-23 12:1x (Topher playtest; main pushed `da24438`; orchestrator: Claude)
- **Topher:** got stuck for good while wading in at Heron Reach (-0.11, 3.57), could not continue. Fish shadows work; the camera swing "feels pretty dang good".
- Cause: one-cell notch in the height grid at the bank edge; the pothole guard misses edges. The same log shows the `!v.is_finite()` flood that last night's hunt could not reproduce.
- Queued as `crew/queue/stuck-fix/`, tomato only; Topher travels to Pratt with the MSI.

## 2026-12-23 10:5x (`terrain-diet` MERGED to local `main`, suite 824/0; NOT pushed; crew idle; orchestrator: Claude)
- Zone ground slimmed, rock kept byte-exact (first try damaged the walls and was redone). Primitives at spawn, 08:00: Cloudstep 3.51M -> 2.12M, Stairstep 2.76M -> 1.14M, Heron 3.32M -> 1.96M. Still over the 1M limit: rest is rock plus ferns, flowerbeds and trees (instancing/LOD job, not queued).
- Lesson: zoom into before/after crops of anything a job calls "visually identical"; a vertical ray check cannot see walls.
- **Waiting on Topher:** camera pick, casts outside lanes, trophies, unreachable spots, push.

## 2026-12-23 09:3x (`zones-fish` merged to local `main` except terrain-diet; suite 821/0; NOT pushed; orchestrator: Claude)
- **Built:** fishing lanes in the water at Stairstep Falls and Cloudstep Pool, ground/water/trees past the map edge in both (`edge_apron`), save and continue in the new zones tested, all three new roads walked both ways.
- **Undone:** the slope-stone shader fix shattered the walls; reverted. Streaks on side slopes stay OPEN.
- **OPEN, not reproduced:** 25 `!v.is_finite()` engine errors seen once on Heron Reach -> pond (45 min hunt, nothing found).
- **OPEN:** zones draw 2.8-3.5M primitives (limit 1M), `terrain-diet` running on tomato; Heron Reach has no edge apron and a near-black NE corner at 08:00; blurred trees or grass block the view at some map edges; streaked grass cliff at Cloudstep's west edge.
- **Topher decides:** the list in the 06:0x entry below, unchanged.

## 2026-12-23 06:0x (`night-1223` MERGED to local `main`, suite 794/0; NOT pushed; orchestrator: Claude)
- **Built:** 4 m cliff stone tile (grid gone), waterfalls that read as water, master volume in the pause menu, creel-full message, `docs/provenance.md` + `tools/provenance`, `tools/zone-sweep`, steady light in tools/two-view, `--autoplay natural:<area>`.
- **Shadow fishing proven in the running game:** Heron Reach, 3 seeds, 60 fish landed, 31 from visible shadows, 0 mismatches (`docs/art/look-notes/shadow-play.md`).
- **Found:** Stairstep Falls lanes nearly all on dry land, Cloudstep about half (copied from the pond) -> no bites. Fix running in `crew/queue/zones-fish/` with travel, save, map-edge and performance checks.
- **Topher decides:** (1) camera pitch + sprite mode; (2) casts that land in water but OUTSIDE a lane never bite (approved spec rule; the bot hit it on about 40% of casts, so a drift can still go dead there); (3) trophies for the three zones (none today); (4) stream2 NE corner pocket and the pond island: open up or scenery; (5) 08:00 sun nearly washes out the cliff stone; (6) fish shadows faint.

## 2026-12-23 03:3x (`two-view` MERGED to local `main` `4392e65`, suite 777/0; NOT pushed; orchestrator: Claude)
- **Built:** two-view camera on Heron Reach (default 50 deg), fish shadows driving the bite, timer restart on a failed hidden roll (tested on the real area), rolled sizes at unchanged average income, own lanes for Heron, tools/two-view.
- **Playtest fixes:** Cloudstep water to the map edge, bridges shortened (5.0 / 3.4 m) so both ends can be left sideways, one pothole cell in the height grid (invisible wall) + a guard test, cascade water narrowed and joined by falls, cliff rows staggered.
- **Topher's gate:** camera pitch + stretch vs tilt: `tenkara-reference/review/2026-12-23-pitch-pick/` (SHEET_bank, SHEET_pier). Heron scenery pass waits on it. Also his eye: fish shadows are small and faint.
- Honest look notes: falls read as striped curtains, cliffs still tiled (both in the next queue).
- **Running next:** `crew/queue/night-1223/` (unreachable-ground sweep, 4 m stone tile, falls look, play check on all waters, creel message, provenance list, volume setting).

## 2026-12-23 00:2x (Topher: work through the night)
- **Topher:** after this run keep going on the project until ~9 AM, knock out more milestones; playtests in batches. Topher then leaves for Pratt with the MSI and playtests over Sunshine/Moonlight.
- Orchestrator limits: decisions stay Topher's (camera pitch pick is open); nothing pushed; MSI leaves in the morning, so no job may be left mid-flight on it.
- Power cut ~00:05: run `two-view` re-queued itself and resumed at 00:14; nothing lost.

## 2026-12-23 early (two-view camera + fish shadows APPROVED and queued; orchestrator: Claude)
- **Topher:** approved; average sale income unchanged; wading scatters shadows; fix: a failed hidden-fish roll restarts the bite timer (tested).
- Crew milestone `two-view` (`crew/queue/two-view/`), ends at the pitch renders (35/45/55 deg, stretch vs tilt): **Topher's gate**. Heron scenery pass to the both-views art rules is queued only after the pick. Nothing merged yet.

## 2026-12-22 late night (two-view camera + fish shadows: SPEC DRAFT, awaiting Topher's OK; nothing queued)
- **Topher (via design session, handoff `tenkara-reference/handoff/2026-12-22-two-view-camera-fish-shadows.md`):** low walking camera; camera swings overhead when the rod is out; dark shapes are real fish, shadow size = landed size; unseen fish still bite now and then. Prove on Heron Reach first.
- **Art rules added (same night):** every fishable water must look good from both views and mid-swing; every asset/zone job saves both frames for Topher. Town and interiors exempt.
- **Spec:** `docs/design/2026-12-22-two-view-camera-fish-shadows.md`. Open: price normalisation (rolled sizes would cut income 12-22%), wading scatters shadows.
- **Playtest after wiring (notes `2026-12-22_230847..231031`):** cascade pools read as flat shelves (rectangle water); Cloudstep north bridge overshoots the far bank, so it cannot be left sideways (walk test missed it); water stops 12.5 m out while terrain runs to 16 m; cliff tile repeats as a grid. Not yet queued.

## 2026-12-22 night, last (three zones WIRED into the world on `main`; suite 710/0; NOT pushed; orchestrator: Claude)
- **Topher:** push, then wire the zones so they are reachable from the Super+Space launcher. Earlier push done (`9a3b49d..dc750a3`).
- **Links:** town north gate <-> Cloudstep Pool (`terraced_pool`); stream2 far west edge <-> Stairstep Falls (`cascade_steps`); circumference_pond far east edge <-> Heron Reach (`reed_marsh`). Display names changed; ids unchanged. Zones removed from `SHELVED`; DESIGN.md world map updated. Old north roadblock props removed; `test_town_barriers` covers five closed exits.
- **Open:** stream2 west sign stands at the map edge against blank fog; north sign board points right (no north-pointing model); ecology still borrowed from the pond; E-press travel not yet driven by hand (Topher to playtest); push of these commits awaits his OK.

## 2026-12-22 late (playtest fixes MERGED to `main` locally; suite 705/0; NOT pushed)
- Merged: walkable zone kits (steps <= 0.11 m, ramps; river to the map edge; cascade west ledge path), `playtest-1222` (real-rule zone walk test, lantern lights inside the glass in every area, stream2 lantern off the ramp, rod-hand diagnosis) and `playtest-1222b` (cascade walk bounds to z -12.8, single continuous bridge route, near trees cleared from the camera cone, marsh south edge, narrowed back-view hand test + 2 wade.back34 frames fixed). Frames: `tenkara-reference/review/2026-12-22-walkable-zones/`.
- **Open (Topher decides):** back views put the rod hand only ~0.1 m from the torso centre (idle.back), the likely reason the rod seems to come from the body centre; moving the socket may detach the rod from the drawn hand. Cascade water ledges still read as thin floating slabs; a dark blob prop beside the angler at Heron Reach spawn (check); stream2 remake; light shafts/mist; push to GitHub awaits his OK.
- Process lessons: crew `owns` must list every file a brief tells the worker to create/edit; a check that runs a whole test file fails on sibling tests in that file; Godot-rendering jobs go to tomato, not MSI.

## 2026-12-22 night (Topher's playtest of merged `main`; fixes queued; orchestrator: Claude)
- **Verified good by Topher:** signs point the right way with the board on the right side; town lantern dark by day and lit at night; shoji window darkens; rod no longer jumps; display-rack rods straighter ("not good, but better than the fork and curves"); 75 fps in all zones.
- **Notes + causes (notes `playtest-notes/2026-12-22_183118..184119`):**
  1. stream2: the lantern stands ON the ramp back up to the upper ledge (bad spot); the `to_town` sign is still in a nook, not at the map edge (Topher: stream2 gets remade anyway, "looks like junk", just keep in mind).
  2. Town (and all) lanterns: at night the light sits between post and lantern, not inside the glass. Cause: lights are at the post axis; the glass (`lantern_body` node) is at local (-0.268, 1.139+0.32, 0), so the light must be offset by that, rotated by the prop's `rot_y`.
  3. Rod butt sometimes comes from the body centre instead of the hand (stream2 drift). Needs a diagnosis (hand_r fallbacks).
  4. Cloudstep Pool: stuck on the seam between the two bridge pieces; cannot walk up the small step/incline; cannot walk the long far ridge/stairs to the back (Topher: if not meant to be walked the stream should continue to the map edge); a near-corner tree's canopy fills the screen when walking east (my own near trees: remove).
  5. Stairstep Falls: Topher wants to reach and fish the three upper pools ("I think we should be able to").
  6. Heron Reach: cannot walk up the small stone ledge at the south bank; grey void band at the bottom edge of the frame.
- **ROOT CAUSE of 4/5/6:** the real walking rule is `AreaGeo.move()` with `geo_max_step` 0.12 m and 30 deg slope; my kits use 0.22 m risers for stairs/ledges and my crew walk tests allowed 0.35 m steps. Zones passed my tests but are not walkable. Fix: kits get walkable steps <= 0.10-0.11 m or ramps, tests must use the real `move()` rule.
- **Queued (crew milestone `playtest-1222`):** real-rule walk test for all three zones; lantern light inside the glass for every area; stream2 lantern off the ramp; rod-hand diagnosis. **Mine:** kit fixes (stairs/ramps, river to the map edge, cascade path to the upper pools), remove the near trees, then bridge/route wiring jobs for the crew.
- **Future (Topher):** stream2 remake; better rack rods; the earlier accessibility pass is now partly this.

## 2026-12-22 evening (proof zones MERGED to `main` locally; wiring next; orchestrator: Claude)
- **Topher (evening):** all three proof zones "look really good"; great placeholders. **Decisions:** placeholder names OK (`terraced_pool` -> **Cloudstep Pool**, N road / N1 alpine; `cascade_steps` -> **Stairstep Falls**, W road beyond Cedar Brook / W2 running water, harder; `reed_marsh` -> **Heron Reach**, E road beyond Circumference Pond / E2 still water; S coast stays empty); compass placement approved; ecology later ("we will figure out the ecology soon"; zones borrow the pond's for now); merge proof branches to `main` together with playtest-1220 + rod-anchor-fix (OK'd). He wants a short playtest BEFORE wiring starts.
- **Done:** `look-proof/more-zones` (includes `look-proof/terraced-pool`, `play/playtest-1220`) merged `--no-ff` into `main` (`fe5e2c4`), branch-only `crew.toml` settings restored (`f449814`); full suite 695/0 on main. NOT pushed. New dev launcher `tools/zone-play <zone_id>` (private save, never the real one).
- **Wiring plan (after playtest):** rename ids/scenes/tests, remove the `SHELVED` entries in `tests/test_area_reachability.gd`, add exit signposts at the map edges + return signs per the existing sign placement rules (stream2 W edge, circumference_pond E edge, town N edge for Cloudstep Pool; closed barriers stay on S), per-zone ecology/species later, `crew-check`/gates in `tools/terraced_pool/zone_gates.py`.
- **FUTURE WORK (Topher): accessibility.** The cascade's upper ledges and little ponds are scenery you cannot get back to; the zones need real paths/stairs between levels (and a reachability-by-walking test), plus the open atmosphere gaps (light shafts, mist, bridge colour, floating water ledges).

## 2026-12-22 afternoon (more proof zones, branch `look-proof/more-zones` off the proof branch; orchestrator: Claude)
- **Topher (12:40):** judge the first proof zone this evening; meanwhile build "a couple more different zones" with the same concepts (stepped Blender kit + 64 px/m tiles + dressing + forest backdrop + measured look gates), work until ~16:30. Standalone zones again: not linked, existing areas untouched, nothing merged to `main`. Crew hold lifted (crew watch rewrite landed, 89e77f6).
- **RESULT (2026-12-22 ~14:50, branch `look-proof/more-zones`, suite 695/0, NOT merged, nothing pushed):** two more standalone proof zones built with the same recipe: `cascade_steps` (gorge stream stepping down 3 stone ledges into a round plunge pool) and `reed_marsh` (open marsh, 5 reed islands with cattails, pier, stone-edged bank, rocky headland). Both: stepped Blender kit (`tools/terraced_pool/build_zone2.py`), 64 px/m tiles, dressed banks, forest backdrop, foreground framing, warm lantern at night, all gates green (`tools/terraced_pool/zone_gates.py`: 08:00 std >= 50 + band, sat <= 130, warm cast R-B 20..42, corners/angler guards; 17:00 std >= 35; night lantern). 08:00: cascade std 56.2 / sat 117 / R-B 36.0; marsh std 55.9 / sat 108 / R-B 26.2 (Octopath sunlit-steps ref: R-B 34.6). Frames + sheets: `tenkara-reference/review/2026-12-22-more-zones/` (`COMPARE_all_zones.png` = terraced pool | cascade | marsh).
- **Lessons:** (1) Blender `recalc_face_normals` on an open heightfield picks an arbitrary side and flipped the new kits (only walls rendered): orient explicitly (fixed in build_zone2.py). (2) a gate set that only checks std/bright is gamed through saturation (the first marsh tune: R-B 49, sat 142): added sat and warm-cast caps. (3) Pi in text mode (`pi -p`) hung twice with no output for 40 min; `pi -p --mode json` streams and works: use it and monitor the .jsonl. (4) crew milestone branches are cut from `integration_base` in crew.toml, not HEAD. (5) Tuning as crew jobs is trackable in `crew watch`; Pi sessions are not. Still open on all three zones: light shafts/dapple, mist at the focal pocket, flat-orange bridge, cascade water ledges read as thin floating slabs, cascade stone highlights run hot.
- **Zones chosen (my call):** (1) `cascade_steps`: a gorge stream stepping down three stone ledges into a plunge pool, mist at the pool, moss-heavy walls; (2) `reed_marsh`: open shallow marsh/lake with a plank boardwalk pier, reed beds and a low stone edge, no big walls. Different forms from Terraced Pool on purpose.

## 2026-12-22 (Octopath proof zone "Terraced Pool" IN PROGRESS on `look-proof/terraced-pool`; orchestrator: Claude)
- **Topher's ask (2026-12-21):** the look is too far from Octopath. Decided: build ONE new standalone proof zone (stream2, pond, town untouched), judge it, only then apply to real areas. Spec `docs/superpowers/specs/2026-12-21-octopath-proof-zone-design.md`, plan `docs/superpowers/plans/2026-12-21-octopath-proof-zone.md`, branch/worktree `look-proof/terraced-pool` / `~/Games/vibes/tm-look-proof`. Nothing merged to `main`.
- **Diagnostic (verified by render):** stream2's dark far cliff is the cliff MATERIAL (`cliff_base_color` ~0.12, light_tone 1.0), not the sun angle. Per-area `look.sun_rotation_deg` already feeds the 08:00/16:00 sun anchors (no new key). 64 px/m is canon; the 32 px/m line in `tools/GODOT-NOTES.md` was stale and is corrected; `game/shaders/rock.gdshader` still defaults `texel_density = 32` (not used by the zone's triplanar tile path).
- **Built:** `tools/terraced_pool/build_zone.py` (Blender 5.3 heightfield kit: stepped stone-course walls, jagged lips, stairs, bent river, island), `make_tiles.py` (64x64 palette-quantized tiles incl. fieldstone), `place_dressing.py`, `frame_guard.py`, `proof_checks.py`, `tools/texel-check`; zone `terraced_pool` (scene, area json, baked height; not linked from any area). Crew run `look-proof-1`: 15 jobs merged; tomato+msi run concurrently only after fixing the pause rule (an open Godot editor pauses tomato) and making all jobs `any`.
- **Lesson:** a look_stats band alone is gameable (the first tune hit the numbers with black vignette corners and a glowing angler). Gate with `frame_guard`/`proof_checks` too. Crew-tool changes are on hold until another session lands its crew watch CLI rewrite: no new `crew run` after look-proof-1.
- **RESULT (2026-12-22 ~03:10, branch `look-proof/terraced-pool` @ latest (see git log), suite 682/0, NOT merged, nothing pushed):** 08:00 clear `look_stats` std 52.2 / bright 3.3% / dark 22.7% / sat 132 (stream2 before: 32.6 / 0.1% / 25.4 / 64; Octopath refs: 53-64 / 2-7% / 20-40 / 105-133). 17:00 stays moodier (std 35, dark 55%). Closed: stepped form (terraces, stairs, island, bridge, bent river), 64 px/m fieldstone + grass + shore tiles, edge fringe + dense ground dressing (492 props), forest backdrop (52 trees) giving layered enclosure, canopy shadows from off-frame near trees, warm lantern pool at night. NOT closed: no light shafts / dapple (global volumetric fog only hazes; a shaft-quad GLB prop imported as opaque black: needs a Godot-side material), no mist at the focal pocket, bridge is a flat saturated orange slab, night gate lum 28 < my 40 (warmth passes). Frames + `COMPARE_FINAL.png` in `tenkara-reference/review/2026-12-22-terraced-pool/` (40-42 = final).
- **Fixes found along the way:** the branch lacked `lantern_glow` (unmerged playtest-1220), merged `play/playtest-1220` into the PROOF branch only; wade contract needed a shore shelf in the kit; reachability test shelves `terraced_pool` (standalone on purpose); crew-generated dressing json moved out of `data/areas/`.
- **Pi Qwen4 worker (Topher-permitted, outside the crew) did two look-tuning rounds** against measurable gates (`proof_checks.py`, `night_check.py`, `look_stats`). Launch lesson: run `pi -p --no-session "$(cat task.md)"` directly as a `run_in_background` command; wrapping it in `( ... ) &` double-backgrounds and starts nothing / duplicates. ONE worker at a time (concurrent workers stomp each other's renders).
- **Overnight extension (rebuild stream2/pond/town) NOT started:** the proof does not yet clearly pass "gaps visibly closed" (atmosphere), and crew runs are on hold for another session's crew-tool rewrite. Decision is Topher's after he judges the frames.
- **Frames:** `tenkara-reference/review/2026-12-22-terraced-pool/`.

## 2026-12-21 (playtest-1220 + rod-anchor-fix BUILT, awaiting Topher's play + OK; orchestrator: Claude)
- **`crew/playtest-1220/integration` (16/16 jobs, suite 673/0)** and **`crew/rod-anchor-fix/integration` (4/4, 658/0)**, combined in **`play/playtest-1220`** (worktree `~/Games/vibes/tm-play-1220`, suite **674/0**, launcher `bash ~/Games/vibes/tm-play-1220/tools/launch.sh`). NOT merged to main: needs Topher's OK after he plays it. Reports: `crew/reports/playtest-1220.md`, `crew/reports/rod-anchor-fix.md`.
- **Built:** town exit signs at the map edge (x +-57.5, z -2.8, north of the road), arrow pointing out, board on the camera side (`signpost_w.glb` mirror for west); pond sign at the west edge pointing west; stream2 sign on the dry bank at the east ledge foot (10.6, 7.4): the east ledge (x >= 11, y 1.10 vs bank 0.55) is NOT walkable, so a sign at the true edge needs a terrain ramp (Topher's call, open); lantern lights follow a dusk-to-dawn `lantern_glow` curve (off 17:00, half 18:30, full 19:00-05:00, off 06:00; lights named `LanternLight_<i>`); pond near lantern moved onto the pier spit; shoji `window_glow` retimed to the sunset (0.05 by 19:25); `display_rack` has procedural rods (main, `b5aa56d`); rod hop fixed: idle back34 f3, idle back f3, wade back f0 hand_r sockets corrected (the skin-blob detector latched onto the wrong blob).
- **Frames:** `tenkara-reference/review/2026-12-20-playtest-fixes/` (13), `2026-12-20-rod-anchor/` (6), `2026-12-21-sign-recheck/` (2). All opened by Claude.
- **Open for Topher:** east-ledge ramp in stream2; pond spit lantern sits directly behind the angler from the game camera (move to one side?); town west sign tip confirmed west in the recheck frame.
- **Lessons:** (1) crew worktrees resolve `../tenkara-reference` to `tm-crew/tenkara-reference`, NOT the real reference folder: frame jobs must save inside the worktree (`./shots/<name>/`) and the orchestrator copies them. (2) A median-tolerance test over animations that legitimately swing made the crew flatten real wade motion: test only the static loops. (3) Briefs that pin an exact position must say what to do when walk/water tests refuse it (the stream2 ledge). (4) Lantern-id lights are excluded from `PoolLight_*` loops; tests that assert light energy > 0 must allow 0 at midday.

## 2026-12-20 night (Topher playtest of the OmniPart props; 13 notes in `tenkara-reference/playtest-notes/2026-12-20_22*`; all 13 marked frames opened by Claude)
Topher's findings, with Claude's root causes (NOT scheduled yet, waiting for Topher's OK on the batch):
1. **Signs point the wrong way (town W/E).** Board geometry: arrow tip at model -Z, board mounted on the model +X face. `rot_y` -90 (exit_W) / +90 (exit_E) therefore point the arrows EAST / WEST: swapped. With the single model the board face also lands on the far (N) side for rot +90. Fix needs a mirrored model `signpost_w.glb` (board rotated 180 deg about its own pivot, tip at +Z) so both signs can use rot_y -90 (tip toward the exit, board on the camera side). Mapping: town exit_E signpost.glb -90; exit_W signpost_w.glb -90; stream2 to_town signpost.glb -90 (east, currently rot 0 = north: board edge-on); pond to_town signpost_w.glb -90 (currently right direction, wrong side).
2. **Sign placement.** Town signs at (+-50, 0) stand in the roadway; stream2 `to_town` (9.0, 5.8) and pond `to_town` (-9.5, -0.3) are nowhere near the map edge (bounds x +-17.5 / x -14..14). Move to the road verge / map edge, keep inside the exit-trigger radius.
3. **Lantern too close to sign** (town 2.2 m, stream2 1.1 m, pond 1.0 m apart; pond lantern also overlaps cattails). Topher: the pond near lantern should go on "the little pier"; WHICH pier is unconfirmed (the inlet footbridge at (3.5,-12.2) already has a lantern at its west end; the narrow island_drop spit is the other candidate).
4. **Lanterns glow at the wrong hours (lit ~17:00-17:58, dark at 19:39 and 20:33).** Cause: the lantern lights are plain area `lights` entries, so they follow the dawn/dusk `pool_light` curve in `data/daylight.json` (1.0 at 5.5 and 17.5, 0.2 midday, 0.0 from 19.25). Fix: lantern-id lights follow a new `lantern_glow` curve (on at dusk ~17.5-18.5, full all night, off ~06:00); test the curve and the id routing in `area_base._apply_pool_lights`.
5. **Shoji window does not darken with the sunset.** `window_glow` still reads 0.4 at 18.5 and 0.05 only at 20.0, while the outdoors is dark by ~19.25. Retime `window_glow` to the sun (data + test).
6. **display_rack rods look bad, one forks -> redo.** Cheapest redo needs no Colab: keep the OmniPart frame, replace the rods with procedural cylinders (cork grip, wrap band, bamboo shaft) in part-crafter; the OmniPart-rods Colab redo stays on hold.
7. **Angler drift rod jumps between body centre and hand (stream2 DRIFTING, back view).** Not diagnosed. Likely the rod anchor falls back to the sprite centre on frames missing a hand socket. Needs a crew investigation with gshot frames of the drift back view.
8. **Confirmed OK:** lantern and signpost size vs the angler ("both appropriate"); camp chair now faces the water; rain and snow "fine for now"; night lighting "much better", angler easy to see. **Deferred by Topher:** water does not reflect the moon (water look gets a rework later, do not touch).
9. **Not covered by his frames:** `ph_radio_b` in the house, green overalls in cast/hookset/net art.

**Topher's answers 2026-12-20 (late):** (A) "the little pier" = the narrow island-drop spit the angler stands on (`sockets_note.stance_pier` [-3.0, 0.3, -1.0]); the pond's near lantern goes beside it. (B) For now put each area-exit sign all the way at the map edge, on the north side of the road. (C) OK to queue everything above as crew work, keep Tomato AND MSI busy (small jobs to MSI). House radio: "much better spot" (OK). Green overalls: he never saw them (the sheets in question are the cast/hookset/net art; stays an open question, not a bug).
- **Later project (Topher 2026-12-20, NOT scheduled):** replace click-the-sign travel with **walking off the map edge into the next area** (seamless transfer); later still, **connector zones between fishing areas** where the player can catch insects etc. Signs at the edge are the stepping stone; do not build the edge transfer until Topher asks.
- **Claude did directly (assets, not crew):** `signpost_w.glb` (mirror) + `display_rack.glb` rebuilt with procedural rods, committed to main, suite 657/0. Queue `playtest-1220` below.

## 2026-12-20 (Claude takes over orchestration from Antigravity — Topher's call)
- **State at takeover:** `main` = `origin/main` = `bc9a259` (omnipart-props `b81834e`, 657/0, + my `tools/crew-check` fix). Crew idle, machine lock free, Qwen4 on `:8083` untouched. Handoff docs: `docs/design/2026-12-20-antigravity-asset-pipeline-handoff.md` (prop pipeline, now Claude-run end to end, no handoff needed).
- **`tools/crew-check` leak noise FIXED and pushed (`bc9a259`):** the exit-time Godot `PagedAllocator` / shader / RID "leaked at exit" lines are ignored (3 exact message shapes, tests in `tools/tests/test_crew_check.py`); every other `ERROR:`/`SCRIPT ERROR` still fails. A scenario with no `EVAL` step still fails "no JSON verdict" by design: look-only scenarios run with plain `tools/gshot`.
- **Brief rule from Antigravity's run (keep):** red-test jobs use `test -f <test_file>` + `review: false` (not `test:<file>`), otherwise the agent blocks with NEEDS on the expected red failure.
- **Open small items (none started; each needs Topher's OK to schedule):** (a) stream2 lanterns just outside the spawn/signpost camera frame; (b) pond near lantern overlaps cattails; (c) `display_rack` rods wobbly (needs a Colab OmniPart regenerate, on hold per Topher); (d) leftover crew flag `wire-radio-b/radio-wire-frames` `needs-orchestrator` (frames job only; the radio wiring is merged, harmless); (e) assemblies in `assets-src/models/{trail_lantern,signpost,display_rack}/` stay untracked on purpose (private paths); `ph_radio_a_tb.*` untracked, Topher decides.

## 2026-12-20 (OmniPart props installed & wiring queued — Antigravity orchestrator)
- **Handoff read:** `docs/design/2026-12-20-antigravity-asset-pipeline-handoff.md` (committed `545d319` on top of `2edd3cc`). New CPU-only multi-part prop pipeline: `tools/part-masks` -> Colab OmniPart (Claude) -> `tools/part-prep` -> `tools/part-crafter` (0 errors, geometric critic built in).
- **Topher approved installing the three OmniPart props (2026-12-20):** reviewed `tenkara-reference/review/2026-12-20-omnipart-assemblies/` (`trail_lantern`, `signpost`, `display_rack`; all 3 sheets opened). Known flaws noted for later polish: minor pale lumps on `trail_lantern` glass faces, wobbly/slightly forked rods + thin top crossbar on `display_rack`, painterly textures on all three.
- **Installed to `game/assets/models/` and imported in Godot:** `trail_lantern.glb` (7498 tris, 2.20 m, parts `post` + `lantern_body`, socket `light_origin`), `signpost.glb` (5000 tris, 2.10 m, parts `post` + `arrow_board`, socket `board_front`), `display_rack.glb` (8997 tris, 1.78 m, parts `rack_frame` + `rod0..rod3`, socket `front_center`). Untracked `assets-src/models/{trail_lantern,signpost,display_rack}/assembly.json` left untracked (they reference private `../tenkara-reference/` paths). Untracked `ph_radio_a_tb.*` left alone.
- **Crew milestone `omnipart-props` MERGED to `main` (Topher OK 2026-12-20; suite `657/0` on `main`):** 10/10 jobs merged (`msi` ran `signpost-model-test`, `signpost-model-impl`, `fix-town-exits-test` in parallel with `tomato` on the 3 area pairs + frames). Report: `crew/reports/omnipart-props.md`. Frames: `tenkara-reference/review/2026-12-20-omnipart-in-game/` (all 4 opened).
  - `AreaBase._build_signposts` optional `"model"` GLB support (keeps BoxMesh fallback when omitted).
  - `data/areas/stream2.json`: `signpost.glb` on `to_town`, 2× `trail_lantern.glb`, 1× `display_rack.glb`.
  - `data/areas/circumference_pond.json`: `signpost.glb` on `to_town`, 2× `trail_lantern.glb` + warm lights.
  - `data/areas/town.json`: `signpost.glb` on `exit_W`/`exit_E`, 2× `trail_lantern.glb` + warm lights, 1× `display_rack.glb` beside rod shop `L4`.
  - `tests/test_town_exits.gd` updated for GLB signpost nodes on `exit_W`/`exit_E`. `data/areas/player_house.json` untouched.
  - **Tool note for Claude (`tools/`):** `tools/crew-check gshot` fails any `stream2` scenario (including `look_stream2.json`) due to benign Godot exit-time `PagedAllocator` / RID / shader leak `ERROR:` lines; whitelist or flush before quit.
  - **Minor visual follow-ups:** stream2 spawn/signpost frames have the new lanterns just outside the camera edge; pond near lantern slightly overlaps cattails; `display_rack` rods remain slightly wobbly from OmniPart 37×37 mask.

## 2026-12-19 evening (work order started — Antigravity orchestrator)
- **Topher confirmed evening work order:** (1) idle-chair fix (`144056`), (2) DOF (`144153`) + night-lighting (`143724`) look notes, (3) G3 NPC life content + forecast + house radio (draft WITH Topher), (4) verify evening handoff item 4 against `main`.
- **Idle-chair MERGED to `main` (Topher OK 2026-12-19):** `data/areas/circumference_pond.json` already had `"rot_y": 180` (measured `p_camp_chair.glb` backrest at local `z ≈ -0.34`, seat to `+0.39`), so `chair-impl` flipped `rot_y` to `0` (`tests/test_idle_chair.gd` red -> green on live scene geometry). Frames `tenkara-reference/review/2026-12-19-idle-chair/`. Report `crew/reports/idle-chair.md`.
- **Night-lighting r2 MERGED to `main` (Topher OK 2026-12-19; suite `623/0` on `main`):** `data/daylight.json` shuts `pool_light` off by `19.25` (spotlights 100% gone at `19:55`), keeps `20.5`/`20.75` `sun.energy: 0.06` so `test_sun_path` `test_08` (no shadow whip) stays green untouched, and retunes r2 moonlight to `sun 0.12 / ambient 0.55` at `0`/`21.5` (cool night, readable angler; r1 `0.22/0.72` overshot too bright). `tests/test_night_lighting.gd` isolates `Weather`. R1 frames `tenkara-reference/review/2026-12-19-night-lighting-r1/`, final clear r2 frames `tenkara-reference/review/2026-12-19-night-lighting-r2/` (all 5 opened). Report `crew/reports/night-lighting.md`. (Night `water.gdshader` glitter and `old_ranger` stream spot later fixed in `polish-1219`.)
- **G3 NPC life content + forecast + house radio MERGED to `main` (Topher OK 2026-12-19; suite `640/0` on `main`):** relationships, 7 rotating `week_events` (only today's in sheet), `spring`/`autumn` stories (only current season in sheet), today+tomorrow forecast + in-character sources, `player_house` radio placeholder on `ph_fly_tying_desk` + subtitle weather readout (`tenkara-reference/review/2026-12-19-house-radio-g3/`, both frames opened). Report `crew/reports/npc-life-g3.md`.
  - **Qwen3.5-2B G2 live gate (`tenkara-reference/review/2026-12-19-g3-live-gate/`, Strata paused & restarted cleanly, `:8083` verified):** **`liveliness`: alive 53% -> 89% (32/36), truth 92% -> 94% (34/36), alive AND truth 50% -> 89% (32/36), form 97% -> 100% (36/36)** (`0.23s` median, `127 tok/s`); `gauntlet20` `14 -> 16/20`; `truth_suite` default 20-case slice `19/20` (95%, `0.19s`). Hana now knows Dot & Old Wren (all `What do you think of ...?` pass). Minor polish later: tiny 2B fact bleed across neighbors, a couple `160`-token cutoffs, and `"I don't know much about gossip, but..."` false-positive fails.
- **2026-12-19 asset batches prepped (outside public repo in `tenkara-reference/ASSET-REQUESTS/`):**
  - **Props (`colab-batch-20261219/` + `20261219-colab-part-crafter-batch.md`):** cropped all 4 turnaround views for `trail_lantern`, `display_rack`, and `signpost`, plus draft `tools/part-crafter` `assembly.json` files (`trail_lantern_assembly.json` w/ swinging `lantern_body` pivot, `display_rack_assembly.json` w/ 4 procedural bamboo rods, `signpost_assembly.json` w/ swappable arrow board). Ready for Claude Colab TRELLIS run while Qwen4 stays live on `:8083`.
  - **Characters (`char-prep-20261219/` + `20261219-char-turnarounds-batch.md`):** sliced all 5 views (`front`, `front34`, `side`, `back34`, `back`) for `hana`, `dot1`, `old_wren`, and `anglerv3` (`anglerv3` `front34`/`side`/`back34` flipped horizontally to face screen-right; verified visually). Ready for Nano Banana `#FF00FF` animation strips → `tools/char-build`.
- **DOF (`144153`) MERGED to `main` (Topher OK 2026-12-19; suite `628/0` on `main`):** `data/look.json` (`dof_amount 0.7 -> 0.24`, `dof_far_transition 1.2 -> 6.0`), wider outdoor `dof_band_far_m` / `dof_idle_band_far_m` / `dof_far_transition` (`circumference_pond`, `stream2`, `town`). Frames `tenkara-reference/review/2026-12-19-dof-tune/` (both opened). Report `crew/reports/dof-tune.md`.
- **House radio B MERGED to `main` (`ea84964`, Topher OK 2026-12-19):** winner **`ph_radio_b` only** kept (`ph_radio_a` dropped; comparison notes in `docs/art/look-notes/ph-radios-compare.md`, frames `tenkara-reference/review/2026-12-19-ph-radios-compare-ab/`). Tier A blendkit v3 (1460 tris, 6 mats): warm mid-brown cedar, brass bezel, backlit image-linked amber arch dial + red needle, dark-ringed brass knobs, rear horizontal vents + dark coiled cord. Report `crew/reports/ph-radios.md`.
- **`wire-radio-b` MERGED to `main` (Topher OK 2026-12-19; suite `642/0` on `main`):** replaced `PropRadio` placeholder box in `data/areas/player_house.json` with `res://game/assets/models/ph_radio_b.glb` + `tests/test_house_radio_mesh.gd` (2 new tests). Frames `tenkara-reference/review/2026-12-19-wire-radio-b/`, report `crew/reports/wire-radio-b.md`.
- **`polish-1219` (r1 + r2) MERGED to `main` (Topher OK 2026-12-19; suite `647/0` on `main`):** (1) Old Wren moved dry onto sand and off the angler's spawn sightline (`stream2.json` `npc_overrides.old_ranger.pos: [0.4, 0.25, 6.0]`), (2) `ph_radio_b` rotated `rot_y: -90` facing left toward the room/angler (`player_house.json`), (3) `water.gdshader` `daylight_mul` driven by `SceneLook.water_daylight_mul(hour)` (calm dark midnight water, intact `05:30` dawn shimmer), (4) slanted diagonal rain streaks (`angle_min/max = -19.0`, `0.018×0.50`, alpha `0.40`; **`weather-frame-check.py` EXIT=0, `6/6 ok`, rain `1.63%`**). 5 new tests in `tests/test_polish_1219.gd`. Frames `tenkara-reference/review/2026-12-19-polish-1219{,-r2}/`, notes `docs/art/look-notes/polish-1219.md`, report `crew/reports/polish-1219.md`.
- **Model-generation decision `[Topher 2026-12-19]`:** use **Colab** (TRELLIS + pixelify) for generating 3D models going forward so Qwen4 stays free on `:8083` to run code/data/test jobs simultaneously. (Head-to-head finding from `ph_radio_a_tb`: Colab nails organic rounded silhouettes, while pixelify texture baking can blur crisp patterns/dark backs — keep that in mind for hero props with dials/grilles.)
- **`tools/part-crafter` BUILT & TESTED on `main` `[Topher 2026-12-19]`:** multi-part 3D prop assembly crew tool (CPU + headless Blender 5.3, zero GPU contention with Qwen4). Combines Colab TRELLIS `.glb` bases with crisp procedural primitives/panels, resolves `attach_to` anchors/sockets, checks AABB seam gaps, preserves named animation pivots (`merge: false`), merges `.source.json` provenance, renders 6-view sheet, installs to `game/assets/models/`. **88/88 `tools/tests/` pass** (6 new in `tools/tests/test_part_crafter.py`); visual smoke test (`pc_smoke_lantern_post`: stone base + cedar post + iron arm/ring + swinging lantern pivot + Closest-filtered fish signboard + real `ph_radio_b.glb`) opened at `tenkara-reference/review/2026-12-19-part-crafter-smoke/out/pc_smoke_lantern_post_sheet.png` (0 warnings/errors, all seams `<= 0.01 m`). Redundant `crew/queue/part-crafter/` removed. Characters STAY 2D `Sprite3D` (`tools/char-build`). Spec `docs/design/2026-12-19-part-crafter.md`. Docs updated in `DESIGN.md`, `AGENTS.md`, `research/art-pipelines.md`.
- **Verified against handoff:** `main` = `origin/main` = `393751b` (before evening commits, clean); `:8083` serving `qwen4-swift-35b-a3b-iq3_xxs` (256K + vision); crew lock free, `tomato` idle (not paused under `npc-spirit`). `crew/npc-trials/integration` branch no longer exists (already merged per below). Evening handoff item 4 (`dev-time-skip`, `weather-streak-caps`, `fish-market-install`, `npc-chat-enter`, `hud-topbar-scale`) already has specs and was merged in `logic-1218` + `fish-market` (verified `data/weather.json` streaks, `data/areas/fish_market.json`, `town.json` L12). Leftover crew flags: `fight-cues/notes-frames-fix` (`blocked`), `fish-market/fm-frames-fix` (`needs-orchestrator`), older `m10c`/`m27` entries.

## 2026-12-19 evening (day-1218 MERGED; orchestration handed off)
- **Topher OK'd the merge:** `play/day-1218-on-main` merged `--no-ff` into main as `d74c437`, suite **619/0** (`tools/run-tests`), pushed. Contains angler tone/hands fixes + shoji day/night window light. Topher had NOT played it before saying merge; green-overalls (cast/hookset/net sheets) and "window bright at 20:37" re-check are still open and now live on main.
- **Still open:** idle chair faces the bank (`144056`, crew job: data `rot_y` at `camp_chair`); DOF too strong (`144153`); moonlight pools / dark angler at night (`143724`); G3 NPC life content + forecast + house radio (draft WITH Topher); weather refinement (tilt rain streaks, snow density); pond outlet valley walls smooth/straight.
- **Handoff:** `docs/design/2026-12-19-evening-handoff-prompt.md` (supersedes the 00:10 one). A separate session will do local-model work; Qwen4 service must be stopped for any other-model eval and restarted after.

## 2026-12-19 late afternoon (weather MERGED, look fixes, housekeeping, day-1218 play build)
- **Weather visuals MERGED to main `7741758`** (Topher approved frames; "refine later": rain streaks vertical, snow sparse-ish, pond foreground streaks soft).
- **Look fixes (Claude-owned, on main, suite 616/0):** player-house doorway slab `wall_n_shoji` removed (`build_house.py` -> GLB, byte-identical rebuild first); pond outlet: inlet stream now cuts through the north hill to the block edge (`pond_terrain.py` outlet block, `build_final.py`, `terrain-bake`, water rect min_z -21, `terrain-check` 88/88). Frames: `tenkara-reference/review/2026-12-19-look-fixes/`; scenario `tests/scenarios/pond_outlet.json`. Idle-chair-faces-bank (`144056`) NOT done: crew job (data `rot_y`).
- **Housekeeping:** 320 merged `crew/*` local branches deleted (31 left: 28 unmerged + 3 checked out), stale worktree pruned, `git gc`.
- **day-1218 play build:** `play/day-1218-on-main` = `crew/day-1218/integration` + main, clean merge, suite **619/0**. Launcher `bash ~/Games/vibes/tm-play-day1218/tools/launch.sh`. Still unplayed; merge needs Topher's OK. Green-overalls question open.

## 2026-12-19 afternoon (weather visuals: built, awaiting Topher's eyes)
- `crew/weather-visuals/integration` (b3c3e5c+): tint now applies on a paused clock, rain streaks + snow flakes visible at game resolution, fog pale/heavy, HUD icons. Suite 616/0. NOT merged: needs Topher's OK after he views `tenkara-reference/review/2026-12-19-weather/` (7 frames, all opened by me).
- Root causes of the first "invisible" build: `weather_fx.apply` sat behind the hour-unchanged early return; sub-pixel particle quads. Gate `tools/weather-frame-check.py` (tint >=6% darker than clear; particle specks vs overcast, window +0.08pp..2.4pp). Particle sizes took two rounds (slabs/bubbles first).
- Known: rain streaks are vertical billboards (reviewer wanted velocity alignment; parked); pond_rain has a few soft wide foreground streaks.

## 2026-12-19 morning (npc-spirit closed out)
- **MERGED to main `d4f8b1a`:** `crew/npc-spirit/integration` (Topher OK 2026-12-19). Suite **603/0** (`tools/run-tests`) + 44 NPC Python tests.
  Cozy prompt (2-4 short sentences, ~40-70 words, always finish the last sentence, never invent named people/shops/fish/places;
  `max_tokens` 160 stays as the ceiling), "hot spots" label, G1 integer-hour + direct-denial fixes, form caps **130 words / 9 sentences**
  (Topher's call after r3: 22 of 108 truth fails were length-only; replies run 100-129 words regardless of the 40-70 ask). Report `crew/reports/npc-spirit.md`.
- **G2 eval (Qwen3.5-2B, 2B server only, Qwen4 stopped for the run; speed ~145 tok/s):** truth108 r1 93 -> r2 18 (caps blown) -> r3 75 -> **r4 94**;
  gauntlet20 16 -> 10 -> 11 -> **14**; liveliness r4 alive 53%, truth 92%, alive AND truth 50%, form 97% (r3 alive 67% / both 64%: single-sample noise).
  Bars truth >= 93 met; gauntlet >= 16 and alive+truth >= 70% NOT met. Topher: move on, polish later. Reply files `tenkara-reference/review/2026-12-18-g2-*` and `2026-12-19-g2-*-r3/r4`.
- **Known NPC gaps (polish later):** Hana says "I don't know who Dot/Old Wren is" (no NPC material about each other = G3 life content); gauntlet20 misses are forbidden words/invented facts (dragon, tuna, stonefly).
- **Process (Topher 2026-12-19):** stop the Qwen4 Strata service before any 2B/other-model eval, restart it afterwards.
- **Found:** a `weather-visuals` queue (`crew/queue/weather-visuals/01-05`, started 00:48 by an earlier orchestrator, never recorded here) is stuck: `fx-tests` blocked (red-test job's check) and `fx-icons` needs-orchestrator (cloud reviewer wants cloud/rain/ray fixes). `fx-core/wire/frames` queued. Being picked up now.

## Current state (2026-12-16)

- **2026-12-15 research ingest + design brainstorm (docs only, nothing built):** 12 Gemini dossiers
  (Drive "Game Dev") digested into `research/` (README index; raw copies outside the repo in
  `../tenkara-reference/research/`). Spec `docs/design/2026-12-15-research-ingest-design.md`.
  Decisions now in DESIGN `[Topher 2026-12-15]`:
  - **Living world** (DESIGN Systems rules): per-species **stock** per water (release
    `+0.08 × (1 − s)²`, keep `−0.055 × s`, valuable fish start low), **drift** toward start while away
    (half-life 2 game days, frozen while present), **bite share** = stock × season (early/mid/late) ×
    time-of-day × weather weights, **clock** 42 s per game hour + 14-day seasons + wake 5 AM / sleep
    2 AM, **market hours** ~6 AM–6/7 PM + later late-night fishmonger, no spoilage, **weather-driven
    snow** + option-B seasonal art. Trophy fish get their own rule set (later).
  - **Idle fishing stays**, default policy now **keep**, stock effect ¼.
  - **Fish-loss trials:** barbless hook slip, rod–line triangle (60°–120°), weaker hookset on mistime,
    with in-world fight cues + rod/line upgrade.
  - **Gear as stats:** tiers raise stats, rod types add tradeoffs, all gear has stats, carry gear
    raises limits; stat list = separate design pass.
  - **Steam is the eventual target**; non-commercial-model assets are placeholders; provenance list
    from now on; **music is happening**; audio licensing rule (no shipped AI audio).
  - Rejected from research: LFM3 switch, research lighting preset (already solved), per-fish
    hook-shyness / per-pool pressure (stock covers it). Kokoro stays.
- **`main` = latest pushed commit** (code main = `6d5d858` rod-line-v2 + stock-labels merge, **470/0** verified on main
  2026-12-16 evening). Working tree clean.
- **2026-12-16 Topher (process): the Qwen4 crew does the work.** Orchestrators (Claude, Gemini) do not fix code,
  data, tests or look notes themselves — tuning after a playtest, reviewer points, wrong notes and small bugs go
  to the crew as jobs or `crew followup`. Orchestrators write specs, queues, MASTER and research digests.
- **2026-12-16 Topher decisions (NPCs, after the Gemini NPC-model dossier, `research/npc-models.md`):**
  **NPCs must feel alive** — unscripted questions are wanted; they can tell a story about their week
  and gossip about other townsfolk, while staying truthful about the world; the conversation UI needs
  its own pass later. Try **Raon with thinking ON**; Raon's llama.cpp **fork is "no bueno"** for
  shipping; gauntlet **IBM Granite 4.2 3B** and **Qwen3.5-2B**. **Stock labels approved:** Thriving /
  Steady / Sparse next to caught fish in the Journal, and NPCs mention them.
- **2026-12-16 Topher decisions (evening):** J1 + npc-dedupe merged ("default"); market close stays
  **7 PM**; Gemini `pond_shiner` sheet becomes **species 33 Pond Shiner**; **trophy fish sell one tier up**;
  Gemini swim batch 2 (16 fish) prompt wanted (`docs/art/prompts/2026-12-16-gemini-swim-batch-2.md`);
  gear workshop later; Claude may use the GPU for the live NPC suite.
- **`living-world-core` MERGED 2026-12-16 (`b77a326`, Topher played it: "felt fine", said continue)** from
  `crew/living-world-core/integration` @ `f1c77a9`. **Two known bugs merged as-is (Topher's call), FIXED by `lw-core-fix` `cffe340` 2026-12-16:** (1) 2 AM auto-sleep double-advances the day (midnight already
  rolled it; `Clock.apply_sleep` rolls again; `test_living_world_clock.gd:226` enshrines it); (2)
  `Ecology.from_dict` replaces start stocks, so a species missing from a save's blob reads stock 0 forever
  (blocks new roster species on post-merge saves; must merge saved over start). Minor: drift counts whole
  calendar days (`Clock.day` int). Details:** full suite **386/0** in
  `~/Games/vibes/tm-crew/_integration` (from 358/0). Crew 1h50, 5 merged + 3 superseded fixups.
  - Clock/look (files `clock.gd`, `area_base.gd`, `world/scene_look.gd`, `data/tuning.json`,
    `data/daylight.json`): `day_length_seconds` 1008 (42 s/game hour), `days_per_season` 14,
    start/wake 5.0, drowsy 1.0, sleep 2.0, latest_wake 7.0; `Clock.wake_hour_for/is_drowsy/apply_sleep`;
    clock ticks in play (`AreaBase._process`, frozen when paused/modal); crossing into [2,5) sleep →
    `apply_sleep` (auto-sleep at 2 → wake 7), `current_area_id = "player_house"`, spawn house, autosave,
    travel to player_house; hour-keyed `data/daylight.json` blended by SceneLook (night dark/cool, dawn
    warm, midday bright), interiors unchanged.
  - Stock/bite (files `ecology.gd`, `fishing.gd`, `save.gd`, `game.gd`, `world/idle.gd`, `autoplay.gd`,
    `data/species.json`, `data/areas/stream2.json`, `circumference_pond.json`): stock per area/species
    from `species_stock` (iwana .65, ayu .55, kajika .60, yamame .50, amago .45, sakuramasu .30;
    pond minnow .70, crucian .60, bluegill .55, carp .35; trophies still window-based); `bite` blocks
    for 12 existing species per `docs/design/2026-12-15-fish-roster-32.md`; release `+.08*(1-s)^2`,
    keep `-.055*s` (idle ×`ecology_idle_stock_mul` 0.25); drift toward start half-life 2 game days
    when away, frozen while present; `Fishing.bite_weight` = stock × season × time × weather
    (weather 1.0 unless `weather_enabled`); pick shares; overall bite rate no longer multiplied by
    ecology; save `CURRENT_VERSION=2` with `"ecology"` blob + v1 migration; `new_season` no longer
    regrows. `species_caps` + old species fields kept for existing tests.
  - Frames: `~/Games/vibes/tenkara-reference/review/2026-12-15-living-world-day-night/` (4 opened by
    orchestrator: 06:00 dawn, 12:00 midday, 18:00 dusk, 00:00 night; HUD sun/moon icon) + look note
    `docs/art/look-notes/living-world-clock.md`; scenario `tests/scenarios/living_world_day_night.json`.
    Rough edges: WaterMist never clears at midday (built regardless of hour); dawn warmth subtle; dusk
    reads overcast not golden; night water glitter too bright/busy, near bank brighter than water, white
    aim arc brightest thing; small pale blob upper-left treeline at night.
- **20 new fish sprites DONE (2026-12-15):** NB3 batch 2 (accuracy/web-search prompts) → 4 sheets in
  `art/incoming/sheet_fish_{stream,pond}_{a,b}_v1.jpeg`, chopped with `--pixel-width` 9/7/10 into
  `game/assets/fish/` (160×80 RGBA, 28–30 colours, 125–142 art px), contact sheet
  `art/review/fish_batch2_contact.png` (opened: all 20 distinct, facing left), committed `68d3a1b`.
  **In `data/species.json` since fish-roster-32 (2026-12-16)** — was: roster data job next (names/bite tables/stock in
  `docs/design/2026-12-15-fish-roster-32.md`).
- **m28 player house interior merged (2026-12-15):** real Cedar Town player house wired. Shell
  `player_house_interior.glb` (embedded 64 px tiles; nearest filter) + 12 `ph_*` TRELLIS furniture GLBs
  + 7 `ph_card_*` wall cards installed via `model-install --external` (all with `.source.json`).
  `area_base.gd` new interior data flags (default off): `walk_only` floors/decks, `collider_only`
  walls/blocked boxes, props `snap_ground: false`, props `alpha_scissor`, area `pixel_textures`.
  `data/areas/player_house.json` (decks 0.0/0.18/0.36/0.46/0.54, irori pit blocked at -0.14 with kettle at
  -0.14, bounds, 90° room-2 camera zone at x 0.5..4.3 / z -10.55..-5.3, 5 warm OmniLights, 12 furniture + 7
  cards, exit door → town HOUSE door), `game/scenes/player_house.tscn`, town `HOUSE` lot now opens
  "Player House" (no more `test_interior`/Test House). Tests `tests/test_player_house.gd` (590 lines) +
  updated `test_interiors.gd`/`test_area_reachability.gd`. Review frames
  `~/Games/vibes/tenkara-reference/review/2026-12-15-m28-player-house/` (6 opened by orchestrator; yaws
  0 → 47.5 mid-blend → 90 → 0), look note `docs/art/look-notes/m28-player-house.md`, scenario
  `tests/scenarios/m28_player_house_walk.json`. Crew 1h03 (5 jobs, 4 merged + 1 superseded test fixup;
  impl accepted by orchestrator after author fixed all 3 review points in snapshot: removed test shim,
  added irori pit height, clamped wall colliders). Rough edges: dark DOF blobs from near-camera beams /
  cut-away east wall in every frame (room-2 camera sits outside east wall, left third dark smear); frame
  05 futon blocks angler legs + scroll edge-on; fish-print card reads as floating tilted oval at 90°;
  interior context hint says "B shop" in the player house (generic no-lanes hint; shop opens anywhere);
  frame 01/06 left ~40% near-black; plaster crackle slightly dirty-white. Topher will live-play before
  living-world starts.
- **`save-fix` merged (2026-12-15, first audit fix):** `Save.DEFAULT_SLOT := 0`; pause-menu Save now
  writes slot 0 (the slot title Continue checks/reads — previously wrote 1, so Continue never appeared);
  `Game.autosave()` writes slot 0; `Game.should_autosave_travel(from, to)` (false from/to title, empty
  source) gates `Game.travel_to`, which autosaves before every in-play scene change. Tests
  `tests/test_save_slot.gd` (5). Crew 7 min, 2 merged + 1 superseded (reviewer fixup to the test's
  static/instance dispatch). Not yet live-played by Topher (title Continue + travel autosave).
- **`fish-mouse-steer` MERGED 2026-12-16 (`7d79a98`)**: Topher played the A/B and chose **relative**
  (captured mouse swing) as the default; screen-absolute stays as a pause-menu toggle, label now names the
  mode in use. Fish-loss trials / fight cues are unblocked.
- **Tests: 453 passed / 0 failed on main** (`godot --headless --path . -s tests/run_tests.gd`; run
  `--import` first on a fresh checkout or new `class_name` scripts).
- **Order approved (Topher 2026-12-15)** — in "Planned queue" below; includes audit finds: night has no
  time-of-day look (living-world needs it), ~60 TRELLIS props uninstalled, 7/12 animated fish unused
  (J1), Dot/Hana share one Kokoro voice, gamepad never play-tested.
- **Playable loop verified (automated):** title → Cedar Town → `stream2` (Old Ranger) → drift → catch →
  return → sell to Hana; and title → town → east exit → Circumference Pond → catch → sell. 2 seasons
  (spring/autumn), 12 species, 3 townspeople (Hana market, Dot tackle, Old Ranger), 6 lanes in
  Circumference Pond.
- **fish-feel-fix merged (after Topher's first live playtest 2026-12-15):** water-aware fight lateral
  bounds at strike (per-side scan of `is_in_water` with 0.25 m bank margin; fish turns at the visible
  bank; shadow x == hook_origin.x + fish_x and gauge sign == visual dx every frame across flips, incl.
  near-bank Circumference Pond); HUD `Line Out` meter (line_out/limit, green<=0.5/amber<=0.8/red>0.8,
  drains when opposing); upper SURGE banner now "SURGE! Ease rod to center!" matching bottom hint.
  Tests `tests/test_fight_visual_sync.gd` + `tests/test_fight_hud_feedback.gd`; refreshed 6 frames
  (`~/Games/vibes/tenkara-reference/review/2026-12-15-fish-feel/`, values 0 -> 0.286 same-dir -> 0.177
  reeling; look note updated). Rough edges: empty Line Out bed looks green/full at a glance (fill
  subtle until ~25%), markers still small, centered knob hides center tick; escape-message wording
  oddity "broke on a Tippet!" observed. Crew 54 min; bounds fix snapshot accepted after unit tests
  verified.
- **fish-feel merged:** directional fight bar + real fish braking (design approved by Topher 2026-12-15,
  spec in DESIGN.md "Fight"): `FightPanel/VBox/StruggleTrack` with gold rod knob following `rod_angle`
  1:1 and teal fish marker = normalized signed `fish_velocity` (red on surge), above existing tension/
  stamina bars. Physics: velocity easing tau 0.25 s; full opposite rod = 0.35x nominal speed, centered
  0.85x, same-direction 1.30x, surge 1.5x; `fish_x` and line-out follow actual velocity; `get_fish_pull()`
  on FishingFight/Fishing; tuning keys `fight_opposite/center/same_dir/speed_mul`, `fight_surge_speed_mul`,
  `fight_velocity_tau_s`. Fail rules unchanged (snap 0.55 s, line-out, +1/+2 tier). Tests
  `tests/test_fight_feel.gd` + `tests/test_fight_hud_bar.gd`; review frames
  `~/Games/vibes/tenkara-reference/review/2026-12-15-fish-feel/` (5 opened, pulls 0.69->0.44->0.37
  opposing, 0.88 same-dir, 0.58 red surge); look note `docs/art/look-notes/fish-feel.md`.
  Rough edges flagged: track/markers small & dark at 1280x720, centered rod knob hides center tick,
  knob+marker crowd track ends at +/-1, surge banner replaces the control hint. Crew 50 min, 5 merged
  + 1 superseded fix (all solo jobs on Tomato).
- **npc-facts-dialogue merged:** FactSheet now fills from game data for all NPCs (species/lanes/hot
  lanes/trophies/hatch windows with minutes/per-water active hatches + matching flies/shop items/tier
  prices/most-valuable fish/Journal biggest-any+latest+total/trophy caught). Journal gained `total()`,
  `biggest_any()`, `latest()`. Richer `data/npc/*.json`: personas, 3 greetings, 4 suggested chips, 3
  personal facts each; AskPanel shows per-NPC chips + greeting (subtitles/TTS); NpcClient offline
  replies cover personal/trophy/best-time/hot-lanes/species/rods/sell/tier/biggest; decimal
  sentence-split bug fixed (3.9m/31.5 stay whole for subtitles/Kokoro); FactSheet `_pond_area()` skips
  heightmap sidecars. Truth suite rebuilt: 108 cases (18 Q × 2 seasons × 3 NPCs) with derived `must`
  keywords + alien forbidden list. Review frames:
  `~/Games/vibes/tenkara-reference/review/2026-12-15-npc-dialogue-fun/` (6 frames opened; look note
  `docs/art/look-notes/npc-dialogue-fun.md`). Crew run 2h11 (13 merged + 2 superseded fixups; msi on 6
  jobs before the solo-Tomato rule). Live Raon-1 Nano: held-out 10/10, game gauntlet 7/8 (old Wren
  tackle-shop case), truth suite 106/108 with strict must (2 misses: Dot "Where's the hot water?" said
  I don't know spring+autumn). Kokoro rendered Hana/Dot/Wren lines cleanly (3.33/4.91/7.17 s @24 kHz).
  Rough edges: player-facing prose needs Topher's edit pass; greeting appears twice (panel + subtitle);
  town dialogue frames 03–04 heavily blurred/no NPC visible; Mirror Pond vs live Circumference Pond
  naming still coexists; Dot hot-water miss above.
- **angler-v2 merged:** Nano Banana angler (128×128, ppu 64, cell 2.0 m world) replaces the blocky
  64×64 npc-sprite angler. 19 remaining magenta strips chopped (cast 12, hookset 4, net 5 views), 250
  frames total across 8 anims × 5 views; normalized per sheet to 112 px content height (1.75 m),
  feet row 126, torso centred; 40-colour per-character palette (mkpalette → Aseprite/sprite-kit snap);
  `manifest.json` cell [128,128], anchor [64,127], ppu 64, full `hand_r` per anim/view/frame; wired
  through `CharacterSprite` unchanged. Generic `tools/char-build` (chop/normalize/palette/manifest/all)
  + `tools/char-snap.lua` + Python/GDScript tests are reusable for NPC Nano Banana builds.
  Review frames: `~/Games/vibes/tenkara-reference/review/2026-12-14-angler-v2/` (17 frames + gifs).
  Rough edges: `hand_r` floats above the drawn hand in cast_front f4, net_side f2 and slightly
  run_side f2 (small gaps in fight/cast side); cast/hookset/net source sheets are noticeably darker.
- **m27 merged:** camera zones (box → yaw_deg, blend_s, 0.25 m hysteresis), interior scene support
  (`room_scene`, `decks`, `max_step_m`, per-area `occlusion_screen_fraction`), cam-relative input with
  hold-latch, doors schema, `test_interior` fixture + tests + gshot scenario.
- **Crew repo `~/Projects/crew`:** 216/216 tests pass in package form; `crew watch` notifies desktop on
  hand-off/run end. **Solo crew jobs go to Tomato** (msi is slow; use msi only for real parallel fill,
  Topher 2026-12-15; saved in memory).
- **Human playtest status:** Topher played the `fish-feel` rework live on 2026-12-15: 1:1 rod knob,
  opposing brake and surge red started right; flagged fish shadow/gauge direction disconnect, hidden
  line-out loss, and missing "center" in the upper surge banner. `fish-feel-fix` addresses those
  (merged `20eb40e`); second live test pending.
- **Known gaps (real):** fishing R4–R8 not built (R5 2D fish position/cover/footwork/camera still planned); fish-feel live feel unjudged; movement feel unjudged; fish-animation install
  contract undecided (11/12 species animated in sprite-kit, 7 merged to `out/`); NPC sprites still old
  64px npc-sprite (faceless); NPC dialogue rough edges above; angler v2 `hand_r` / tone rough edges
  above; look placeholders (ground texture noise, outer terrain skirt → fog); m28 real player-house
  interior not wired yet.

## Completed milestones (history — newest first)

| Milestone | Date | Outcome |
|---|---|---|
| **trophy-price** | 2026-12-16 | `61df8b4`; trophy species sell one tier up (`Economy.tier_price` static + `base_price(species_id)`; koi 320, Old Cedar Char 140; unknown species fall back to the fish's own tier — orchestrator patch); FactSheet most-valuable price uses the same rule; Hana states "Trophy fish (...) sell one tier up." New `tests/test_trophy_price.gd`. 436/0. Crew 8m, 0 fixups. Found by the live truth rerun (fact said 320, market paid 140). |
| **pond-shiner-33** | 2026-12-16 | `729d2f8`; `fish_shiner_t1` Pond Shiner (tier 1, 8–20 cm, pond stock 0.50, dusk riser) per `docs/design/2026-12-16-pond-shiner-33.md`; still = Gemini frame 0 centred on 160×80, swim strip via MAP.json (17 swim species). New `tests/test_fish_shiner_33.gd`. 431/0. Crew 13m, 1 fixup (granted swim count 16→17). |
| **npc-dedupe** | 2026-12-16 | `7483c41`; NPC line shown once (panel while open, subtitle after close). `tests/test_npc_dedupe.gd`. Frames `review/2026-12-16-npc-dedupe/`. |
| **j1-swim-install** | 2026-12-16 | `21ba80d`; swim strips 176×104 + json, `tools/swim-pack`, `Game.get_species_swim`, `SwimIcon` on catch card + notebook (stills padded to the frame geometry: Containers reset node scale — orchestrator fix). 16 species animated. Frames `review/2026-12-16-j1-swim/`. 423/0 with dedupe. |
| **npc truth rerun** | 2026-12-16 | `3c029a1`; live Raon on 32-species sheets: heldout 10/10, game 7/8, truth 103/108 → generator fixes (roster fish in the name universe; alien words inside real names no longer forbidden; town fly questions accept matching flies). Real misses: Dot hot water ×2 (same as 12-15), Hana listed pond insects as pond fish (the earlier "×3" counted the game-gauntlet Wren tackle-shop case). Rerun after shiner + trophy: heldout 10/10, game 7/8, **truth 104/108** — Dot hot water ×2, and both new misses are "What lives in Circumference Pond?" (15-fish list: one answer ran 63 words / 4 sentences, Hana again named insects). |
| **living-world-economy** | 2026-12-16 | `345738d`; `market_hours` {open 6, close 19} in `data/npc/fishmonger.json` (close = orchestrator default 7 PM, still Topher's call), `Economy.is_market_open/format_12h`, fish-market counter refuses sales when shut ("The market is closed. Hana opens at 6 AM.", Sell All disabled; Dot unaffected), Hana's fact sheet states her hours, `Idle.start` default keep, CatchPanel "Sells for N coins."; keybot sleeps through the real bed path when the market is shut. Frames `review/2026-12-16-living-world-economy/` (3, opened: clean). 405/0. Crew 34m, 1 fixup (old market test sold at 5 AM start — granted NEEDS to set 10 AM). |
| **fish-roster-32** | 2026-12-16 | `d723155`; 32 species in `data/species.json` (20 new: data + bite blocks + preferred flies per `docs/design/2026-12-15-fish-roster-32.md`; names corrected Oikawa=Pale Chub, Tamoroko=Gudgeon, Aburahaya=Fat Minnow); stream2 `species_stock` 16, pond 14 (species_caps untouched, legacy); FactSheet species-per-water = species_stock + trophy (fixes sakuramasu unknown to NPCs; most-valuable tie → trophy, still koi). New `tests/test_fish_roster_32.gd`. 396/0. Crew 34m, 2 fixups (test state hygiene; old stock-size test extended by granted NEEDS). **Live Raon truth suite NOT rerun** (fact sheets now longer: 16–17 species per water) — rerun on a day session. |
| **lw-core-fix** | 2026-12-16 | `cffe340`; `Clock.apply_sleep` rolls the day only for a pre-midnight bed (2 AM auto-sleep no longer skips a day); `Ecology.from_dict` overlays saved stock on starting stock (species missing from a save keep their start). New `tests/test_lw_core_fix.gd`. 388/0. Crew 4m. Merged overnight under Topher's 2026-12-16 "keep working" mandate. |
| **living-world-core** | 2026-12-16 | `b77a326`; clock 42 s/game h, 14-day seasons, wake 5 / drowsy 1 / 2 AM auto-sleep → player_house + autosave, clock freezes in pause/modals; hour-keyed day/night look (`data/daylight.json`); stock/drift/bite-share ecology (release +.08(1-s)², keep −.055s, idle ×0.25, drift half-life 2 days); bite blocks for 12 species, sakuramasu in stream2; save v2 + v1 migration. 386/0. Crew 1h50. Known bugs → `lw-core-fix`. |
| **m28 player house interior** | 2026-12-15 | `3f125ee`; shell + 12 furniture + 7 cards installed; interior flags walk_only/collider_only/snap_ground/alpha_scissor/pixel_textures; `player_house` area/scene, town HOUSE door wired; 6 review frames + look note; `tests/test_player_house.gd`. 358/0. Crew 1h03. |
| **save-fix** | 2026-12-15 | `158770d`; `Save.DEFAULT_SLOT=0`; pause Save slot 0 (was 1 while title Continue reads 0); `Game.autosave()` + `should_autosave_travel` gating `travel_to` (no autosave from/to title); `tests/test_save_slot.gd` (5 tests). 351/0. |
| **fish-feel-fix** | 2026-12-15 | `20eb40e`; water-mask fight lateral bounds (shadow/gauge sign sync incl. pond near-bank), HUD Line Out meter, surge-to-center banner, 2 new test files, refreshed review frames/look note. 346/0. |
| **fish-feel** | 2026-12-15 | `c32451f`; directional fight bar (1:1 gold rod knob, teal/red fish velocity marker) + braking physics (0.35/0.85/1.30x, surge 1.5x, tau 0.25s), 3 new tuning keys, review frames/look note. 340/0. |
| **npc-facts-dialogue** | 2026-12-15 | `21a6cd1`; data-driven FactSheet for all NPCs (species/lanes/trophies/hatches/active-by-water/shop/journal/most-valuable), Journal total/biggest_any/latest, richer personas + greetings + 4 NPC chips + personal facts, AskPanel greeting/chips, expanded offline replies, decimal sentence-split fix, pond sidecar fix, 108-case truth suite with must rules + alien forbidden, review scenario/look note. Live: heldout 10/10, game 7/8, truth 106/108. 328/0. |
| **angler-v2 sprites + char-build** | 2026-12-14 | `e4f0f58`; generic `tools/char-build` pipeline (chop/normalize/palette/manifest with Aseprite/sprite-kit), angler replaced with 250 normalized 128×128 `angler_v2` frames + 40-colour palette + manifest/hand_r, CharacterSprite wiring test, review scene + 17 gshot frames + look note. 310/0. |
| **m27 camera zones & interiors** | 2026-12-14 | `9fcf4cb` + fix `4e42ea2`; box→yaw camera zones with 0.25 m hysteresis, interior decks/doors/occlusion, cam-relative movement latch, `test_interior` fixture, tests + gshot scenario. 305/0. |
| **m26 Circumference Pond** | 2026-12-14 | `27d96d5`; installed pond terrain + camp chair, wired town east exit, shelved Mirror Pond, `target_spawn`, full-ring walk test, town trimmed to 884,639 prims. 295/0. |
| **m25 retire + sprint + light** | 2026-12-14 | `e5990c2`; deleted retired `stream`+`hub`, moved Dot/Old Ranger/species, Shift sprint (1.8×), visibility ranges, blur smear fix, asset fixes. 291/0. |
| m24b asset fixes & NPC dirs | 2026-12-13 | Reinstalled m23 fixes, cattail swap, Old Wren town directions. |
| m24 softlock & town light | 2026-12-13 | `stream2` P0 soft-lock fix, town morning light, tree shade/fade. |
| m23 town bridge & dressing | 2026-12-13 | Pond inlet footbridge, batches 4–6 dressing. |
| m22 main flow to Cedar Town | 2026-12-13 | Title → Cedar Town main flow; autoplay/keybot updated. |
| m21 barrier visuals | 2026-12-13 | Closed/reserved town exit signposts + props. |
| m20 tri cap 1M | 2026-12-13 | Per-scene triangle cap raised to 1,000,000. |
| m19 fish market NPC | 2026-12-13 | Hana at L12 market; sell-fish UI. |
| m18 town exits | 2026-12-13 | Cardinal exits, closed/reserved barriers, area-chain return signposts. |
| m17 bubble 40% | 2026-12-13 | Screen-space dithered occlusion cutout 40% ellipse in tuning. |
| m16 occlusion bubble | 2026-12-13 | Occlusion cutout shader. |
| m15 town tiles | 2026-12-12 | 64 px/m ground tile pass for Cedar Town. |
| m14 town buildings | 2026-12-12 | Real buildings on all 16 lots. |
| m13 town terrain | 2026-12-12 | Cedar Town T1 terrain. |
| m12b cool dawn / m12 wading | 2026-12-12 | Cool dawn look; wading-everywhere visual fix (Topher confirmed 12-13). |
| m11 frame the shot | 2026-12-12 | Camera framing pass. |
| m10c foreground props | 2026-12-12 | Foreground strip props + boulders/log/fern. |
| m10b tree line | 2026-12-12 | Tree line dressing. |
| m10 trees | 2026-12-11 | Stream2 trees. |
| m9b look tune / m9 look stream2 | 2026-12-11 | Look tuning + stream2 look pass. |
| m8b stream2 fish / m8 stream2 walk | 2026-12-11 | Stream2 fish + walkability. |
| m7 stream2 terrain | 2026-12-11 | Stream2 terrain. |
| m6 look ground | 2026-12-11 | Ground shader/look. |
| m5 look water | 2026-12-10 | Water shader/look. |
| m4 render split | 2026-12-10 | Render split work. |
| m3 fixes | 2026-12-10 | Fix-ups. |
| m2 rodtip | 2026-12-09 | Rod tip visuals. |
| m1-r3 / m1-fixups | 2026-12-09 | R3 drift/drag/sasoi/readable line via crew + fixups. |
| **m0-pilot** | 2026-12-09 | Crew pilot milestone. |
| **R3** drift, rod tip, drag, sasoi | 2026-12-09 | Drift advection, drag, V-wake, sasoi, hi-vis line/rod. |
| **R2.2** lock-and-hold cast + 1D fight | 2026-12-09 | Topher-approved cast flow + side-pressure fight baseline. |
| **R2.1** tap cast (replaced) | 2026-12-09 | Failed playtest; superseded by R2.2. |
| **R2** rhythm cast | 2026-12-09 | 12/2 beat + relaxed assist (replaced by R2.2 flow). |
| **R1** scale, reach, aim | 2026-12-09 | Zones, reach ring, point aim, wading bounds. |
| **ART-1..3** | 2026-12-09/10 | Fish/item/fly/insect sprites, UI theme, title, camera pull-back, character scale. |
| **B1–B9** Phase 1 skeleton | 2026-12-08 | Foundations (Registry/Modifiers/Save/Loadout/Clock), fishing loop, ecology/economy/creel/journal/idle, NPC + Kokoro + subtitles + fact sheets, title/end screens, notebook, HUD, autoplay audit, playability passes. |
| Toolchain (A0–A5) | 2026-12-08 | gshot, kokoro-say, npc-serve + Raon-1 Nano gauntlet, sprite-check, npc-sprite, launcher, docs. |

## Morning check list for Topher (2026-12-18 overnight)

**Your save was overwritten** (see the incident note under item 10): expect a fresh game. gshot is fixed on main
(`3728f5d`); crew checks are isolated. Since 12-18 noon every crew route is isolated; run the suite by hand with `tools/run-tests`.

Play `crew/overnight-1216/integration` (weather, NPC polish, ui-fit, gear equip), then `crew/overnight-1218/integration`
(pond v2 rim, Hana's voice):
1. Weather: a few in-game days; does it change between segments without flicking every hour; is the forecast believable.
2. NPCs: ask Old Wren and Dot about the pond (says Circumference Pond, never Mirror Pond); Dot on hot water.
3. Narrow window (about 800x600): Notebook tabs and pause menu fit, Gear tab rows wrap without overlap.
4. Pause menu dev "own all gear", then Notebook > Gear: equip each rod; per-rod flex visibly differs in a fight?
5. Circumference Pond: shore band smooth; hills on the W/E/N edges, no cut edge. Hills are bare: want rock
   outcrops/trees on the rim?
6. Hana now has her own voice (af_bella); Dot keeps af_heart. Keep it?
7. Fish market interior frames (`tenkara-reference/review/2026-12-18-fish-market-room/`): OK to install?
8. Angler cast/hookset/net art: he wears GREEN overalls there vs tan trousers + vest elsewhere (source paint, not
   tone). Round 1 evened brightness and fixed net_side's rod hand; round 2 warms the hue per channel. Regenerate
   those Nano Banana sheets to match the outfit, or live with it? (`docs/art/look-notes/angler-v2-fix.md`)
9. Player house at night (shoji): dark paper now, room lit by the fire/lamps. Right mood?
10. Weather (`research/weather.md`, after you play overnight-1216): measured ~1 season in 5 has a 7-day dry spell under the built model. Queue streak caps (max 4 dry / 2 wet days)? And how should tomorrow's forecast show up: Hana's line, a radio in the house, or both?
11. NPC model verdict: keep Raon thinking OFF (`research/npc-models.md`). Next lever is NPC "life" content (week
   events, views of each other, a story or two). Want it drafted?

## Topher playtest 2026-12-18 afternoon (decisions, dated; notes in `tenkara-reference/playtest-notes/2026-12-18_13*-14*`)
Played overnight-1216 (`4ce1198`) and overnight-1218 (`a043b20`). NOT yet played: day-1218 (angler + shoji fixes),
launcher `bash ~/Games/vibes/tm-play-day1218/tools/launch.sh`. Merging 1216/1218 integration to main: ask him.
**Decided / approved:**
- **Dev time skip (NEW, approved):** can't test weather because bed needs tiredness. Add a dev control to skip to
  next morning / +N hours regardless of tiredness (dev-only, pause menu dev section).
- **Weather streak caps: APPROVED** -> queue `docs/design/2026-12-18-weather-streak-caps.md` (needs 1216 weather core).
- **Forecast: every NPC can tell today's AND tomorrow's weather, each with an in-character source** (listens to the
  morning radio; heard it from Hana; etc.). Today they only know today's. Part of NPC life content.
- **Radio in the player's house: APPROVED** (gives the forecast). **Back burner (finishing touch):** pocket radio
  you can buy, with stations to listen to.
- **Fish market: APPROVED, install it.** NEW: each day the ice bed shows the fish the player sold Hana yesterday.
- **NPC life content: APPROVED, high priority** ("they still don't feel alive"). Draft it.
- **NPC backend models: Topher wants to judge candidates himself** in a live side-by-side session (we only ran
  scripted trials, `research/npc-models.md`).
- Pond rim rocks/trees: later ("decoration once we get through the meat and bones").
- Rods bend differently but not pronounced enough: tune later (gear stats pass, item 4).
- Circumference Pond naming in NPC lines: OK. Pond edge: much better.
**Bugs / look notes from the screenshots (all new):**
- `133240` pond, HUD top bar: long text pushes the coin emblem into the next bar; HUD must scale with any window size.
  Small-window fit generally "better, not perfect".
- `133539` town, NPC chat: Enter doesn't submit the question (only the Ask button).
- `143724` stream2 19:55: moonlight still looks like spotlight pools, and the angler is very dark at night.
- `144019` pond by the bridge: make the outlet a channel cutting straight through the hill.
- `144056` pond: idle-fishing chair faces away from the bank; must face the water.
- `144153` pond: depth-of-field blur far too strong ("insane"); attack again properly.
- `145143` house 20:37: window still bright at night. That build lacks the shoji fix (it is on day-1218);
  re-check on day-1218 before acting.
Not answered yet: Hana's voice (af_bella; merged as built, keep unless he objects), angler green-overalls question (play day-1218 first).

## Topher 2026-12-18 evening (decisions)
- **Playtest of `crew/fish-market/integration` (`f8ae82f`, notes `tenkara-reference/playtest-notes/2026-12-18_194741` and `194827`):**
  - Fish market interior looked good; player house cutaway looked good; **Enter** in NPC chat worked; **HUD top bar** looked good; **dev time-skip** commands worked.
  - `194741`: "didn't notice any weather happening, even though I went forward through a whole year" — **weather core has no rendering hooks yet** (zero `Weather` references in `area_base.gd` or `scene_look.gd`). Queue weather visuals (rain/snow/fog/overcast tint) next!
  - `194827`: "doorway to the bedroom is partially obscured by some white plane object" — that's `wall_n_shoji` in `build_house.py:168` (`x 2.4..3.0`, half-open sliding shoji door with no lattice bars), so it reads as a bare flat cream slab. Fix in `build_house.py` (add frame/lattice or open/remove it) and reinstall, or keep as note for Claude.
- **NPC model: switched to Qwen3.5-2B** after his blind judging (best in 9/14, avg 4.0 vs Raon 3.14; `research/npc-models.md`).
  `tools/npc-model.env` now points at `Qwen3.5-2B-Q4_K_M.gguf` (gauntlet-20 17/20, 0.27 s first sentence); Raon stays on disk
  as the fallback. Guard rails G1 claim check, G2 prompt/length gate, G3 life content: `docs/design/2026-12-18-npc-qwen35-guardrails.md`.
- **MERGED to main:** `crew/npc-guardrails/integration` (Topher OK 2026-12-18): `player_house` `interior_cutaway_y` `2.55 -> 2.45`, G1 `tools/npc_claims.py` wired into `gauntlet-npc.py` + `liveliness-npc.py`, G2 prompt r1 (`truth_suite` 81 -> 93/108). Suite **602/0** on main (`tools/run-tests`) + 34/34 NPC Python tests. Report `crew/reports/npc-guardrails.md`.
- **Topher 2026-12-18 evening (NPC spirit & long-term town life vision):**
  - **No harsh 30-word choke:** let characters like Old Wren ramble when it fits. Spec `docs/design/2026-12-18-npc-spirit-guardrails.md` (`npc-spirit` queue: `max_tokens: 160`, natural length, `MAX_WORDS: 90` / `MAX_SENTENCES: 5`, G1 integer-hour + direct-denial precision fixes, `"hot spots"` clarity).
  - **Mechanical truth vs. cozy flavor:** game facts (fish, flies, hatches, gear, prices, hours, spots, catches, forecasts) stay strictly truthful from `Facts`; harmless non-mechanical town banter/rumors/opinions (e.g., teasing Dot & Old Wren) are welcome as long as they don't invent fake game features.
  - **Future town-life phase (recorded, not queued yet):** non-shop townsfolk wandering and visiting each other on daily schedules; shopkeepers living above their shops or in their own houses (commuting to/from work); a **town bar / izakaya** where townsfolk gather in the evenings to talk.
- **MERGED to main:** `crew/fish-market/integration` (Topher OK 2026-12-18): fish market interior shell + 13 props, `town.json` lot `L12` door + Hana moved inside via `npc_overrides`, `Economy.sold_today`/`yesterday_sold` + flat fish sprites on the ice bed (`y=0.96`), interior roof cutaway (`cutaway_y`) + hide `roof_shingles` + near-DOF off in both fish market and player house. Suite **596/0** on main (`tools/run-tests`). Report `crew/reports/fish-market.md`.
- **MERGED to main:** `crew/logic-1218/integration` (Topher OK 2026-12-18): NPC chat Enter submits (`ask_panel.gd`), dev time skip in pause menu (`clock.gd`, `pause_menu.gd`), HUD top bar scaling (`fishing_hud.tscn`), weather streak caps (`data/weather.json`, `weather.gd`). Suite **582/0** on main (`tools/run-tests`). Report `crew/reports/logic-1218.md`.
- **MERGED to main:** `crew/overnight-1216/integration` (weather core, NPC polish, UI fit, gear equip) and
  `crew/overnight-1218/integration` (pond v2 rim, Hana voice af_bella, gshot save isolation). Suite **570/0** on main (`tools/run-tests`).
  The weather streak caps spec can now base on main.
- Still on integration: `crew/day-1218/integration` (angler tone/hands, shoji night): **not played yet.**
  `crew/npc-trials/integration`: **already merged into `main`** (verified 0 unique commits; `tools/liveliness-npc.py` and `tests/npc/build_liveliness_suite.gd` live on `main`).
- **Priority note (Topher 2026-12-18 evening):** **weather visuals** (rain/snow/fog particles + overcast tint + HUD icon) wanted **pretty soon** right after `npc-guardrails`.

## Day 2026-12-18 (Topher at work; orchestrator working without him)
- **Shoji BUILT 10:45 on `crew/day-1218/integration`** (orchestrator opened all 4 frames, `tenkara-reference/review/2026-12-18-shoji-night/`): window paper dark at 02, cream at 06, bright at 12, dim at 19; lantern/fire still light the room. Spec was revised mid-run (cause = interiors had no clock-driven light at all; first version blamed emission).
- **Angler v2 fix BUILT on `crew/day-1218/integration`** (two rounds; frames `tenkara-reference/review/2026-12-18-angler-r2/`,
  orchestrator opened them): dark-anim brightness spread 11.3 -> 4.5; rod butts now on the drawn hands incl. net_side f2
  and cast_front f4 (re-aimed by hand where the detector failed). Green overalls in cast/hookset/net remain: question 8.
- **On main (logic, verified):** `tools/run-tests` (`dc37bcf`), char-build round 2 (per-channel tone, blob floor,
  face-only cut, keeps `.import`; `a49b648`), `crew/bin/godot` private data home, `crew drop`.
- **Save safety:** the real save was rewritten twice more today (09:55 agent suite via `crew/bin/godot`; 10:51 crew
  deep lint). Both paths fixed; every Godot route the crew uses is now isolated. Nothing further lost (the save
  was already a fresh game from the morning incident).
- Research: `research/weather.md` (Gemini 12-18 dossier, checked; streak risk measured), question 10.
- Orchestrator (Claude asset): fish market room shell + furniture placement (#8), modeled on the player-house
  handoff; delivered as an ASSET-REQUESTS handoff, installed by the crew only after Topher sees frames.
  **DELIVERED 09:10:** `tenkara-reference/ASSET-REQUESTS/20261218-fish-market-interior.md`, frames
  `tenkara-reference/review/2026-12-18-fish-market-room/` (8 x 6.5 m hall, counter + ice bed, Hana behind it, live tank,
  13 props; walk check 9/9). Topher: look at 01-03; install job queued only after you OK it.

## Planned queue (in order — Topher-approved order lives here, nowhere else)

**Next up (2026-12-18 evening; everything here is approved, the order is the suggested one, so confirm it with Topher):**
1. ~~Logic work (specs first, then crew jobs): dev time skip, weather streak caps, chat Enter submits (`133539`), HUD top bar scales with window (`133240`), fish market install + ice bed sales + interior cutaway (`f8ae82f`)~~ — **merged in `logic-1218` + `fish-market` (596/0)**.
   (Tiny follow-up queued inside `npc-guardrails`: `player_house.json` `interior_cutaway_y` `2.55 -> 2.45`.)
2. **NPC guard rails G1 + G2** (`docs/design/2026-12-18-npc-qwen35-guardrails.md`, updated by `2026-12-18-npc-spirit-guardrails.md`) — r1 merged (602/0); **`npc-spirit` BUILT 2026-12-19 (`b01fb0f`, suite 602/0 + Python NPC tests OK, report `crew/reports/npc-spirit.md`, NOT merged: needs Topher's OK).**
2b. **Weather visuals (HIGH PRIORITY — right after `npc-spirit`, Topher 2026-12-18 evening):** hook `Weather` autoload into `area_base.gd` / `scene_look.gd` (rain/snow particles, fog/overcast lighting tint, HUD weather icon).
3. **NPC life content G3 + forecast + house radio:** draft with Topher right after weather visuals (and keep in mind future schedules, shopkeeper homes, wandering townsfolk, and evening town bar).
4. Look notes needing his eyes: DOF far too strong (`144153`), moonlight pools + dark angler at night (`143724`),
   pond outlet channel through the hill (`144019`, Claude-owned terrain), idle chair faces the water (`144056`), player house `wall_n_shoji` bare white door panel (`194827`, Claude Blender cleanup).

**Approved order (Topher 2026-12-15 — after research ingest and the "what did we forget" audit):**
0. ~~`save-fix`: pause-menu Save slot == title Continue slot + autosave on area travel~~
   — **done 2026-12-15** (merged `158770d`, 351/0).
1. ~~**m28 — wire the real player house interior**~~ — **done 2026-12-15** (merged `3f125ee`, 358/0);
   Topher live-playing before living-world starts.
2. **Living-world build** — split: `living-world-core` **merged 2026-12-16 `b77a326`, 386/0** →
   ~~`lw-core-fix`~~ **done 2026-12-16 `cffe340`, 388/0** (clock/sleep/day-night look + stock/drift/bite-share + save v2) →
   ~~**roster data job**~~ **done 2026-12-16 `d723155` (fish-roster-32)** (20 new species now that sprites are in `game/assets/fish/`; add bite blocks +
   `species_stock` + factsheet/journal checks) → ~~`living-world-economy`~~ **done 2026-12-16 `345738d`** (Hana hours 6 AM–6/7 PM +
   fact sheet, idle default keep + ¼ stock, keep/release prompt shows sell price).
   **Fish roster 32 (Topher 2026-12-15):** 12 existing + 20 new drafted in
   `docs/design/2026-12-15-fish-roster-32.md` (10 stream + 10 pond incl. 5 oddballs: Namazu,
   Largemouth Bass, Unagi, Snakehead, Suzuki); bite tables approved as drafted ("go with whatever
   you draft for now"). Topher generates the 20 static 160×80 sprites in parallel; animation later.
2b. **sun-path** (Topher 2026-12-16, queued after fish-mouse-steer): the sun follows the game clock east →
   south → west and a moon takes over at night, so shadows move through the day. Spec
   `docs/design/2026-12-16-sun-path.md` (keyframed `sun_path` in `data/daylight.json`, 8 AM = today's tuned
   angle, colour/energy untouched). Look change: stays on integration until Topher sees the frames.
   **MERGED 2026-12-16 `7e5f777` (453/0, Topher: "call this part done").** Topher played it: no shimmer; the
   ~6 s shadow tick was `area_base._refresh_daylight`'s 0.15 h throttle — now re-aimed every frame (live
   check: steady 0.13°/0.5 s). Later: dawn/dusk billboard sliver (narrow the azimuth swing first, data only).
3. **Fight milestone, split by Topher 2026-12-16** ("we need the procedural rod before we can make the
   diegetic cues right"):
   - **3a. Rod and line v2 — MERGED `6d5d858` 2026-12-16** (Topher played it: "line too loose, rod too
     stiff" → tuned 25/65/90°, slack 0.04, taut 0.2–0.6; hookset whip not refined now). Was: load-driven 3-state rod bend (6:4 action), springy tip (hookset whip,
     surge kick, overload tremor), 16-node XPBD line that sags slack and blends straight when taut;
     visuals only, fight maths untouched. Spec `docs/design/2026-12-16-rod-line-v2.md`.
   - **3b. Fight cues + fish loss — round 2 BUILT on `crew/fight-cues/integration` (`7fcf684`, 522/0) 2026-12-17, awaiting Topher's play (with F1 notes).** Also fixed: the stream riffle water slit (rotated box → wedge). Topher: tension arc ON by
     default; rod–line zone NOT now; rod must bend toward a running fish; slip spooks the lane (60–120 s ok);
     early game stays relaxed (tier-scaled timers). Spec `docs/design/2026-12-16-fight-cues-fish-loss.md`. Was: tension audio (two crossfaded loops), rumble, optional minimal
     tension arc (accessibility), hook slip, rod–line zone, weaker hookset; built on 3a. Research
     `research/fight-cues-rod-line.md`. Original item text:
     3. **Fish-loss trials + in-world fight cues + rod/line upgrade** (one milestone; absorbs only the
        trivial `fish-hud-polish` fixes — escape-message wording "broke on a Tippet!", empty Line Out bed;
        no marker/knob cosmetics, the debug bars are heading for replacement by in-world cues).
4. **Gear stats design pass** (workshop with Topher) → build.
5. **J1 animated-fish install contract** (promoted from "undecided"): decide, install sprite-kit's 7
   animated species, then queue the remaining 5.
6. **Weather system** (turns on the living-world weather weight; drives snow).
7. **Seasonal art (option B)** — snow-cover shader, tree/card variants, wind shader (needs weather).
8. **Hana's fish market interior + Hana in her building** — after living-world so her opening hours are
   true; room assets in `trellis-test/out/fish_market/` + `interior_furniture/`.
9. **NPC dialogue polish** — greeting dedupe, Dot hot-water fact fix, Mirror Pond → Circumference Pond
   naming, refreshed frames, Topher prose edit pass; plus small items: distinct Kokoro voice for Hana
   (`fishmonger` currently shares `af_heart` with Dot), gamepad playtest.
10. **Circumference Pond smoothing + rim install** (asset delivered, 86/86).
    **Queued 2026-12-18 overnight as `crew/queue/overnight-1218` (pond-rim + frames; look change, stays on integration).**
    Same run: #9's small item, Hana's own Kokoro voice (`af_bella`; Dot keeps `af_heart`), test-first.
    **BUILT 2026-12-18 on `crew/overnight-1218/integration`, awaiting Topher's eye:** pond v2 installed (terrain-check
    86/86); frames `tenkara-reference/review/2026-12-18-pond-rim/` (orchestrator opened 02/05/07): shore band is a smooth
    curve, west/east/north show grass hills, no cut edge. Hills are BARE (a plain green camo bowl; frame 05 reads like a
    wall): rock outcrops/trees on the rim are the asset note's offered next step, Topher's call. Worst view 365k prims
    (estimate was ~270k; under the 1M cap). Hana voice merged (af_bella, test_npc_voices). Found: m26_new_game_pond_loop
    no longer reaches the pond (town signpost moved) -> job pond-loop-scenario.
    **INCIDENT 2026-12-18: Topher's real save was overwritten.** `tools/gshot` ran Godot with the real user data; a
    scenario that presses Space on the title Continues the real save, and area travel autosaves over it. save_0.json
    was rewritten 07:42 (fresh new-game state; no home snapshots, not recoverable). Likely recurring for days. Fixes:
    crew tool checks now get a private XDG_DATA_HOME (crew `92f80dc`); jobs gshot-isolate(-tests) make gshot use
    `.gshot-data/` and clear saves before each run. pond-loop-scenario fixed (walk 27.2 s), accepted.
11. **Angler-v2 tone/hand_r fixes** — direct Claude/orchestrator job (touches `tools/char-build`, crew
    can't); cosmetic.
12. **TRELLIS prop dressing pass** — install the ~60 delivered-but-unused props
    (`trellis-test/out/h2_* h_* p_* q_* prop_*`) into town/pond/stream; piggyback on look milestones.
13. **Everything else — rest of candidate backlog below (unordered until Topher orders it).**
    Also parked: `fish-mouse-steer` A/B decision (branch kept, not merged).

### Candidate backlog (unordered — to be ordered)

Research links point at vetted digests in `research/` (DESIGN wins on conflict).

**New 2026-12-16 (Topher-approved, unordered)**
- **NPC aliveness:** personal week stories, town gossip about other NPCs, richer personas — truthful
  world facts stay hard-grounded. Needs a design pass (what an NPC "did this week" is generated from;
  gossip graph between NPCs). Conversation UI pass separate. Research `research/npc-models.md`.
- **Playtest round 3 — Topher 2026-12-17 (first F1 notes on `7fcf684`): "audio is definitely better, refine later";
  one more fix round on `crew/fight-cues/integration` BEFORE weather starts. BUILT 2026-12-17 `c82ab64` 537/0; Topher played 2026-12-18: "steer arc reads better… a good place to settle and move on". MERGED to main `c4f6523` with all of fight-cues (3b + F1 notes), 537/0.** Orchestrator frame read: steer-right arc reads well; steer-left arc is short/foreshortened behind the angler; per-rod flex near-invisible; night spotlight gone; futon works (shoji window still glows like day at night, pre-existing). (A) rod arc: butt follows the hand,
  the bend arcs back to the fish, per-rod flex (5:5 / 6:4 / 7:3, visual only); (B) night: dawn pool lights fade to 0,
  moon + ambient light the scene evenly (Topher: "looks like a spotlight"); (C) sleep in the futon from 18:00.
  Spec `docs/design/2026-12-17-playtest-r3.md`; queue `crew/queue/fight-cues/23-29`. Gemini dossier 12-17 (gear
  stats) ingested: `research/gear-stats-rod-action.md`, feeds the gear workshop (#4).
- **overnight-1216 BUILT 2026-12-18 on `crew/overnight-1216/integration` (`4ce1198`, 568/0 + tool tests OK), awaiting
  Topher's play:** weather core (Weather autoload, 3 segments/day, season tables = long-run frequency, stay_prob 0.6 forced
  repeat, evening 17-5 owned by the previous day, snow cover, bite weight, save, FactSheet line); NPC polish (Circumference
  Pond in player text incl. Hana's facts + gauntlet, Dot's hot-water fact); UI fit (panels wrap/scroll at 800x600 and
  936x1020, spacing pinned); gear equip (Game.equip_item, Notebook Gear rows, no double purchase, dev "own all gear").
  Frames read by orchestrator: `tenkara-reference/review/2026-12-18-gear-equip/`.
- **Gear equip/swap — Topher 2026-12-18:** there is no way to equip owned gear (buying a rod auto-equips it; you can't
  swap back), so per-rod flex is untestable in play. Equip/swap plumbing + Notebook Gear rows queued 2026-12-18 overnight (`docs/design/2026-12-18-gear-equip.md`,
  overnight-1216 equip jobs; stats stay the #4 workshop); a dev-only "grant all gear" toggle for playtests is worth considering. **UI fit (F1 note
  2026-12-18_000923):** panels overflow narrow windows; queued `crew/queue/overnight-1216` ui-fit
  (`docs/design/2026-12-18-ui-fit.md`). **Gemini runs a daily Deep Research on what we push**; check Drive before each milestone.
- **Playtest notes (F1) — Topher 2026-12-16 (from an r/ClaudeAI workflow post). BUILT 2026-12-17 inside the fight-cues run
  (same integration branch, `7fcf684`); frames verified (whole-frame thumbnail, numbered ring pins, real commit from worktrees).** F1 in dev builds: screenshot (taken before the panel opens) +
  note (Superwhisper works) + up to 3 pins + game state JSON, saved to `tenkara-reference/playtest-notes/`.
  Notes are NOT auto-fixed by an agent: the orchestrator triages them into crew jobs after a playtest
  (`tools/playtest-notes`, with a gshot repro scenario per note). Spec `docs/design/2026-12-16-playtest-notes.md`.
- **NPC model trials DONE 2026-12-18 (overnight):** verdict **keep Raon-1 Nano thinking OFF** (truth 99/108, best form,
  0.2 s). Raon thinking ON: no truth gain, 2-5x slower, empty replies. Granite 4.2 3B (thinks by default; needs
  `--reasoning off`) 76/108; Qwen3.5-2B 81/108, livelier but invents claims. New liveliness suite
  (`tools/liveliness-npc.py`, built by the crew on `crew/npc-trials/integration`): all models 25-42% alive; the
  bottleneck is NPC MATERIAL (no week events / opinions of other townsfolk / stories on the sheets). Proposed next:
  per-NPC "life" content + a claim-level truth check, then re-run. Granite/Qwen3.5 GGUFs kept in ~/npc/models until
  Topher decides. Details `research/npc-models.md`. (Was:  live gauntlet + truth suite + a new liveliness check for Raon thinking-ON,
  Granite 4.2 3B, Qwen3.5-2B (upstream llama.cpp). Then pick.)
- **Stock labels — MERGED `6d5d858` 2026-12-16 (built on msi):** Thriving / Steady / Sparse per caught species in the Journal (from ecology stock)
  + an NPC fact line. Small. `research/daily-briefs.md`.
- Creel-full auto-release message mentions released fish boost the stock (polish).

**New from the 2026-12-15 brainstorm (decided in DESIGN, not built)**
- **Living-world build:** stock + drift + bite share (season early/mid/late × time-of-day × weather,
  weather = 1.0 until it exists), clock 42 s/game hour + 14-day seasons, sleep/wake (drowsy 1 AM,
  sleep 2 AM, wake 5–7 AM), Hana's hours, idle default keep + ¼ stock effect, keep/release prompt
  shows price, retire `new_season()` regrowth. Then per-species bite tables for the 12 species.
  Research: `research/fishing-feel.md`. (DESIGN → Living world.)
- **Fish-loss trials + in-world fight cues + rod/line upgrade** (one milestone; "Next" candidate):
  hook slip, rod–line triangle, weaker hookset, fly keeps drifting after a miss; 3-state rod bend,
  line-pitch audio, gamepad rumble; tip spring + 16–20 node line. Research: `research/fishing-feel.md`,
  `research/procedural-animation.md`.
- **Gear stats design pass** (workshop with Topher): stat list for rods/line/tippet/fly/bait, rod-type
  tradeoffs (keiryu/honryu), carry limits from vests/hats/creels. Research: `research/fishing-feel.md`.
- **Weather system** (promoted from cozy/later: it is now a fishing input) + weather-driven snow cover.
- **Seasonal art (option B):** palette tint + tree/card variants + world-space snow shader + ice edges +
  foliage wind shader. Research: `research/procedural-animation.md`.
- **Trophy fish rule set** (koi, Old Cedar Char) — design pass.
- **Late-night fishmonger** unlock.
- **Provenance list + placeholder replacement** (non-commercial-model assets → commercial-safe tools
  before Steam). Research: `research/commercial.md`, `research/art-pipelines.md`.
- **Species realism** (fish live where/with whom they really would; yamame east / amago west) — later.

**Fishing feel & rework remainder**
- **Fishing R4–R8** (from archived rework plan, now in DESIGN.md as planned): R4 takes (line snap
  taut→slide, per-species styles, fake-outs, strike windows, auto-strike); R5 fight (2D fish position,
  cover, footwork, tier durations, +1 tier landable, +2 snaps with reason, camera framing, assists);
  R6 landing/release; R7 spooking + fish shadows; R8 idle on new loop; animation pass (cast rhythm,
  drift stance, strike, lean, footwork, net, release). Research: sasoi variants, spooking/approach,
  footwork in `research/fishing-feel.md`; fish behaviour states + sprite springs in
  `research/procedural-animation.md`.
- Rod drawn procedurally (bend + line from tip to fly); cast animation follows real 12↔2 drill.
- Movement feel pass: speed, acceleration, camera follow (never judged by Topher).
- Fly size as gear choice; hatch check (net drift / flip rock) full version.

**NPCs & dialogue**
- Persona blocks + gauntlet reruns; NPCs react to recent catches/releases/trophies.
- NPCs animate (walk, cast, idle); more NPC characters (one per area at least).
- Quest-critical lines pre-written/pre-voiced.
- P6 voice input (speech-to-text into text path). Default candidate Moonshine Small (CPU):
  `research/npc-voice.md`.
- **NPC guard-rails** (input cap, output filter, sidecar supervision) — required before Steam:
  `research/npc-voice.md`, `research/commercial.md`.
- Hana's fact sheet knows her opening hours (with Living world).

**Interiors**
- m28: wire the real player house (two rooms, 90° camera rotate, uneven floor, posts/roof beams) from
  Claude's delivered shells + 12 TRELLIS furniture models + 8 tiles + 7 wall cards.
- Fish-market interior (enclosed shop) — next Claude room after house.
- Check occlusion bubble size in small room (tuning default 40%; interior fixture uses 0.22).
- Interior lighting: try baked `LightmapGI` for static rooms; no AreaLight3D on RDNA2
  (`research/environment-terrain.md`, `research/hd2d-lighting.md`).

**World, seasons, fish**
- Circumference Pond shore smoothing + terrain edge rim (Claude delivered 86/86; install after m27).
- Pond terrain notes: stair-stepped bank rim, outer skirt to sky.
- Areas 3–10 (8–10 total; 8 road exits, 4 seasons) — new areas as data + art; NE/SE/SW/NW reserved.
  Habitat menu + hatch ideas: `research/fishing-feel.md`; terrain route + stream level design:
  `research/environment-terrain.md`.
- Add summer + winter (2 → 4 seasons) as data + art (season art = option B, DESIGN → Living world).
- Mirror Pond rework into something exciting (shelved).
- More fish species + animations; install contract J1 (decide how game loads sprite-kit sheets/json;
  currently 7/12 animated in `~/Projects/sprite-kit/out/`). Alternative for J1: shader-animated fish
  cards + streambed shadows (`research/procedural-animation.md`).
- Ambient wildlife (frogs, dragonflies, visible mayfly hatch): `research/procedural-animation.md`.
- T7 town pond fishing; T8 look pass + road de-tiling.
- Museum (every species caught + record catches).

**Gear, insects, loadouts (P2)**
- Five tiers everywhere (5 rods, 5 fly effectiveness levels, 5 fish size/value tiers); soft gating.
- 3–4 collapsible rod loadouts; vests change capacity; hats hold extra flies; gear effects all via
  Modifiers.
- Bugs net / rock flipping → insects → flies/bait; kebari & keiryu patterns.
- Idle gear bonuses (never out-earning active).

**Cozy / later phases**
- Cooking (fish → buff dishes); pets (corgi!); outfits (modular layers: hat/vest/shirt/pants);
  player home; Sit & Watch; shop split (rod/line/fly stores); museum, pet store, outfit shop.
  (Weather system moved up to "New from the 2026-12-15 brainstorm".) Outfit layers compositing:
  `research/hd2d-lighting.md`.
- **Music (decided 2026-12-15: happening)**; real SFX/ambience recordings (licensing rule in DESIGN);
  Kokoro voice per NPC (different voices). Bus layout, ducking, quiet gaps: `research/audio.md`.

**Look, UI, polish**
- **Unified master palette that works for characters** (add skin tones etc.; replace per-character palettes) — Topher 2026-12-14, later. Oklab palette lock: `research/art-pipelines.md`.
- Ground texture placeholders → real; angler/NPC faces; richer palette; modular clothing layers.
- Sprite lighting (Sprite3D no normal maps → QuadMesh/shader + shadow-proxy quad) for HD-2D light:
  `research/hd2d-lighting.md`.
- Water refraction depth-reject, DOF blur ≤ 0.06, alpha-to-coverage off: `research/hd2d-lighting.md`.
- Fish sprites for caught-fish/catalog and menu icons (RD Flow 64 test; Topher eye-verifies).
- Season palettes + season-specific foliage; water seams/pockets/foam polish.
- Notebook settings (pause-or-run clock option), volume, text size.
- Export-safe sprite loading (`load()`/`ResourceLoader`); export filter for data/manifests.

**Tech & packaging**
- Performance check with NPC model on GPU beside game.
- Bundle game + NPC model + Kokoro into standalone build/tarball; expose `*.json` data in export;
  strip test hooks/autoloads from release builds. Steam packaging (code signing incl. sidecars, AI
  weights as optional free DLC, export filters, Auto-Cloud, AI disclosure): `research/commercial.md`.
- Crew: cap Qwen4 reasoning budget, small worker context, `.tscn` lint (`research/process.md`).
- Crew tooling: keep `~/Projects/crew` clean; commit promptly.

## Open decisions (need Topher)

- [ ] **`living-world-core` look rough edges (merged 2026-12-16):** mist never clears at midday, subtle
      dawn warmth, dusk reads overcast not golden, night water glitter too bright/busy + white aim arc
      brightest thing, pale blob upper-left treeline at night. Tune later (seasonal-art / look pass).
- [ ] **m28 player house playtest (2026-12-15, Topher playing now):** walk town HOUSE door in/out,
      front room ↔ tatami room 90° camera, irori/cards/furniture placement, save+Continue (save-fix) and
      travel autosave; rough edges logged: dark DOF blobs near camera / room-2 eye outside east wall,
      futon blocking angler in room 2, fish-print card floating oval, "B shop" hint inside the house.
- [ ] **Fish-feel second live test (2026-12-15):** verify shadow/gauge sync in Circumference Pond and
      near-bank casts, Line Out bar obviousness (empty bed currently green/subtle), surge-to-center
      text; still open: track readability (small/dark markers, hidden center tick, edge crowding),
      mouse vs drag-control A/B, pacing once full fish roster exists, any bugs Topher reports.
- [ ] **NPC dialogue rough edges (2026-12-15):** Topher edit pass on player-facing prose (greetings,
      chips, personal facts, offline replies), Dot hot-water I-don't-know (2/108), greeting shown twice
      (panel+subtitle), Mirror Pond vs Circumference Pond naming. Fixups optional.
- [ ] **Angler v2 rough edges:** fix or accept `hand_r` float in cast_front f4 / net_side f2 / run_side
      f2 (minor gaps elsewhere), and the darker cast/hookset/net source sheets? (2026-12-14 review)
- [ ] **Milestone ordering:** **resolved 2026-12-15** — approved order is in "Planned queue" above
      (save-fix → m28 → living world → fish-loss trials/cues → gear stats → J1 → weather → seasonal
      art → Hana market → NPC polish → pond rim → angler tone → prop dressing → rest).
- [ ] **Gear stat list** (2026-12-15): which stats rods/line/tippet/fly/bait move, rod-type tradeoffs,
      carry limits — design workshop.
- [ ] **Overnight leftovers:** Dot "hot water" miss (2 truth cases) still open; "What lives in Circumference Pond?" is the new weak question (15-fish list; Nano drifts to insects / runs long); fish-loss trials / fight
      cues now unblocked (fish-mouse-steer merged).
- [x] **Market close time:** Topher 2026-12-16: keep **7 PM**. Built 2026-12-16 with **7 PM** default as data (`data/npc/fishmonger.json` `market_hours.close`); new games start at 5 AM, so the counter is shut for the first game hour.
- [x] **Bite tables content:** Claude drafted per-species season (early/mid/late) × time-of-day ×
      weather weights + starting stock in `docs/design/2026-12-15-fish-roster-32.md`; Topher
      2026-12-15: "go with whatever you draft for now". 32-species roster (12 + 20 new, 5 oddballs)
      approved 2026-12-15; 20 new species await Topher's pixel sprites before the roster data job.
- [ ] **Trophy fish rule set** (koi, Old Cedar Char): own rules instead of stock — design pass.
- [x] **J1 fish-animation install contract:** built + merged 2026-12-16 (see history `j1-swim-install`); hooked sheets still open.
- [ ] **900k town target vs 1,000,000 hard cap:** current town worst view 884,639 prims — keep 900k
      target as guide or hard gate? (DESIGN currently says target < 900k, hard 1M.)
- [ ] **Pond gate hardness / v1 finish line:** koi trophy stays autoplay finish line until base systems
      are solid (Topher 2026-12-14). Long-term goal: 4 seasons, 8+ levels.
- [ ] **Real audio recordings + music production route, voice input timing** — later (music itself is
      decided: happening, 2026-12-15).

## Doc map

| Doc | Role |
|---|---|
| `MASTER.md` | This file: state, queue, history, open decisions. Orchestrator-only edits. |
| `DESIGN.md` | Design canon: pillars, fishing rules, world map, systems, look/camera/tech canon. |
| `AGENTS.md` | Worker contract: rules, tools, crew orchestration, sprite/3D/animation pipelines. |
| `research/` | Vetted research digests (README index); background + recipes, DESIGN wins on conflict. Raw dossiers outside the repo in `../tenkara-reference/research/`. |
| `docs/design/` | Dated specs and plans (e.g. `2026-12-15-research-ingest-design.md`). |
| `docs/art/look-notes/` | Living visual record — one note per look milestone (39 notes). |
| `docs/models/`, `docs/playtests/` | Asset modeling specs; playtest template + playtest logs. |
| `crew/` | Live crew config (`AGENT.md`, `setup.sh`, `bin/`, `tests/`, `crew.toml`) + `queue/`,
  `reports/`, `runs/` history. |
| `tools/`, `tests/`, `data/`, `game/`, `assets-src/` | Code, data, tests, tools, assets. |
| `docs/archive/` | **Frozen.** Retired design/handoff/roadmap/plan docs, old PROGRESS, research, crew
  specs, the GDD workshop brief. Historical record only — never follow as current. |
| `../tenkara-reference/` | Outside repo, never commit: Octopath refs, TRELLIS/Colab outputs, review
  frames, asset requests, interior refs. |
