# MASTER — Tenkara Morning state, queue, and history

**The only "where are we" file. Edited ONLY by the orchestrator (never by crew agents).**
Topher owns every decision. Last updated: **2026-12-14** (after m27 merge + doc consolidation).

Read order for any agent: **`MASTER.md`** (this) → **`DESIGN.md`** (what/why/rules) →
**`AGENTS.md`** (tools, verification, crew contract). Anything older lives frozen in `docs/archive/`.

## Current state (2026-12-14)

- **`main` = `9a6eb8c`, pushed to `origin/main`** (public repo `rayman546/tenkara-morning`). Working tree
  clean; all m0–m27 worktrees merged; 15 previously-unpushed commits (m25/m26) are now pushed.
- **Tests: 305 passed / 0 failed** (`godot --headless --path . -s tests/run_tests.gd`; run `--import`
  first on a fresh checkout or new `class_name` scripts).
- **Playable loop verified (automated):** title → Cedar Town → `stream2` (Old Ranger) → drift → catch →
  return → sell to Hana; and title → town → east exit → Circumference Pond → catch → sell. 2 seasons
  (spring/autumn), 12 species, 3 townspeople (Hana market, Dot tackle, Old Ranger), 6 lanes in
  Circumference Pond.
- **m27 merged:** camera zones (box → yaw_deg, blend_s, 0.25 m hysteresis), interior scene support
  (`room_scene`, `decks`, `max_step_m`, per-area `occlusion_screen_fraction`), cam-relative input with
  hold-latch, doors schema, `test_interior` fixture + tests + gshot scenario. Frame shots:
  `~/Games/vibes/tenkara-reference/review/2026-12-14-m27-camera-zones/` (5 frames opened, all evals
  true). Also fixed a m25 leftover: `DataLoader.ecology_id` no longer tries to load deleted
  `stream.json` for bare ecology ids.
- **Crew repo `~/Projects/crew`:** 5 pending config files committed (`66e5454`: swift vision unit,
  deepseek-v4.1-flash-1214 reviewer, `NEEDS: none` filtered); 216/216 tests pass in package form.
  Killed a stale `crew watch` that was replaying m1 notifications.
- **Human playtest status:** Topher has NOT played since R2.2 / m12. Fish fight feel is known-rough
  (see DESIGN.md fishing canon for his verbatim notes).
- **Known gaps (real):** fishing R4–R8 not built; NPC fact sheets ~half "I don't know"; movement feel
  unjudged; fish-animation install contract undecided (7/12 species animated in sprite-kit); rod/cast
  animation placeholder; look placeholders (ground texture noise, faceless sprites, outer terrain
  skirt → fog); m28 real player-house interior not wired yet.

## Completed milestones (history — newest first)

| Milestone | Date | Outcome |
|---|---|---|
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

## Planned queue (in order — Topher-approved order lives here, nowhere else)

**Confirmed start (Topher 2026-12-14):**
1. **Angler v2 sprite upgrade** *(Topher 2026-12-14: "I want to do that before we do the NPC talking
   thing")*. Replace the blocky npc-sprite angler (64×64, ppu 32) with the Nano Banana `angler_v2` art
   (128×128, 147 frames already chopped for idle/walk/run/wade/fight in `art/characters/angler_v2/` +
   raw magenta strips for casta/castb/hookset/net in `art/outgoing/angler/`).
   - **Execution: delegated to the crew by the orchestrator** *(Topher 2026-12-14: "I really want to
     make sure Qwen4 is up to the task")* — write crew queue jobs for chop/normalize/manifest/wire;
     orchestrator reviews output + guides the jobs; Topher judges the review frames before merge.
   - **Palette (Topher 2026-12-14): use the project master palette `data/palette_master.gpl`, not a
     per-character palette.** CAVEAT to verify in review: master is 68 colours with no skin tones;
     0 of angler_v2's 3,651 colours are in it; the 12-13 sprite-kit test found snapping characters to
     it muddies vest/skin and flickers frame to frame. Planned approach: merge the measured skin ramp
     (`~/Projects/sprite-kit/palette_skin.gpl`, 15 colours sampled from angler_v2) into
     `data/palette_master.gpl` so there is ONE master palette, snap to it, and show the review gif;
     if it looks bad, stop and show Topher rather than quietly switching palettes.
   - **Cast shape: use what was already generated** (12-frame cast = casta 6 + castb 6, plus hookset,
     net; refine later).
   - **Order (Topher approved):** chop → normalize heights/feet → palette → manifest (cell 128, anchor
     feet y=127, ppu 64, hand_r per anim/view/frame) → wire via `CharacterSprite` → gshot frames with
     rod → Topher judges fight "boxing guard" + mirrored walk_front34 frames 4–5.
   - **Build the pipeline generic: NPCs get the same Nano Banana -> Aseprite treatment later (Topher
     2026-12-14)**, so the angler path is the reusable character build.
2. **NPC fact sheets + dialogue fun** *(next — "that'll get me excited about working on the rest of the
   game")*. Fill fact sheets from journal/trophy/species/shop/area data so NPCs stop saying "I don't
   know" for things the game knows; richer personas in `data/npc/`; rerun truth suite + gauntlet;
   verify live with Kokoro.
3. **Fish-on-the-line feel rework** (directional rod-vs-fish bar + opposition really brakes the fish).
   Design pass with Topher **when we reach this slot** (deferred 2026-12-14) — his verbatim notes are
   in DESIGN.md.
4. **m28 — wire the real player house interior** (shells/furniture/tiles/cards already delivered).
5. **Hana's fish market interior + Hana in her building** *(Topher 2026-12-14)* — Claude room (enclosed
   shop) + wire NPC/doors, following the house pipeline. More NPCs + shops interspersed after.
6. **Circumference Pond smoothing + rim install** (asset delivered, 86/86) slots in as a quick install
   whenever the queue has a gap.
7. **Everything else — ORDER PENDING.** Candidate backlog below; Topher orders the rest with Claude's
   input before queueing anything.

### Candidate backlog (unordered — to be ordered)

**Fishing feel & rework remainder**
- **Fish-on-the-line feel (Topher 2026-12-14):** directional rod bar (center = rod neutral, rod input
  moves bar, overlaid fish-direction bar) + opposition visibly slows/brakes the fish. Needs design
  detail with Topher; quote his notes in DESIGN.md as starting spec.
- **Fishing R4–R8** (from archived rework plan, now in DESIGN.md as planned): R4 takes (line snap
  taut→slide, per-species styles, fake-outs, strike windows, auto-strike); R5 fight (2D fish position,
  cover, footwork, tier durations, +1 tier landable, +2 snaps with reason, camera framing, assists);
  R6 landing/release; R7 spooking + fish shadows; R8 idle on new loop; animation pass (cast rhythm,
  drift stance, strike, lean, footwork, net, release).
- Rod drawn procedurally (bend + line from tip to fly); cast animation follows real 12↔2 drill.
- Movement feel pass: speed, acceleration, camera follow (never judged by Topher).
- Fly size as gear choice; hatch check (net drift / flip rock) full version.

**NPCs & dialogue**
- Persona blocks + gauntlet reruns; NPCs react to recent catches/releases/trophies.
- NPCs animate (walk, cast, idle); more NPC characters (one per area at least).
- Quest-critical lines pre-written/pre-voiced.
- P6 voice input (speech-to-text into text path).

**Interiors**
- m28: wire the real player house (two rooms, 90° camera rotate, uneven floor, posts/roof beams) from
  Claude's delivered shells + 12 TRELLIS furniture models + 8 tiles + 7 wall cards.
- Fish-market interior (enclosed shop) — next Claude room after house.
- Check occlusion bubble size in small room (tuning default 40%; interior fixture uses 0.22).

**World, seasons, fish**
- Circumference Pond shore smoothing + terrain edge rim (Claude delivered 86/86; install after m27).
- Pond terrain notes: stair-stepped bank rim, outer skirt to sky.
- Areas 3–10 (8–10 total; 8 road exits, 4 seasons) — new areas as data + art; NE/SE/SW/NW reserved.
- Add summer + winter (2 → 4 seasons) as data + art.
- Mirror Pond rework into something exciting (shelved).
- More fish species + animations; install contract J1 (decide how game loads sprite-kit sheets/json;
  currently 7/12 animated in `~/Projects/sprite-kit/out/`).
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
  player home; Sit & Watch; weather system; shop split (rod/line/fly stores); museum, pet store,
  outfit shop.
- Music? (undecided); real SFX/ambience recordings; Kokoro voice per NPC (different voices).

**Look, UI, polish**
- Ground texture placeholders → real; angler/NPC faces; richer palette; modular clothing layers.
- Sprite lighting (Sprite3D no normal maps → QuadMesh/shader) for HD-2D light.
- Fish sprites for caught-fish/catalog and menu icons (RD Flow 64 test; Topher eye-verifies).
- Season palettes + season-specific foliage; water seams/pockets/foam polish.
- Notebook settings (pause-or-run clock option), volume, text size.
- Export-safe sprite loading (`load()`/`ResourceLoader`); export filter for data/manifests.

**Tech & packaging**
- Performance check with NPC model on GPU beside game.
- Bundle game + NPC model + Kokoro into standalone build/tarball; expose `*.json` data in export;
  strip test hooks/autoloads from release builds.
- Crew tooling: keep `~/Projects/crew` clean; commit promptly.

## Open decisions (need Topher)

- [ ] **Milestone ordering** for the candidate backlog above (do together; #1 NPC fact sheets is fixed).
- [ ] **Fish fight mechanics design:** exact feel rules for directional bar + how much opposition slows
      the fish (Topher to describe; then spec + build).
- [ ] **J1 fish-animation install contract:** how the game loads swim/hooked sheets + JSON (Topher).
- [ ] **900k town target vs 1,000,000 hard cap:** current town worst view 884,639 prims — keep 900k
      target as guide or hard gate? (DESIGN currently says target < 900k, hard 1M.)
- [ ] **Pond gate hardness / v1 finish line:** koi trophy stays autoplay finish line until base systems
      are solid (Topher 2026-12-14). Long-term goal: 4 seasons, 8+ levels.
- [ ] **Music, real audio recordings, voice input timing** — later.

## Doc map

| Doc | Role |
|---|---|
| `MASTER.md` | This file: state, queue, history, open decisions. Orchestrator-only edits. |
| `DESIGN.md` | Design canon: pillars, fishing rules, world map, systems, look/camera/tech canon. |
| `AGENTS.md` | Worker contract: rules, tools, crew orchestration, sprite/3D/animation pipelines. |
| `docs/art/look-notes/` | Living visual record — one note per look milestone (39 notes). |
| `docs/models/`, `docs/playtests/` | Asset modeling specs; playtest template + playtest logs. |
| `crew/` | Live crew config (`AGENT.md`, `setup.sh`, `bin/`, `tests/`, `crew.toml`) + `queue/`,
  `reports/`, `runs/` history. |
| `tools/`, `tests/`, `data/`, `game/`, `assets-src/` | Code, data, tests, tools, assets. |
| `docs/archive/` | **Frozen.** Retired design/handoff/roadmap/plan docs, old PROGRESS, research, crew
  specs, the GDD workshop brief. Historical record only — never follow as current. |
| `../tenkara-reference/` | Outside repo, never commit: Octopath refs, TRELLIS/Colab outputs, review
  frames, asset requests, interior refs. |
