# Tenkara Morning: master checklist (everything we want, now or later)

Started 2026-12-08 from DESIGN.md, PLAN.md, GEMINI-IDEAS.md, PROGRESS.md and the art sessions with Topher.
**Owners:** Topher and Claude add, remove or re-scope items. The builder agent may tick a box `[x]` for work it finished, adding the date and commit hash; it does not add or delete items (write suggestions in PROGRESS.md instead).

**Tags:** `[Topher]` his decision/idea · `[Claude]` Claude's call · `[Gemini]` from Gemini's brainstorm (all 16 GEMINI-IDEAS items approved by Topher 2026-12-08) · **P1-P6** = phase (DESIGN.md "Phase order").
**Phases:** P1 skeleton (now) · P2 insects, tiers, loadouts · P3 areas 3-10 + seasons 3-4 · P4 museum + cooking · P5 pets, outfits, home · P6 voice input.

---

## NOW: current queue and recent decisions (Claude keeps this block current; last update 2026-12-13)
Everything Topher asks for lands here first, with a date, before it goes into a Gemini prompt. Gemini ticks items as they merge.

**Decisions 2026-12-13 [Topher]**
- [x] Cedar Town is the start area and the only hub. The original lower `stream` and the `hub` trading post are RETIRED (deleted). DESIGN.md "World map" is the record.
- [x] East exit = **Circumference Pond** (island, pier, reed marsh, willow basin, inlet riffle). It replaces Mirror Pond as the first still water.
- [x] Mirror Pond is SHELVED, not deleted: unhooked from the east exit, kept in the repo for a later rework ("very boring right now").
- [x] Building interiors become separate scenes, each with its own 1,000,000-primitive budget.
- [x] Keep every town tree; fix the darkness under them with lighting, not removal.
- [x] Sprint on **Shift** (the town takes too long to cross).

**Queue (in order)**
- [x] m25 P0: retire stream + hub. Dot becomes the tackle shop in town; Old Ranger moves to stream2; the stream species move to stream2; fix the hardcoded "stream" defaults; add a guard test (Gemini). *(2026-12-14, e5990c2)*
- [x] m25 P1: town under 900,000 primitives (now 991,777) using visibility ranges, no tree removal (Gemini). *(2026-12-14, e5990c2)*
- [x] m25 P1: the foreground blur smear still covers about 40% of frame 05 (Gemini). *(2026-12-14, e5990c2)*
- [x] m25: sprint on Shift (Gemini). *(2026-12-14, e5990c2)*
- [ ] NEXT after m25/m26: building interiors, starting with the player house and the fish market. Pipeline: Nano Banana reference image -> scripted walkable room shell + TRELLIS furniture (Claude) -> interior scene (Gemini) [Topher 2026-12-13].
  - Decisions 2026-12-14 [Topher]: keep the uneven floor from the reference (raised deck, stone entry, stilted edge); kettle on a low hook or stand (not the long pole); the house is TWO rooms joined by a threshold. Walking through it rotates the camera 90 degrees to show the second room from the side.
  - Decision 2026-12-14 [Topher]: keep the thick cutaway posts and the roof beams in the interior models; the town's occlusion bubble (cutout shader) handles anything between the camera and the angler. Check the bubble size in a small room (global tuning is 40% of the screen).
  - [ ] Gemini job (code, independent of the art): area "camera_zones" (box -> yaw_deg, blend_s) with input remapped to the camera so "up" stays away from the camera; test with the existing 8-direction sprites.
  - [x] Claude: house room shells (two rooms, steps <= 0.18 m, terrain-check 12/12) + 12 furniture models (TRELLIS + pixelify). *(2026-12-14)* Handoff: ASSET-REQUESTS/20261214-player-house-interior.md. Still Claude: tile textures, flat wall cards (fish print, rails, rod rack, scroll, net), fish market room.
  - [ ] m27 (Gemini): camera zones + interior scene support (code only), then m28: wire the real player house from the handoff.
  - [x] Claude: Circumference Pond shore smoothing + terrain edge rim, delivered 2026-12-14 (86/86 checks). Gemini installs it after m27: ASSET-REQUESTS/20261214-circumference-pond-smooth-rim.md.
  - [x] Claude: house textures (8 palette tiles at 64 px/m) + 7 wall cards, delivered 2026-12-14 (same handoff file). Next Claude: fish market room (enclosed shop) [Topher 2026-12-13].
  - [x] Reviewer model -> deepseek-v4.1-flash-1214 (image input verified), crew tests run as a package only [2026-12-14].
- [x] m25 P2: reinstall the shrine base and cart fixes, from ASSET-REQUESTS/20261213-m24b-asset-fixes-2.md (Gemini). *(2026-12-14, e5990c2)*
- [x] Circumference Pond terrain baked (Claude, 2026-12-13): terrain + height grid + draft area json + checks 81/81, footbridge closes the ring. Handoff: ASSET-REQUESTS/20261213-circumference-pond-bake.md. The stepping stones and pier spit are part of the terrain; wooden pier planks are optional dressing.
- [x] m26 Circumference Pond (Gemini): install, wire it to the east exit (ecology_id "pond" carries the species and the koi), shelve Mirror Pond, dress it, add a camp chair, and run the full-ring walk test. *(2026-12-14, 27d96d5)*
- [ ] Earlier open jobs: T6 / T7 (town pond fishing) / T8 (look pass, road de-tiling) / J1 (fish-animation note).

**Later (parked, not scheduled)**
- [ ] Mirror Pond rework into something exciting [Topher].
- [ ] Building interiors as their own scenes [Topher].
- [ ] Hedge + "town edge" prop set (steps, bollard, bench, signpost post) [Claude].
- [ ] Refresh the stale sections below (3-10 predate Cedar Town) [Claude].

---

## 0. Open decisions (need Topher)
- [x] **Area gating: SOFT only** (Topher, 2026-12-08). Every area is walkable; no gate item. Gear tier decides what you can land: most species and anything above a size cap are out of reach with low-tier gear. Exploring is never punished, but a high area with low gear is a clear reality check.
- [x] **Hub NPCs P1: one shopkeeper in the hub + one angler at the stream** (Topher, 2026-12-08). More NPCs later.
- [x] **End condition: the pond koi is a temporary truncation, not the ending** (Topher, 2026-12-10). The game stops there only until the base is built; areas 3-10 (P3) continue past it. Keep it as the autoplay finish line for now.
- [x] **Cozy AND skill** (Topher, 2026-12-10): they coexist. Calm by default, real skill rewarded; a lost fish is possible but never feels arbitrary.
- [x] **Look: real HD-2D, heavy lean into Octopath** (Topher, 2026-12-10). Target and what it changes: `docs/art/hd2d-look-target.md` (overrides ENVIRONMENT.md's "restrained post-processing").
- [x] **NPCs are a major mechanic** (Topher, 2026-12-10): their conversational ability is a key draw. Invest in more NPCs, richer personas, fuller fact sheets.
- [ ] Pond gate hardness: not final; revisit when more areas exist (Topher, 2026-12-10).
- [x] **Ayu: keep, but move it to a future middle-river area** (Topher, 2026-12-10). Ayu live in mid/lower-river sunny riffles grazing algae, not mountain headwaters; there is a real ayu kebari (fly) tradition (e.g. Banshu kebari), so it stays a fly target. Until that area exists it stays in the stream data; take it out of the stream when the middle-river area is built (P3).
- [x] **The crew may attempt look work (shaders, lighting, grade) using Qwen4 vision** (Topher, 2026-12-10), with Topher judging the frames before merge. Rules: `docs/art/hd2d-look-target.md` "Who builds it".
- [x] **msi takes only small (S) jobs** (Topher, 2026-12-10): it slows runs down; tomato takes M and L.
- [x] **Save migration: keep** the v0->v1 migration code and test Gemini already built in B1 (Topher approved, 2026-12-08).
- [x] **All 16 GEMINI-IDEAS items approved** (Topher, 2026-12-08). Phasing: modular clothing P5 (Claude's pipeline work); cast-aim affordances, ambience/SFX, sasoi, Sit & Watch, field notebook in P1 polish where possible; idle gear bonuses P2; weather P3; standalone bundle at the end.
- [x] **Notebook pauses the game clock while open** (Topher, 2026-12-08). Later: a player setting to choose pause or keep running (see UI).

## 1. Phase 1 still to finish
- [x] B5.1 fix pass (live NPC + gauntlet with persona, hatch truth bug, no internal ids on screen, fly lands on water / one line / rod bends, camera framing, hung test runner, honest shot notes) *(2026-12-08, 63950cd)*
- [x] B6 hub trading post (fish market, rod/line/fly counter, one shopkeeper) + area 2 (soft-gated by gear, no gate item) (pond/river, different species and hatches) *(2026-12-08)*
- [x] B7 audit: autoplay finishes the whole game from 3 seeds and from keep-all / release-all policies; brutal punch list in PROGRESS.md *(2026-12-08)*
- [x] Title screen and end screen *(2026-12-08)*
- [ ] NPC truth test over real fact sheets: 12 questions x 2 seasons, any invented fly/place/fish fails (PLAN B4)
- [x] Idle-must-not-out-earn-active simulation script (DESIGN idle rule) *(2026-12-08, 3f62bae)*
- [x] One launcher starts game + NPC model + Kokoro, stops Qwen units, clear error if a sidecar fails `[Topher]` *(tools/launch.sh, A5)*

## 1b. Phase 1.5: refine the skeleton (the breakpoint; do BEFORE Phase 2) [Topher 2026-12-08]
Builder of the meat-and-bones from here: the local crew (CREW.md).
Phase 1 (B1-B9) is a complete, playable skeleton. Topher played it: "not great" but expected; refine the foundations before adding Phase 2 content.
- [ ] **Fishing mechanic rework** [Topher: "needs to be reworked for sure"]. Plan APPROVED: `FISHING-REWORK.md` section 9, checkpoints R1-R8 then an animation pass.
  - [x] **Wading visuals FIXED** in m12-wading-everywhere (2026-12-12: sprite submersion, ripple collar, water footsteps); Topher confirmed 2026-12-13 it no longer looks like walking on water.
  - Playtest R1 (Topher, 2026-12-09): aiming OK, cancel OK; **wading looks like walking ON the water** (no sink, no ripples). Fix in R7 / animation pass: lower the sprite or clip the legs below the water line, add boot ripples and water footsteps. Method chosen: `ENVIRONMENT.md` item 4 (alpha-scissor sprite + water_y shader + ripple collar). Design first with Topher (what should a cast, drift, strike and fight FEEL like; his real tenkara experience), then a builder implements. Do not let a builder redesign it alone.
- [x] **8-direction movement art** *(2026-12-08, Claude: 5 rendered views + mirroring, all 3 characters rebuilt)* [Topher]: diagonals need their own 3/4 views (front-left/right, back-left/right), not snapping to 4 directions. Claude's npc-sprite pipeline renders 5 unique views (front, front-3/4, side, back-3/4, back) and mirrors the rest; CharacterSprite picks 1 of 8 from the move direction. Rebuild all characters.
- [ ] Movement feel: speed, acceleration, camera follow (check after 8-dir art lands).
- [ ] Real 3D world look for the stream (Blender assets replacing primitives) so art direction can be judged. **Plan: `ENVIRONMENT.md`** (decisions taken from Gemini's HD-2D research, 2026-12-09): 64 px/m everywhere, camera pull-back, wading shader, one StreamField flow map, Cedar Brook as a 42 m six-zone S-curve.
- [x] Basic audio *(2026-12-08, Claude: synthesized placeholders via tools/sfx-synth.py + Sfx autoload; Topher to judge by ear)*
- [x] Punch-list leftovers: shop panel moved left (no longer covers Dot); spawns moved so the area NPC is on screen on arrival; keybot numbers repeated shots *(2026-12-08, Claude)*
- [x] Automated NPC truth suite: `tests/npc/build_truth_suite.gd` builds 48 cases (2 NPCs x 2 seasons x 12 questions) from the game's own fact sheets; 48/48 no invented names *(2026-12-08, Claude)*
- [ ] **NPC fact sheets are too thin** (found by the truth suite): ~half the answers are "I don't know" for things the game knows (biggest catch, trophy fish and when, best time, where big fish hold, pond species for Wren, Dot doesn't know she IS the tackle shop or her own prices). Old Wren once said "isn't in the facts" (leaks the rules). Fill the sheets from journal/trophy/species/shop data, then rerun the suite.

## 2. Art and look
- [ ] Angler polish: face features (eyes), richer palette than 3 tone bands, thicker rod/net, sleeve/hem artefacts `[Topher: refine later]`
- [ ] Grey hair covering the face on some NPC builds (npc-sprite)
- [ ] Modular clothing layers: hat, vest, shirt, pants as separate sheets on one animation clock so outfits never need every combination `[DESIGN foundation 5, Gemini]` (today the angler's hat/vest are baked into the body sheet)
- [ ] Sprite lighting: Sprite3D has no normal maps; a QuadMesh + spatial shader for real HD-2D light on sprites `[Claude]`
- [x] Export-safe sprite loading: imported textures via load(), lossless import default (2026-12-08, Claude). Still to do at bundling time: export filter must include *.json data and manifests.
- [ ] More NPC characters via `tools/npc-sprite` (one per area at least), personas matching their look
- [ ] Fish sprites (caught fish, catalog stamps) and menu/item icons: try local pixel model RD Flow 64; Topher verifies by eye `[Topher]`
- [ ] Blender world assets per area (terrain, foliage, boulders, logs) instead of gray-box shapes (PLAN B5 bk-* kit)
- [ ] Season palettes for all seasons; season-specific foliage
- [ ] Tilt-shift DoF, glow, warm dynamic light tuned toward Octopath / Cast n Chill `[Topher]`
- [ ] Water: readable current seams, pockets behind boulders, foam (seams started in B5) `[Gemini]`
- [ ] Rod drawn procedurally: bends with tension, line from tip to fly `[Topher]`
- [ ] Cast animation follows the real drill: 12 o'clock <-> 2 o'clock false casts, then hold at 2 and release `[Topher]`
- [ ] Fish shadows and distant rise rings visible in calm water `[Gemini]`

## 3. Audio
- [ ] Stream ambience bed per area `[Gemini]`
- [ ] SFX: cast whoosh, fly plop, rise splash, line creak under tension, footsteps (grass/gravel/water), net, paper-turn for notebook `[Gemini]`
- [ ] Kokoro voice per NPC (different voices), generated per sentence off the main thread (done in B4: verify live)
- [ ] Music? (not discussed yet)

## 4. Fishing depth
- [ ] Lane picking + cast aim affordance (reticle/arc) `[Gemini]`
- [ ] Dead-drift vs drag visual cue; drag refusal readable on the water `[Gemini]`
- [ ] Kebari "sasoi" pulse: optional twitch entices fish in slow pools, spamming spooks `[Gemini]`
- [ ] Wading (wade animation exists) into shallow water
- [ ] Fly size as a gear choice (DESIGN light gear: fly, fly size, tippet)
- [ ] Hatch check: net the drift / flip a rock to see active insects (P1 basic, P2 full)
- [ ] Spooking + drag + strike window + short fights tuned after playtests `[Topher: numbers are starting points]`
- [ ] Trophy fish per area with time/season conditions

## 5. World: areas, seasons, time, weather
- [x] P1: stream (area 1) + area 2 + hub *(2026-12-08)*
- [ ] P3: 8-10 areas total, each with own look, fish species, insects, populations `[Topher]`
- [ ] P3: 4 seasons (add summer, winter as data + art) `[Topher]`
- [ ] Weather from data: morning mist burning off, sunbeams, drizzle that triggers hatches and shrinks spook radius `[Gemini]`
- [ ] "Sit & Watch": sit on a boulder, camera widens, HUD fades, ambience swells `[Gemini]`
- [ ] Ecology per water: populations, release adds, keep subtracts, spawning, floor above zero (done B3; tune)
- [x] Travel between areas: walk the town roads to signposted exits; sprint on Shift [Topher 2026-12-13]

## 6. Insects (P2)
- [ ] Bug net catches flying insects `[Topher]`
- [ ] Flip rocks/logs for crawlers `[Topher]`
- [ ] Insects become flies or bait, and are the hatch clues `[Topher]`
- [ ] Fly patterns incl. kebari and keiryu-style hooks `[Topher]`

## 7. Gear, tiers, loadouts (P2)
- [ ] Five tiers everywhere: 5 rods, 5 fly effectiveness levels per pattern, 5 fish size/value tiers `[Topher]`
- [ ] Soft gating: gear sets the biggest fish you can land; areas have tier ceilings `[Topher]`
- [ ] 3-4 collapsible rods carried as loadout presets (rod + line + fly/bait), e.g. 3.9 m level line + kebari, 2.7 m braided + keiryu `[Topher]`
- [ ] Vests change how many items/loadouts you carry; hats can hold extra flies `[Topher, Gemini]`
- [ ] All gear effects through the one Modifiers pipeline (foundation done B1)
- [ ] Idle fishing bonuses from gear, still never out-earning active `[Gemini]`

## 8. Hub town
- [x] P1: trading post (fish market + one counter) *(2026-12-08)*
- [ ] Later: separate fish market, rod store, line store, fly store `[Topher]`
- [ ] P4: museum; P5: pet store, outfit shop `[Topher]`

## 9. NPCs
- [ ] Truth rule always: game computes facts, model only phrases them `[Claude, core]`
- [ ] Persona blocks per NPC (background, quirks, opinions) and re-run the gauntlet: scores must not drop `[Topher]`
- [ ] NPCs react to your recent catches/releases/trophies `[Gemini]`
- [ ] NPCs animate: walk around, occasionally cast, idle at their spot `[Topher]`
- [ ] Quest-critical lines pre-written and pre-voiced, never from the model
- [ ] P6: voice input (speech-to-text front end into the same text path) `[Topher]`

## 10. UI
- [x] Ultra-minimal live HUD: time, creel, active fly in a corner; display names only *(2026-12-08, B8)*
- [x] Field notebook (Tab/N), 2-page spread, 4 tabs: Gear & Loadout, Stream & Notes, Creel & Camp, Catch Catalog *(2026-12-08, B8)*
- [ ] Ask panel with 4 suggestion chips + typed questions (done B4)
- [ ] Settings: player chooses whether the clock pauses while the notebook is open (default pause) `[Topher]`; volume, text size

## 11. Museum and cooking (P4)
- [ ] Museum: every species caught + record catches (catalog tab seeds it) `[Topher]`
- [ ] Bring fish home, cook dishes for buffs (easier fishing, faster movement, higher sell price) `[Topher]`

## 12. Pets, outfits, home (P5)
- [ ] Pets: several dog breeds (a corgi, obviously), cat colour patterns, birds, odd ones (a python that follows you) `[Topher]`
- [ ] Pet sprite layer on the angler's animation clock (foundation 5)
- [ ] Outfits: hats (wide-brim, baseball cap), vests, shirts, pants as modular layers `[Topher, Gemini]`
- [ ] Player's home: relax, cook `[Topher]`

## 13. Tech and packaging
- [ ] Bundle game + NPC model + Kokoro into a standalone build/tarball for friends `[Gemini]`; all paths relative
- [ ] Save/load everything, versioned (done B1)
- [ ] Areas, seasons, hatches, species, insects stay pure data: adding one never edits .gd `[foundation]`
- [x] Test runner never hangs (B5.1) *(2026-12-08, 63950cd)*
- [ ] Performance check with the NPC model on the GPU beside the game

## Release (when the game is done) [Topher 2026-12-09]
- [ ] Export filters: ship only the game (exclude `tools/`, `tests/`, `crew/`, `art/`, `shots/`, `research/`, `docs/`, all `*.md`). The repo stays the workshop.
- [ ] The game calls `tools/kokoro-say` (NPC voices) and needs `tools/npc-serve` (NPC chat model) at runtime: decide for release: bundle a small model + TTS, make NPC chat optional, or replace it with written lines.
- [ ] Strip test-only autoloads and hooks from release builds (`GshotDriver`, autoplay/keybot, skip-title flag).
