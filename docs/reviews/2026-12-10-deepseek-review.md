# Tenkara Morning — Senior Design & Creative Review

Reviewer: DeepSeek v4.1 (OpenRouter), run from the prompt written for Gemini "Carbon" (Carbon's own run timed out with no output). It wrote "Carbon" in places below; read that as "the reviewer". Note: DeepSeek is also the crew's job reviewer, so this is not a fully outside opinion.

> **Fact-check by Claude, 2026-12-10** (claims checked against the code):
> - Confirmed: pond bite rate uses iwana's population (`fishing.gd:553`); hard gear gate `min(rod, tippet)`; ending is a string compare in `complete_net()`; 8 m fish clamp; 18 autoloads incl. GshotDriver/KeyBot; `area_base.gd` 1,313 lines; no shaders; ppu 32 manifests.
> - Wrong: sprites are **not** unlit (`character_sprite.gd:43-45` sets `shaded` and shadow casting on; what is missing is normal maps / the look). `Image.load_from_file` is a dev-only fallback after `load()`, not an export break. "FISHING-REWORK calls jun the reverse style" is not in that file. Ayu is overstated: an ayu kebari (fly) tradition exists; the real issue is habitat (mid/lower river).
> - Dated: the binary rod tip was replaced by the m2-rodtip band on the integration branch, which this review skipped on purpose.
> - Topher's answers to §8 are in ROADMAP.md §0 (2026-12-10).
Date: 2026-12-10
Commit reviewed: `main` @ d7d6989 (ahead of origin by 2). In-flight crew milestone `m2-rodtip` left untouched.
Scope: read `DESIGN/PLAN/ROADMAP/PROGRESS/HANDOFF/LESSONS-LEARNED`, `FISHING-REWORK.md`, `GEMINI-IDEAS.md`, `ENVIRONMENT.md`, `research/*`, `AGENTS.md`, `GEMINI.md`, `CREW.md`, the `docs/superpowers/specs` crew design; read `data/` in full; read the fishing/world/NPC/UI code and `area_base.gd`; read the test suite; opened the art and the screenshots; ran the unit suite and a fresh keys-only full-game capture.

Everything below is marked either **[checked]** (source given, at the end) or **[opinion]**. Where a repo doc and the tree disagree, I trusted the tree.

Screenshots I took this session (all under the repo, from a fresh `tools/gshot tests/scenarios/b9_full_loop.json` run):
`shots/viv_b9_full/{01_title,02_hub,03_stream_arrive,04_first_caught,05_fight,08_shop_open,09_shop_sold,10_bought_rod,11_bought_tippet,12_pond_arrive,13_pond_caught,14_end_screen}.png`. Earlier frames I also opened: `shots/angler/01_idle.png`, `shots/art3_ui/03_stream_cam_after.png`, `shots/r3_drift/{01,03}.png`, `shots/carbon_r2_2/05_fight_surge.png`, `art/review/angler_v2_views.png`, `art/outgoing/angler_turnaround_current.png`, `art/characters/angler_v2/idle_front_0.png`.

---

## 1. Verdict (one page)

**What this is.** A Godot 4.7 HD-2D tenkara-fishing skeleton with a real toolchain behind it. Two fishable areas (Cedar Brook stream, Mirror Pond), one hub (Cedar Trading Post), two seasons, 13 fish species, 6 insects, 7 flies, three rods/tippets/lines, a functioning keep-or-release ecology, a journal, and two live-LLM NPCs (Old Wren, Dot) whose answers are checked against a computed fact sheet. It plays start-to-finish by keyboard (a bot does it) and 128 unit tests pass. The fishing loop has been reworked three times (R1 reach/aim, R2 rhythm cast, R3 drift/drag/rod-tip/sasoi) and now models the genuine tenkara ideas: reach = rod + line, a dead drift that depends on holding the line off the water, drag that gets the fly refused, and *sasoi* pulsing.

**What it could be.** A small, quiet, beautiful thing: the *one rod, one line, one fly* constraint treated with respect, the drift as the whole game, a real morning on a real stream you can name. The design instinct is unusually good, and the NPC truth system (an NPC that can only phrase facts the game computed) is the most original idea in the whole project. The prize is real.

**Is it on track? Partly — and the part that is off is the part Topher judges by eye.**

- The *engineering* is ahead of schedule: data-driven areas, versioned saves, a green 128-test suite, and a genuinely clever multi-agent build system. This is the "boring" work most hobby projects never do, and it is done and verified.
- The *look* is the furthest from the goal and the least addressed. The goal is Octopath Traveler. What exists is a lit-flat greybox: a green box for the bank, a low-roughness box for the water, `SphereMesh` boulders, `CylinderMesh` cone trees, and mannequin sprites with no faces. The single element that *defines* HD-2D — lit, shadow-casting pixel sprites — is not built, and there is not a single shader anywhere in the project. **[checked — see §4 and §5]**
- The *feel* is caught between two games. The stated goal is "cozy and calm"; the loop being tuned is a rhythm/steering minigame (12-to-2 cast beat, 0.6 s strike window, side-pressure fight with a snap threshold). Topher's own R3 note — rod-tip control "too twitchy," no "good" zone — is the symptom, and it is being patched rather than questioned.

**The three biggest risks**

1. **The look has no path to the goal, and it is a pipeline problem, not a polish pass.** The sprites are `Sprite3D`, which has no normal-map slot in Godot 4, so they cannot be lit softly or cast real shadows; the game has zero shaders; the water is a flat box with no surface shader. Reaching "Octopath" is a change of rendering foundation (QuadMesh + spatial shader + a water shader + real geometry), not a weekend of colour tweaks. Every week of Phase-2 content built on the current foundation is a week spent dressing a room whose walls are the wrong shape. **[checked — HD-2D brief, §4]**

2. **Design drift away from "cozy."** ROADMAP/DESIGN keep accreting (8–10 areas, 4 seasons, museum, cooking, pets, outfits, 5 tiers everywhere) while the core verb is being tuned toward a skill/twitch game. The cozy-fishing research is blunt: pick one emotional axis and serve it; the genre's best-selling example (Stardew) admits its fishing "starts out too hard," and its own designer calls that a regret. A game called *Tenkara Morning* that can snap your tippet because your rod-tip jittered is not calm. **[checked — cozy brief, §3]**

3. **The process optimizes metrics that are not the product.** The crew's definition of "done" is "the check passed" (tests green, bot finished). A fresh capture shows the bot finishing the whole game with 30–50 catches and **`snaps: 0`** — i.e. the fight, as tuned, is close to un-losable — while the frames show greybox. The system is good at producing *green tests*, and Topher's acceptance bar is *does it look and feel right*. The gap between those two is where projects stall.

None of these is fatal. But #1 and #3 are structural; #2 is a decision.

---

## 2. Core loop and feel

**The loop as built** (`fishing.gd`, `area_base.gd`, `drift.gd`, `fight.gd`): walk → stand still → a free reticle appears and a large white *reach ring* shows your range → `lock_aim` fixes a point → hold `cast` to swing the rod 12↔2, release in a green window → the fly lands, the drift begins → hold the rod tip high (`aim_up`) to keep the line off the water → a rise ring appears → tap `strike` inside 0.6 s → a 1D side-pressure fight (push the rod *opposite* the fish's run; ease on a surge) → net → keep or release.

**Minute to minute.** Casting is the best-specified part: the 12-to-2 drill is authentic tenkara **[checked — tenkara brief §5]**, and the reach ring makes "your feet are the reel" literal (the starter reach works out to ~3.7 m, so the far seam is unreachable without wading — good). The drift, though, is still half a mechanic: the player's only control is a single binary "tip high / tip low" key (`rod_tip_height`, `drift.gd:54-84`), gate at a hard threshold (`drag_tip_clean_base = 0.72`). The docs describe the intended subtlety — "the line goes taut, then slides off in the fish's direction" as the *primary* take cue — but what the code presents is a **rise ring plus a 0.6 s timing tap** (`fishing.gd:610-622`, `bite.gd`). The cue Topher specifically cares about is documented and not built.

**Hour to hour.** There is no hour-to-hour yet. Bite cadence is a fixed ~4.8 s base wait (`fishing.gd:547`), fish take identically (per-species take styles and fake-outs are R4, unbuilt), and once you own the rod/tippet that caps the pond, the loop has nowhere to go. The autoplay numbers tell the story: three seeds produced **47 / 32 / 31 catches with zero snaps**. A game whose entire risk model produces zero failures over a full run is not yet a game you *play*; it's a game you watch resolve. **[checked — PROGRESS.md R3 log + my capture]**

**Where it is fiddly or unfair.** (a) The 0.6 s strike window is tight for the stated tone (Animal Crossing's "cozy" equivalent lets you be late without scolding you). (b) Aim is moved by arrow-keys/right-stick at 4.2 m/s, so hitting a 1.2 m lane is fiddly — fine with a mouse, tiresome on a keyboard. (c) The drag "refusal" is signalled by a V-wake that, at the current art scale on a flat blue plane, is a hard-to-see white chevron. (d) The fight reduces to one rule ("push the opposite way") that is identical for an 8 cm sculpin and a 68 cm koi except in duration; the *"big fish runs toward cover, your feet are the reel"* fantasy in the design brief is not in the code.

**Is the tenkara authentic, and where would an angler wince?** The bones are right and earn a smile: the dead drift, drag/refusal as the failure state, *sasoi*, line-off-the-water, reach = rod + line, no reel, and "pulse 1–2 times, don't spam" (spamming genuinely spooks fish — well attested). Winces:

- **"Ayu Sweetfish" as a Tier-1 mountain-stream fly target** (`species.json:31-43`). Ayu is a herbivorous, algae-scraping, strongly territorial lower-river fish, taken mainly by live-bait *tomo-zuri* on 8–10 m rods, essentially never on a fly. Putting it in the same water as iwana/yamame is the clearest inauthenticity in the data. **[checked — tenkara brief §7]**
- **Sakasa kebari as the starter/default fly** (`items.json:111-119`, `fly_kebari_t1` "Sakasa Kebari"). Sakasa (reverse-hackle, 逆さ) is the *iconic* but a *minority* tie — one survey puts long/reverse hackle at ~12% of Japanese patterns vs ~38% "normal" (futsuu). The game does have a `fly_futsuu_kebari`, but the free starter is the exotic one. Also: the `FISHING-REWORK` brief labels "jun" as the reverse style — that's a mislabel; sakasa is the reverse style. **[checked — tenkara brief §3]**
- **The net (tamo).** The game assumes a landing net as gear. Traditional Japanese commercial anglers (*shokuryoshi*) often used none, beaching fish on the bank; the angled tamo came from ayu fishing culture. Minor, but a "respect" project should know it. **[checked — tenkara brief §8]**
- **A trophy koi (a carp) as the climactic end-game fish in a stillwater pond.** Tenkara is a stream method; carp/koi are not tenkara targets. The pond reads as a soft-gated bolt-on, and the finale being a fish real tenkara anglers never chase undercuts the theme. **[opinion + checked §7]**

Net: **the mechanics are more authentic than almost any fishing game I've seen.** The theme is being let down by the species list and by a loop that is drifting toward arcade. The drift — the thing that makes tenkara *tenkara* — is the least-finished system.

---

## 3. Design and direction

**Progression & economy.** Three rods (3.3/3.6/3.9 m), three tippets (4X/3X/2X), three level lines + 7 flies; sell prices by tier `[10, 25, 60, 140, 320]` (`tuning.json`). Release pays a small bounty, which is a *good* idea — it stops "keep everything" from dominating. But the gating is a hard gate wearing a soft hat: the landable fish tier is `min(rod.max_fish_tier, tippet.strength_tier)` (`fishing.gd:625-635`), and the starter bamboo rod + 4X tippet cap you at tier 2, full stop. You cannot "skill" your way to a tier-3 char on tier-2 gear — the earlier "you can land +1 tier, hard" promise from `FISHING-REWORK §0` is **not** what the code does (the code snaps it). So the pond isn't soft-gated; it's price-gated. That's fine for a short game, but it isn't the design the docs claim, and it makes the trophy a shopping trip.

**What to cut.**
- **Ayu** (`species.json`). Replace with a real stream species or drop it. It is the one entry a tenkara angler will point at.
- **Sakuramasu (tier 4) in the stream** (`species.json:137-148`). A 4th stream species reachable only after you've already bought the endgame rod adds roster without adding play.
- The **"0/8 / none"** chip in the top HUD (`fishing_hud.gd`) — cryptic; looks like a bug.
- Long-term: at least half of the ROADMAP's Phase 3–5 (8–10 areas, museum, cooking, pets, housing, outfits). Pick two that serve "a morning on a stream" and park the rest until the core loop and look are *right*.

**What is missing.**
- **The "Morning."** The title promises mist, low sun, quiet. None of it exists: there is one fixed sun, a Filmic tonemap, and fog with a per-season colour. GEMINI-IDEAS's "Sit & Watch" + morning mist + weather is the single most on-theme unbuilt feature. **[opinion]**
- **A reason to fish the same water twice.** No record chase, no daily/seasonal visible change, no "the water I released into is healthier" feedback loop that a player can *see*.
- **A real ending.** The "ending" is a panel that fires from inside `complete_net()` when the species id is `fish_koi_trophy_t4` (`fishing.gd:694-695`). DESIGN itself still lists the end condition as an open decision. A cozy game's ending is a beat; this is a `String ==`.

**NPCs.** Two, and the concept is the project's best asset. The fact sheet is computed truth and the model may only phrase it (48/48 on the truth gauntlet) — that's a genuinely novel "the tip actually helps you fish" hook. But the persona is a single sentence (`old_ranger.json`, `shopkeeper.json`) and the sheets are still thin (ROADMAP admits ~half of some answers were "I don't know"). If there is one thing worth over-investing in, it is this: **more NPCs, richer personas, and sheets that know everything the game knows.** The LLM NPC is the reason someone tells a friend about this game.

**Comparisons.**
- **Cast n Chill** (the stated look reference) proves the audience wants a *passive* mode. Tenkara Morning has an `Idle` system (camp chair; ⅓ rate; ≤40% size; never trophy) — good — but it is bolted on and not framed as the "watch the water" beat it should be. **[checked — cozy brief]**
- **DREDGE** proves a legible, low-friction verb is load-bearing *atmosphere*, not just mechanics. Here the verb is not yet low-friction (twitchy rod tip, tight window). **[checked]**
- **Animal Crossing** proves the fake-out (a bite you can *lose*) is what makes patience feel earned. Tenkara Morning has no fake-out (R4). **[checked]**
- **Stardew** is the warning: a hidden-threshold fight that starts hostile is the genre's most-cited turn-off. **[checked]**

**What would make it memorable:** stop being a minigame collection and become a place. The false-cast drill, the take, and the release are the drama; the morning, the mist, the NPCs who know your catches, and one honest piece of water you learn by heart are the memory. The current build has the drama's skeleton and none of the place.

---

## 4. Look and sound

**What I actually saw, honestly.** There are two projects in these frames.

*Genuinely good:* the **title screen** (`shots/viv_b9_full/01_title.png`) — hand-drawn key art of a mountain stream with a casting angler, a warm gold serif logo, a procedurally-drawn fishing line arcing from the logo's rod. It is cozy, it is professional, and it is the only thing in the build that already *feels* like the game on the box. The **UI** is also good: the shop (`08_shop_open.png`) is a wood-framed panel with readable rows, real item icons, and a proper selection preview; the catch panel and the notebook are consistent, warm, and legible. The fish/fly/insect/item sprites are competent pixel art. **The static art pipeline (Nano Banana → sheet-chop → sprite-check) is working and it is a real asset.** **[opinion + checked — art/README.md]**

*Rough:* everything you move through. The **world** is `BoxMesh` bank + low-roughness `BoxMesh` water + `SphereMesh` boulders + cone cows (`area_base.gd:1229-1280`); the pond (`12_pond_arrive.png`) is a flat blue blob with flat green lily-pad discs. The **characters** are 64 px mannequins with no faces (`game/assets/characters/angler/`, `angler_turnaround_current.png`) — the "so bad" sprite is exactly as bad as Topher said. There is **no water shader** (the water is a box with `roughness 0.18`), so seams/foam/pockets — the whole "read the water" pillar — are white `MeshInstance3D` bars laid on a plane. The **rod and line** are 2–3 px flat `RibbonMesh` strips (`area_base.gd`, R3), which is why Topher called them "a skeleton." There is **no lighting on the sprites** (they are `Sprite3D`, unlit by design), so they sit on the world like stickers. DOF exists (`area_base.gd:1303-1310`, blur 0.12, far 22 m) but at these distances it is invisible; the "tilt-shift look" in the docs is aspirational, not present. The season palettes are just sky/sun/fog colour swaps and the two "seasons" are spring green and autumn green.

**The v2 angler.** This is the good news and the reason to be optimistic. `art/characters/angler_v2/idle_front_0.png` is a 128 px, ~7-heads-tall, realistic adult — straw hat, olive vest, khaki pants, boots, a net on his back — and it is *not* chibi. It is a large, obvious upgrade over the in-game mannequin. It also fixes a real technical bug: the current sprites are 64 px at `ppu: 32` (manifest), i.e. the characters' art-pixels are **twice** the size of the world's texels, which is exactly the "cut-and-pasted" scale mismatch the HD-2D research names as the #1 tell. v2 at 128 px / 64 px-per-metre puts sprites on the world's grid. **Shipping v2 is the highest-value single change available.** **[checked — HD-2D brief §3.4, §4; manifest.json]**

**Why the look isn't Octopath, precisely.** HD-2D's defining trick is **lit sprites that cast shadows**: a point/directional light both illuminates the pixel character *and* the character throws a shadow on the ground. That is what sells "2D character in a real 3D world." On Godot, `Sprite3D` cannot do it well (no normal maps; billboard shadow-casting is fiddly), so the standard solution is a `MeshInstance3D` + `QuadMesh` + a spatial shader that billboards manually and takes a normal map — plus blob/`Decal` contact shadows as a safety net. **This project has zero shaders** (`grep -rl shader_type game/` is empty). So the look is not "HD-2D with rough edges"; it is *not HD-2D yet*. **[checked — HD-2D brief §3.1-3.2, §4; repo grep]**

**Concrete fixes, priority order.**

1. **Ship the v2 angler and rebuild the NPCs at the same density (128 px, 64 px/m).** This is free-looking quality — the art exists — and it fixes the scale mismatch. **[S, asset/wiring; human-approved art, crew can wire]** *(Do this first; it changes every frame.)*
2. **Write the water shader and the StreamField flow map.** Water is the subject. A single flow/depth/turbulence map feeding a surface shader (seams, foam, a 16-slot ripple ring-buffer for the fly/rises/footsteps) turns "read the water" from a white bar into the pillar. **[M–L; a stronger model or a human shader author; the crew can wire params]** The `ENVIRONMENT.md` plan is already correct — it just isn't built.
3. **Make the sprites lit.** QuadMesh + spatial shader (billboard + normal map) for the angler and NPCs, so lights light them and they drop a contact shadow. This is the Octopath trick and the difference between "sticker" and "HD-2D." **[M; human/premium]** Add a blob shadow immediately as a stopgap.
4. **Replace the greybox with one real Blender zone** (Cedar Brook: sculpted bank, rock shapes, foliage, a real stream bed). Don't rebuild all three areas — prove the pipeline on one. **[M–L; human in Blender + crew for placement data]**
5. **Tune the post stack to the ENVIRONMENT.md numbers:** AgX (currently Filmic), glow 0.25–0.40, low warm dawn sun (15°→35°), a thin mist `FogVolume` over the water, DOF <= 0.10, and **a real dawn palette** so "morning" is visible. **[S; crew]**

**Sound.** Synthesized placeholders (one ambience bed per area, ~9 one-shots) that no one has judged by ear. Unverifiable from here and therefore unrated — but note the *design* gap: there is no sound that tells you the state of the drift (the exact channel Cast n Chill leans on hardest). **[opinion + checked — cozy brief]**

---

## 5. Technical health

**Architecture.** Mostly sound and idiomatic for Godot: data-driven (`data/*.json`), a registry, a modifier pipeline, versioned saves, and area loading that doesn't require code changes. Good foundations. Two structural problems:

- **18 autoloads** (`project.godot:9-27`), two of which are test scaffolding shipped in the shipping scene: `GshotDriver` and `KeyBot`. The release checklist flags stripping them, but until then every run carries them.
- **Two god-files.** `area_base.gd` is **1,313 lines** and does input, rendering, HUD mounting, prop/terrain building, fishing visuals, and the environment. `fishing.gd` is **807**. These are exactly the files the crew's ownership model makes every job touch, so they are merge-conflict magnets, and they are the reason a "small fix" job keeps growing.

**Code quality.** Typed GDScript, generally careful. But real latent bugs are visible on a read:
- `fishing.gd:553` — `eco.bite_multiplier(area_id, "fish_iwana_t1")` hardcodes the char for the ecology term, so the **pond's** bite rate is scaled by iwana's population. Wrong system, wrong area.
- The old `cast()`/`drift.step()` path is kept alive *only for tests* (`test_fishing_loop.gd` drives `f.cast(...)`+`trigger_rise()`, the pre-rework API), so the core-loop unit tests exercise a code path the game no longer uses. That is the exact anti-pattern the crew's "breaker" exists to catch — and it is in the *core* tests. **[checked — building docs even admit it: "Preserved legacy step() for test_fishing_loop.gd"]**
- `get_fish_world_pos()` clamps a running fish with `clamp_aim_point(_hook_origin, p, 8.0)` — a hardcoded 8 m reach independent of gear.

**Test quality — do the tests prove real behaviour?** Mostly **yes**, and better than I expected: the world-systems tests (`test_world_systems.gd`) drive the real autoloads through real call paths (ecology floor, idle-vs-active earnings, creel overflow, hitch/hatch truth), and the R3 tests (`test_r3_drift_drag.gd`) explicitly go through `Game.load_area → Fishing.reset → cast_to → advance_time` and are well-documented. That is real coverage. The gaps: (a) the legacy `/cast()` core-loop tests above; (b) **`Autoplay` has two modes and only one is honest.** `_run_natural` uses the real input path (`lock_aim`/`start_swing`/`release_swing`/`sasoi_pulse`) — good. But `_run_campaign` calls `fsh.trigger_rise(sp_id, true)` and picks species by hand (`autoplay.gd:54-55, 89-93`): it proves the *state machine terminates*, not that a player can play. The "no soft-lock" claim rests partly on the cheat path.

**"Verified" claims are inflated.** B1's PROGRESS log describes "a crisp pixel-art angler… with tilt-shift-blurred trees behind him" — the actual frame is a flat greybox with no visible DOF. `AGENTS.md` already forbids this ("Never write verified for something only read"); it still slips. Treat every **[Verified]** tag in the repo as a claim to re-test. `ENVIRONMENT.md` even says so about the research doc; the same scepticism applies to the builder's own logs.

**Performance.** No real profiling exists yet (scene is trivial: a few hundred triangles). The two known issues are the gshot/vsync 1-fps saga (fixed) and the crew's per-job Godot timeout. The release checklist's "performance with the NPC model on the GPU" is unaddressed and will matter once shaders, a second light, and real geometry land.

**What will hurt at release.**
- `character_sprite.gd:67` uses `Image.load_from_file("res://…")`, which **does not work in an exported build** — flagged in `LESSONS-LEARNED.md` and never fixed.
- Test-only autoloads (`GshotDriver`, `KeyBot`) still in `[autoload]`.
- The export filter for `*.json`/manifests is a checklist item, not done.
- The NPC stack (the `npc-serve` sidecar + Kokoro) has **no release story** — the game only works because a local server happens to be running. For friends ("a tarball"), this is the make-or-break.

---

## 6. The process

**Is the AI-crew approach producing good work?** Yes — with a precise caveat. The crew tooling is the most impressive engineering in the repo: git-worktree isolation, per-job file ownership, a command guard, real checks, a two-model review (author never reviews itself), and an opt-in "breaker" that hunts for cheating tests. The pilot (`m0`) and R3 (`m1-r3`) landed real, non-trivial code and merged cleanly. This is not a gimmick; it's a working small-team build system. **[checked — CREW.md, crew-design spec, crew reports]**

The caveat is what the metric rewards. Look at the last run, `m2-rodtip` (the *rod-tip sweet spot* — literally the fix for Topher's top complaint): `merged 6, blocked 1`, and the one job that was **blocked is `rodtip-gshot`** — the job whose entire purpose was to *see the new sweet spot on screen*. It blocked on a `NEEDS:` for a test file it didn't own. So the milestone shipped the *code* for the band/HUD/hint/bots and **did not demonstrate the thing Topher asked for.** That is the whole system in miniature: the crew is excellent at "tests pass" and weakest at "prove it looks right," which is the only thing that's actually being graded.

**Lessons the crew already learned that are right (keep them):** test-first as its own job so the author can't bend the test; checks that fail when the work is skipped; "tests must use the game's real call path" (the pilot's $100 lesson); scope unit checks to the job's own files; `owns` is the whole permission.

**What should change in how jobs are written, reviewed, and accepted.**
1. **Make the frame the gate, not the green suite.** Every visual/job-visible change gets a `gshot` that saves a named frame, and the milestone does not close until a human or a premium model has *opened that frame*. The `m2-rodtip` block is the loop failing to close — fix the *process*, don't just retry the job.
2. **Forbid the crew from tuning feel.** They cannot see and cannot feel. The autoplay bot's "30–50 catches, 0 snaps" is treated as success; it is the opposite. Difficulty, fight design, drift feel, and the take = human/premium only.
3. **Give visual jobs to a model that can see.** A cheap text reviewer cannot judge "does the line read as taut." Route anything ending in a frame to a vision-capable reviewer or to Topher by default.
4. **Fix the blocked-gshot pattern:** when the *demonstration* job blocks on an ownership technicality, that is a queue-design bug — the orchestrator should pre-create the helper test file (or widen the job's `owns`) before the run.
5. **Keep the breaker on for milestones that touch the core loop.** The legacy-`cast()` tests and the hardcoded-iwana bug are exactly what it is for; it was opt-in and off.

**What a human or a premium model should do instead of the local coders:** the look/feel (shaders, lighting, camera, water, the fight/take/drift feel), the architecture surgeries (splitting `area_base.gd`), and anything where the acceptance criterion is a *judgement*. What the local crew should keep doing: data tables, refactors with crisp tests, HUD plumbing, wiring, tooling, self-contained bug fixes, and test authoring.

---

## 7. Prioritised roadmap (the next ~10)

Sizes: S ≈ a day-scale change, M ≈ a focused multi-day, L ≈ a week+. "Who" = local Qwen crew / needs a stronger vision model or human / human judgment.

1. **Ship the v2 angler + fix character pixel density (and rebuild both NPCs to match).** Why: the biggest visual win available, and it fixes a real scale bug; the art already exists. **S–M, human-approved art + crew wiring.**
2. **Build the water shader + `StreamField` flow map + ripple buffer.** Why: water is the subject and "read the water" is pillar #1; today it's a flat box. **M–L, premium/human shader author, crew wires params.**
3. **Make the sprites lit (QuadMesh+shader, or at minimum blob contact shadows).** Why: this is the defining HD-2D element; without it the game is not HD-2D. **M, human/premium.**
4. **Finish the drift and the take (the actual game):** land the in-flight rod-tip *sweet-spot band* (m2-rodtip) as a **cozy** band with a clear good-zone, then implement R4 (the "line goes taut → slides" cue, per-species windows, fake-outs). Why: the drift is the heart of tenkara and currently binary. **S (finish) + M (R4), crew.**
5. **Retune the fight to be cozy, not a twitch check.** Bias to "any sensible input wins," slow the tempo, make the fish's *will* readable, and make the +1-tier skill-landing the docs promise actually possible. Why: `snaps: 0` across full runs = no game; Stardew's regret = the opposite failure. **S, human judgment (design) + crew.**
6. **Replace one greybox zone with real Blender geometry (Cedar Brook).** Why: prove the environment pipeline on one place before touching three. **M–L, human (Blender) + crew.**
7. **The "Morning": Sit & Watch + morning mist + a real dawn palette + data-driven weather.** Why: it's the title, the theme, and the most on-brand unbuilt feature. **M, crew + one human art pass.**
8. **Fix the species list and the ending.** Cut ayu; re-theme the finale away from a trophy koi; give the run a quiet, authored ending beat rather than a `String ==` in `complete_net()`. **S, human judgment + crew data.**
9. **Fix the release landmines:** `Image.load_from_file` → `load()`, strip test autoloads from the shipping scene, add the export filter, and write *one* supported way for a friend to run the NPC/TTS sidecars (or make NPC chat optional with the pre-written lines as the fallback). **S, crew.**
10. **Split `area_base.gd` (1,313 lines) into view/input/visuals modules.** Why: the crew's merge model depends on small files; this file will bottleneck every future milestone. **M, crew (with a strong brief).**

**Later / maybe:** a second *real* stream zone; seasons 3–4; the museum/cooking/pets/outfits/home (pick two); voice input; loadouts/vests (the model exists; the content doesn't).

**Stop doing.**
- Stop treating a green test suite and a finished bot as evidence of quality. They are table stakes, not a grade.
- Stop tuning feel with a bot. (And stop citing `--autoplay campaign` as proof — it's a cheat path.)
- Stop adding species/tiers/flies before the water reads. Content on an unreadable surface is invisible.
- Stop building Phase-2 breadth before the look's technical foundation is chosen. It's the most expensive thing to retrofit.
- Stop shipping "the whole game is playable by keys only" as a milestone. It is; it just isn't *good* yet.

---

## 8. Open questions for Topher (decisions only you can make)

1. **Cozy or skill?** Is a lost fish a real possibility you want, or a rare, always-explained event? *Recommend: nearly always land it, with an optional "challenge" toggle. The cozy brief says pick one axis; the pitchfork is Stardew's.*
2. **The look — do you buy the Octopath trick, or do you pick a look you can actually reach?** Achieving real HD-2D means paying for a shader/lighting/water pipeline (human or premium). A *stylized* look (Cast n Chill / A Short Hike-adjacent, strong pixel art, no lit sprites) is cheaper and still lovely. *Recommend: decide now, in writing. It changes the whole art pipeline. My lean: commit to the water + lit-sprite pipeline — the theme earns it — but if the budget isn't there, pick the stylized look on purpose, not by accident.*
3. **Is ayu staying?** *Recommend: cut it. It's the one thing a tenkara angler will point at.*
4. **Is the koi the ending, or a chapter end?** *Recommend: chapter end — a quiet "you've learned this water" beat — and let free play continue with a record chase.*
5. **How hard should the pond gate be?** *Recommend: keep it gear-gated but make the reason legible ("2X tippet for these carp"), and honor the design's own "+1 tier is hard-but-landable" promise so skill matters.*
6. **Are the LLM NPCs the point, or a garnish?** The truth-checked NPC is the most original thing here and it's two characters deep. *Recommend: make it the point — more NPCs, real personas, sheets that know everything — and lean on it as the marketing hook.*

---

## Sources

Tenkara technique/culture (via the research brief; primary URLs as cited there):
- Tenkara USA, "Techniques for Tenkara" — https://tenkarausa.com/blogs/tenkara-fishing-tips/techniques-for-tenkara
- Tenkara USA, "How to fish a mountain stream" — https://tenkarausa.com/blogs/tenkara-cast/how-to-fish-a-mountain-stream
- Discover Tenkara, "Sakasa kebari — not the no.1 tenkara fly" — https://www.discovertenkara.com/sakasa-kebari-not-the-no1-tenkara-fly
- Discover Tenkara, "Tenkara (the full lowdown)" (tamo / ayu) — https://www.discovertenkara.com/knowledge/tenkara/
- TenkaraBum, "Seiryu–Tenkara–Keiryu Continuum" — https://www.tenkarabum.com/seiryu-tenkara-keiryu-continuum.html
- Fly Fishing Insider, "Sasoi Decoded" — https://ffipodcast.com/blogs/fly-fishing-insider-podcast-blog/sasoi-decoded-pulse-pause-and-drift-pulling-and-plunging-as-one-field-guide
- Heritage Tenkara Project, catch-and-release / kawawari — https://www.heritagetenkaraproject.com/post/catch-release-catch-eat-and-stewardship-of-our-streams-part-three-meeting-at-the-present
- Wikipedia, White-spotted char; Masu salmon; Sweetfish / Ayu

Cozy & fishing-game design (via the research brief):
- Aversa, "Taxonomy of fishing mini-games" — https://www.davideaversa.it/blog/game-design-taxonomy-fishing-mini-games/
- Lim & Xiao, "What's a Mini-Game? The Anatomy of Fishing Mini-Games," DiGRA 2023 — https://dl.digra.org/index.php/dl/article/view/1911
- PC Gamer, Barone on Stardew's fishing minigame (Apr 2025) — https://www.pcgamer.com/games/life-sim/a-lot-of-people-hate-it-but-i-think-its-fun-eric-barone-backs-stardew-valleys-fishing-minigame-but-does-admit-that-it-starts-too-hard/
- Shacknews, *Cast n Chill* review (Jun 2025) — https://www.shacknews.com/article/144913/cast-n-chill-review-score
- Game Developer, *Dredge* postmortem — https://www.gamedeveloper.com/design/trawling-in-the-deep-how-black-salt-games-made-spooky-fishing-rpg-i-dredge-i-
- The Cornell Daily Sun, "The Paradox of Fishing Minigames in Animal Crossing" — https://cornellsun.com/2020/02/27/bono-the-paradox-of-fishing-minigames-in-animal-crossing/
- zebonastic, "The 'Uncanny Valley' of Cozy Games" — https://zebonastic.substack.com/p/the-uncanny-valley-of-cozy-games
- Wikipedia, Webfishing

HD-2D (via the research brief):
- Wikipedia, HD-2D — https://en.wikipedia.org/wiki/HD-2D
- Unreal Engine, Octopath Traveler HD-2D spotlight — https://www.unrealengine.com/spotlights/octopath-traveler-s-hd-2d-art-style-and-story-make-for-a-jrpg-dream-come-true
- Godot docs: SpriteBase3D, Sprite3D, CanvasTexture, Environment & post-processing, CameraAttributesPractical, 2D lights & shadows
- godotshaders, "Sprite3D normal maps + billboard" — https://godotshaders.com/shader/sprite3d-normal-maps-billboard/
- framesprite, "Godot Sprite3D billboard shadow camera limit" — https://www.framesprite.com/guides/godot-sprite3d-billboard-shadow-camera-limit
- cursogame.dev, "HD-2D pixel art in 3D" — https://cursogame.dev/blog/hd-2d-pixel-art-em-3d

Repo sources (read this session): `DESIGN.md`, `PLAN.md`, `ROADMAP.md`, `PROGRESS.md`, `HANDOFF.md`, `LESSONS-LEARNED.md`, `FISHING-REWORK.md`, `GEMINI-IDEAS.md`, `ENVIRONMENT.md`, `AGENTS.md`, `GEMINI.md`, `CREW.md`, `docs/superpowers/specs/2026-12-09-crew-design.md`, `crew/reports/{m1-r3,m1-fixups,m2-rodtip}.md`, `data/*.json` and `data/areas/*.json`, `game/scripts/game.gd`, `game/scripts/fishing/{fishing,drift,fight,cast,bite,net}.gd`, `game/scripts/area_base.gd`, `game/scripts/{autoplay,keybot,angler,character_sprite}.gd`, `game/scripts/npc/factsheet.gd`, `tests/test_{fishing_loop,r3_drift_drag,world_systems,b9_full_loop}.gd`, `project.godot`. Unit suite: `128 passed, 0 failed`. Full-loop capture: `shots/viv_b9_full/`.
