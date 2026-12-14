# Tenkara Morning (working title) - Design

Written 2026-12-08; world map updated 2026-12-13 (Cedar Town replaces the hub; lower stream retired). Items marked **[my call]** were decided by Claude, not by Topher.

## Intent and why
A cozy third-person tenkara fishing game in an HD-2D look (pixel-art sprites standing in a real 3D world, tilt-shift depth of field, glow, dynamic light, like Octopath Traveler), built almost entirely by a local coding agent (Pi running Qwen4-35B-A3B) to find out whether it can finish a real game with a real toolchain. The first build is a reusable **skeleton plus 1-2 levels**: new levels must be addable as data and art, not code.
What makes it special: the locals are small on-device language models you can ask free-form questions ("what flies are working? where's the hot water? what's the biggest fish you caught?"), and **their answers are true**. The stream has hidden systems (hatches, time of day, seasons, hot spots, fish population), and an NPC's tip actually makes you catch more fish.

## Goals
- A complete start-to-finish loop: title, Cedar Town, level 1, level 2, end screen, with **no soft-locks**.
- Tenkara fishing that is learnable and has depth: read water, present the fly, strike the rise, short fight, net, keep or release.
- True, useful NPC answers, spoken aloud (Kokoro) with subtitles that never clip or cover the play area.
- Keep-or-release ecology and a sell-for-gear economy that make the choice matter.
- A skeleton where a new level = a new scene + a data file.
- Every milestone is checked by looking at the running game, never by claim alone.

## Non-goals
- No combat, no survival, no multiplayer, no mobile build.
- No speech input in the first build: typed questions only. **Voice input is a planned later phase [Topher]**, so the NPC question path must take plain text from any source, keeping a speech-to-text front end easy to add later.
- First build: 2 seasons, 2 levels and 1 town (Cedar Town, which replaced the original small hub on 2026-12-13). **The long-term target is 4 seasons [Topher]**, so every seasonal table, palette and hatch schedule must be written for N seasons from day one (adding summer and winter = adding data and art, not code).
- Idle-fishing numbers are a starting point and expected to be tuned after playtesting [Topher].
- Not shipping to Steam; this is a capability test and a framework.

## Anti-goals (a technical success that is still a failure)
- An NPC that says something false or invents a fly, place or fish that is not in the game.
- Art that looks inconsistent (mismatched pixel sizes, palettes, outlines) even if every file loads.
- A game that "runs" but was never seen by the builder in a screenshot.
- Idle fishing that out-earns active play, or a keep-everything strategy that wins with no downside.

## Constraints
- Machine: Tomato (Omarchy Linux, RX 6700 XT 12 GB, 12 threads, 62 GB RAM). Metric units everywhere.
- GPU share: during development, Qwen4 holds nearly all VRAM. Image generation and model tests swap it out (batch them; use the existing idle-guard). When the game runs, the NPC model runs on the GPU beside it and Qwen4 is stopped. **[Topher's call]**
- Godot 4 (installed by Topher: `sudo pacman -S godot`, 4.7.2 available). Blender 5.3.0 headless via the existing blendkit (no rigging or animation support). Kokoro TTS via the venv at `~/.local/share/hermes-tts/.venv`.
- The game and its NPC model + TTS are launched together by one launcher; no fallback code beyond a clear error if a sidecar fails to start. **[Topher's call]**
- The builder (any LLM agent; was planned as Pi/Qwen4, now Gemini in Antigravity) does the build. It sees the game only through the tools below, and must open the screenshots it takes.

## Approaches considered
**Art.** A: HD-2D from our pipeline (Blender builds world and renders pixel sprite sheets). B: AI-generated pixel sprites (ComfyUI) plus Blender world. C: flat 2D in Godot. **Chosen: B with A as the fallback.** A sprite must pass a scripted acceptance test (size grid, palette limit, transparent background, silhouette match against a Blender reference). Static art (fish icons, portraits, props, UI) tries B first. Animated characters are expected to fall back to A, because frame-to-frame consistency is where generators fail; this is tested on day one, not assumed. **[my call on the acceptance test and the expected split]**
**NPC model.** Raon-1 Nano (Krafton, Apache-2.0, 1.5B effective; needs Krafton's llama.cpp fork, Vulkan build; thinking mode is on by default and has to be limited) vs a small stock model on stock runtimes vs scripted-only lines. **Chosen: Raon-1 Nano if it passes an NPC gauntlet at milestone 0, otherwise a small stock model. [my call]** The card documents no game-NPC prompt convention, so we verify instead of assuming.
**Fishing.** Hands-on short minigame **(chosen, Topher)** vs hands-off timing tap.

## The game
### Core loop (active fishing)
Walk the bank or wade, pick a lane, cast (a flick), watch the drift, strike inside a small window when a rise ring appears, fight (keep the rod tip up, do not over-lift; tippet can snap), net, then **keep or release**.
Included mechanics: hatch check (net the drift / flip a rock to see which insects are active), short fights (10-25 s), trophy fish that appear only under the right time and season, limited creel, light gear choices (fly, fly size, tippet only), fishing journal, spooking (repeat casts to one lane make fish wary), simple drag (a fly dragged across the current is refused). Excluded: the Stardew catch bar, barbless-hook flavour.
### Idle fishing **[Topher's rule; numbers are my call]**
Sitting at the camp chair fishes for you with the currently selected fly and lane. Idle bites come at about one third the active rate and only produce fish up to about 40% of a species' maximum size. Trophies and the biggest fish are active-only. The creel limit applies; idle stops when the creel is full. Idle fish follow a player setting (default: release). Idle must never out-earn active play (tested by a simulation script).
### Hidden systems (data-driven, one table per level and season)
- **Time of day** and **two seasons** (spring and autumn, **[my call]**): each sets palette, weather, hatch schedule and fish behaviour.
- **Hatches:** which insect is active when; which fly matches; a matching fly lengthens the bite window.
- **Hot spots:** lanes, pools, boulders with a quality score per species per season/time.
- **Ecology:** each water has a population per species. Release adds to it; keep subtracts. Each season, spawning adds growth capped by what the water can hold. Bite rate scales with population. There is a floor above zero so over-keeping can never soft-lock. **[Topher's idea; the formula is my call]**
- **Economy:** kept fish sell at the Cedar Town fish market (Hana); price scales with size (and idle fish are small, so cheap). Money buys rods, line, tippet and flies. Better gear (not a key item) is what makes level 2 worth fishing. **[Topher 2026-12-08: soft gating only]**
- **Movement [Topher 2026-12-13]:** walk by default; hold **Shift** to sprint (the town is 100 m across and walking it is too slow). Sprint uses the existing `run` animation, does not work while wading or fishing, and has no stamina meter **[Claude's call]**. Speed comes from `data/tuning.json`, not code.
### NPCs
- **Truth rule:** the game computes the truth (hatch, hot spot, recent catches from the journal, prices) and builds a small fact sheet for each question. The model only phrases facts it is handed and says it does not know otherwise. Quest-critical lines (what to do next, where the level 2 gate is) are pre-written and pre-voiced; the model never carries them.
- **Questions:** typed, with 4 suggested chips ("What's working?", "Where's the hot water?", "What's your biggest catch?", "Where's the tackle shop?"). **[my call]**
- **Voice:** every reply is spoken with the local Kokoro model, generated per sentence so audio starts early; subtitles are letterboxed and never cover the water.
- **Verification:** a script asks N canned questions per level/season and fails any answer that states a fact not in its fact sheet.
### Scenes (first build)
Title screen; Cedar Town (start area: fish market with Hana, Dot's tackle shop, the player's house); level 1 = upper Cedar Brook (`stream2`, west exit, the Old Ranger as its guide NPC); level 2 = Circumference Pond (east exit; replaces Mirror Pond [Topher 2026-12-13]); end screen. **No locked areas [Topher 2026-12-08]:** level 2 is walkable from the start, but low-tier gear cannot land most of its fish; better gear from Dot's tackle shop in town is what opens it up. The run ends when the player lands level 2's trophy fish; free play continues afterwards. **[my call]**
### World map (current, [Topher 2026-12-13])
- **Cedar Town** is the start area and the only hub: a 100 m radial town with 8 road exits. Building interiors will be their own scenes, each with its own triangle budget [Topher 2026-12-13].
- Live exits: **W -> upper Cedar Brook (`stream2`)**, **E -> Circumference Pond** (first still water out the east road; design: `~/Games/vibes/tenkara-reference/trellis-test/out/pond_terrain/DESIGN.md`). N (Alpine Trail) and S (Coast Road) are closed barriers; NE/SE/SW/NW are reserved for future areas. New areas attach to these exits.
- Each water area has one exit back to town (`to_town`), reachable on foot from its spawn.
- **Retired [Topher 2026-12-13]:** the original lower stream (`stream`) and the hub trading post (`hub`). Their species, NPCs and shop move into `stream2` and Cedar Town; their data and scenes are deleted. Do not re-add them.
- **Shelved [Topher 2026-12-13]:** Mirror Pond (`pond`) is unhooked from the east exit when Circumference Pond lands. Its data and scene stay in the repo for a later rework into something more exciting; its species and the level-2 trophy move to Circumference Pond.
- Every area must be reachable from town (shelved areas excepted, listed in the guard test), and every signpost must point at an area that exists or be explicitly closed/reserved (guard test).
- Budget per scene: <= 1,000,000 primitives and <= 450 draw calls. Keep the town well under the cap (target < 900,000) so dressing has room.

### Look
HD-2D: 3D terrain and props from Blender; pixel-art sprites (angler, NPCs, fish) as billboards; tilt-shift depth of field, glow, warm dynamic light, season palettes. Camera: fixed three-quarter angle that follows the angler, never clipping terrain.

## Long-term vision and progression [Topher's vision; structure and order are my calls]
Target after many phases: **8-10 areas**, each with its own visuals, fish populations, fish species and insect species; **4 seasons**; Cedar Town as the hub, with a fish market, rod store, line store and fly store, later a museum, pet store and outfit shop; the player's own home.
- **Five tiers everywhere:** 5 rods, 5 effectiveness levels per fly pattern, 5 fish size/value tiers. Bigger fish are worth more.
- **Soft gating through gear [Topher]:** every area is walkable once the player can afford the trip; there are no hard locks. Gear sets the biggest fish you can land (a tier-2 rod and tippet snap on tier-4 fish). Areas offer fish up to a tier ceiling, which draws players toward better gear naturally.
- **Insects are a resource:** a bug net catches flying insects; flipping rocks and logs finds crawlers. Insects become flies or bait and are also the hatch clues. Fly patterns include kebari (the Japanese reverse-hackle fly) and keiryu-style hooks.
- **Loadouts:** the player carries 3-4 collapsible rods, each a preset of rod + line + fly/bait (e.g. a 3.9 m rod with level line and a kebari; a 2.7 m rod with wind-resistant braided line and a keiryu hook). Vests change how many items and loadouts can be carried.
- **Museum** shows every species caught and the record catches. **Cooking:** bring fish home and cook dishes that give buffs (easier fishing, faster movement, higher sell price). **Pets:** several dog breeds, cat colour patterns, birds, and odd ones (a python that follows you). **Outfits:** hats (wide-brim, baseball cap), vests. **Home:** a place to relax and cook.
### Phase order [my call]
1 Skeleton (2 areas, core fishing, hidden systems, NPCs) . 2 Insects, tiers, loadouts . 3 Areas 3-10 and seasons 3-4 . 4 Museum and cooking buffs . 5 Pets, outfits, home . 6 Voice input.
### Foundations phase 1 MUST include (so later phases do not force a rewrite) [my call]
1. **Save/load** of all progress (money, gear, journal, populations, time, season), versioned so old saves keep loading.
2. **One item and tier registry:** rods, lines, flies, insects, fish, food, outfits, pets are all data records with a tier and a type. Adding an item = adding data.
3. **One modifier pipeline:** gear, vest, hat, pet and meal effects all enter the same stat-modifier system (bite window, move speed, sell price, carry capacity), never special-cased.
4. **Loadout data model:** the active rod, line and fly/bait come from a loadout record, even if phase 1 ships with a single loadout and no vest.
5. **Layered angler sprite:** body, hat, vest, held rod and pet are separate sprite layers sharing one animation clock, so outfits never need every combination drawn.
6. **Areas, seasons, hatches, species and insects are data**, written for N areas and N seasons.
7. **NPC question path takes plain text** from any source (typed now, speech later).

## Toolchain (built before the builder starts; I am the bumper rails)
- **`gshot`** (new): leak-proof Godot screenshot harness. Hard timeout, exit trap that always kills Godot, scripted input and camera, screenshots out, plus an `--autoplay` bot mode that plays a level headlessly for the no-soft-lock test.
- **`kokoro-say`** (new): `kokoro-say "text" --voice <v> -o line.wav`, wrapping the existing venv.
- **NPC sidecar launcher** and a mini **NPC gauntlet** (uses the model-gauntlet method).
- **Sprite acceptance test** script; **`GODOT-NOTES.md`** (layout, importing `.glb`, headless rules).
- Existing: blendkit (`bk-*`), ComfyUI image helper with the idle-guard. The old browser harness `shot.sh` stays as is (it is for web games); it is not Blender's. **[correction to the earlier "bshot" naming idea]**
- A project-level `AGENTS.md` tells the builder what each tool is, where it lives, and the rules.

## Milestones (builder drives; stop at each checkpoint)
M0 toolchain + gauntlets (NPC model, sprite pipeline day-one test). M1 Godot skeleton: HD-2D scene, angler sprite, camera, depth of field, `gshot` frames. M2 fishing loop. M3 hidden systems, ecology, creel, economy, journal. M4 NPCs + Kokoro + subtitles. M5 level 1 complete. M6 hub + level 2 + gate (the hub was later replaced by Cedar Town, see World map). M7 full audit and no-soft-lock autoplay of both levels, ending in a punch list.

## Left to the builder
Exact data schemas, node layout, formulas and balance numbers (subject to the rules above), sprite resolution and palette (must be one global standard, recorded in one file), NPC prompt wording.

## Art pipeline findings
Adopted 2026-12-12: master palette, 64 px/m texel density, licensing flag, Godot import traps. See `docs/art/pixel-pipeline-findings.md`.
