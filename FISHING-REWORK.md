# Fishing rework: research and proposal (Claude, 2026-12-08)

**Status:** PROPOSAL for Topher, then a critique pass by Gemini. Nothing here is built. Sections marked **[ASK TOPHER]** need his answer; he is the one who actually fishes tenkara.
**Gemini, when you review:** say what you would cut, what is missing, what will not read on screen at 1280x720 with 64 px sprites, and what is too hard to build in Godot in one milestone. Disagree freely; cite games or tenkara sources if you can.

## 0. Topher's decisions (2026-12-08) - these override the proposal below where they differ
- **Reach ring: YES.** Reach = rod length + level-line length (+ arm), computed from the equipped loadout so different rods and line lengths visibly change it. Rod and line length become real gear choices.
- **Spooking (shadow, false casts, running): YES, but never punishing.** Gentle and readable: a spooked lane recovers quickly (seconds, not minutes), always shows why (fish shadows dart off, a "wary" ripple), and an inattentive player still catches fish. Tune toward "a nudge to fish smart", not a penalty.
- **Cast: the rhythm version (option 1).** Build a 12 o'clock / 2 o'clock rhythm; releasing well on the 2 o'clock beat lands the fly close to the aim point, sloppy rhythm lands it wider (and splashier). Note from his playtest: the current game had NO perceptible wind-up: pressing Space just put the line in the water with no animation, so the existing hold-to-charge is effectively invisible.
- **Drift (C) and takes (D): approved as written.**
- **Fight (E): "excellent, actually perfect".** **Landing (F): "excellent"**: steer the fish in close and net it.
- **Assists: yes.**
- **Order of work: mechanics first, animations later.** While building R1-R6, placeholder or no animation is fine; once the mechanics work, a separate pass adds good animations for cast rhythm, drift, strike, fight, footwork, landing and release (Claude's sprite pipeline for the angler's poses).
- **Controls: plan for keyboard, mouse AND gamepad** from the start (input actions only, no hard-coded keys; mouse aims the cast, sticks map well to rod tip/angle).
- **Fight length and difficulty scale with fish tier**: higher tier = longer, harder fight. **A skilled player CAN land a fish ONE tier above their gear** (much harder: tighter load margin, stronger runs); two or more tiers above stays effectively impossible. This replaces "over-tier fish snap automatically" in section E: over-tier by one is a real but hard fight, not a dice roll.
- **What a real take looks like (Topher, from real fishing):** the line suddenly goes TAUT, then moves in the direction the fish is swimming, and you immediately know to start keeping tension. So the primary take cue is the LINE (slack -> taut snap, then sliding off in a direction), with the rise/flash as secondary; the strike is the reaction to the line going tight, and the fight starts in the direction the line moved.
- **Cast input = tap each stroke (decided after R2, 2026-12-09):** aim freely first (aiming never costs anything), then TAP for the back stroke (12) and TAP for the forward stroke (2); evenness of the taps against the beat sets accuracy; the final forward tap delivers. No auto-swing, no clock-counted false casts. Relaxed Cast stays as the easy assist.
- **R2.1 playtest -> cast input REPLACED (Topher, 2026-12-09):** tapping did not work (the 2nd tap cast before a rhythm could start). New flow: the reticle follows the mouse/stick; **first click locks the aim** and the angler holds still; **press and HOLD** the cast button to start the rhythm, the rod swings 12<->2 **for as long as you hold** (unlimited false casts, no wariness for false casting); **release on a forward green window** = good cast, releasing toward the back = bad cast.
- **Fight input REPLACED (Topher, 2026-12-09):** Space/hold-tip must not drive the fight. For now the hooked fish **swims left and right**, and the player **swings the rod the opposite way** to the fish's run (mouse left/right, arrow keys, right stick). This is the 1D first version of section E's side pressure; R5 later adds depth, runs toward cover and footwork.
- **Wading counts as positioning**, and **spooking scales with distance to the fish**: the farther the fish is from the angler, the less footsteps, shadow, wading and false casts affect it. Wading closer gives reach but costs stealth.

## 1. What we have now (honest diagnosis of the B2-B9 loop)
- **Cast:** hold Space, release. The game casts to the *nearest lane* automatically; power barely matters. No aiming, no reach, no rhythm.
- **Drift:** a passive wait. The player does nothing until a ring appears. Drag exists in code, but the player cannot cause or avoid it.
- **Strike:** one tap inside a 0.6 s window when the rise ring shows. Every fish takes the same way.
- **Fight:** hold Space to raise the tip and keep a tension number between 0.25 and 0.98. The fish has no position or direction; stamina just drains over 10-25 s while you stay in the band. A fish above your gear tier snaps automatically: no skill can change it.
- **Net:** automatic.
Net result: Stardew-style meter play with no water reading in it, which is the one thing that makes tenkara tenkara. Topher's playtest verdict: "needs to be reworked for sure."

## 2. What other games do (research notes)
| Game | Loop | What works | What fails |
|---|---|---|---|
| **Cast n Chill** (our look reference) | Two-button reel-in / let-out; ease off when the fish pulls hard, reel when it tires; strong sound design; idle mode fishes for you (casts, detects bites, eases off automatically). | Push and pull through sound; very relaxing; idle and active share one system. | Reviewers call it "extremely simple"; light on thrills. |
| **Animal Crossing** | Bobber nibbles 1-3+ times (soft plop) before the real bite (full dip, deeper "splonk"); press too early and the fish flees, too late and it escapes. | Patience and reading tiny cues IS the game; zero UI; the fake-out makes the real bite exciting. | Nearly no fight; one skill only. |
| **Stardew Valley** | Keep a bar over a darting fish icon. | Clear skill test with progression. | Divisive: its own designer admits it starts too hard; critics say you wait for the icon to stop and click. Abstract: nothing about water. |
| **Dredge** | Per-species timing minigames (radial, pendulum, diamond, spiral shapes): hit the moving marker in the green zones. | Species feel different; short; readable; fits a calm game. | Abstract shapes, not fishing; the fish is never seen fighting. |
| **Red Dead Redemption 2** | Lures must be kept moving: cast past a seen fish and reel through its view; feel the bite, set the hook, then reel with the stick. | Presentation matters (moving the lure past a fish); fish visibly respond. | Fiddly controls according to players. |
| **Design writing** (Aversa's taxonomy; Xiao's DiGRA paper; dev guides) | Phases: approach/lure, hook, fight/reel. | The reel-in must be an active, readable skill; rewards must feel meaningful; fishing should not become passive waiting. | Common failures: passive waiting, badly paced difficulty, being mandatory. |

**Real tenkara (sources below):** rod, line and fly only; no reel. The long rod is the control: keep the tip high and the line **off the water** for a drag-free **dead drift**. Pause-and-drift and **sasoi** (pulsing a kebari) entice fish. Line management is the first skill. With no reel, you land the fish by **raising the rod tip and stepping back or moving with the fish**; the soft rod absorbs runs. Reach is limited to about rod plus line, so **your feet are the reel**: where you stand decides what you can fish.

**Takeaways for us:**
1. The drift is the heart of tenkara and currently has no gameplay. Make it active, like Red Dead's lure, not a wait.
2. Animal Crossing's subtle takes, with fake-outs and species-specific timing, give cozy tension with no UI.
3. Cast n Chill's push-and-pull through sound plus a shared idle/active system is exactly our cozy target.
4. Avoid Stardew/Dredge abstraction: every cue should be something on the water, the line or the rod.

## 3. Pillars for the rework
1. **Read the water.** Seams, pockets, foam lines, fish shadows and rises are visible and mean something.
2. **Your feet are the reel.** Reach is short (rod plus line, about 7-8 m), so positioning and stealth are the first skill.
3. **The drift is the game.** Keep the line off the water; drag is visible and refused.
4. **The take is subtle.** Each species and fly type takes differently; fake-outs exist.
5. **The fight is the rod, not a meter.** Rod angle, bend and footwork; the fish has a position and a will.
6. **Every failure has a visible reason.** Spooked by a shadow, refused for drag, tippet parted in fast water. Never a silent dice roll.
7. **Minimal HUD.** Rod bend, line shape, splash and sound carry the information; an optional assist meter for accessibility.

## 4. Proposed loop, phase by phase
### A. Approach (stealth and reach)
- Lanes are not picked by "nearest". A **reach ring** (rod plus line length, a gear stat) shows where your fly can land from where you stand.
- **Spooking from the bank:** running near the water, standing where your shadow falls on the lane, or false casting over fish raises a lane's wariness (fish shadows dart away; rises stop for a while). Walking slowly or crouching (hold a key) is quiet.
- Fish shadows and occasional rises show where fish hold. Hatch data decides how often rises happen.

### B. Cast (Topher's 12-to-2 drill)
- Aim with the movement keys or mouse inside the reach ring; the target is a point, not a lane.
- **[ASK TOPHER]** Option 1, **rhythm cast**: press at the back stop (12 o'clock), press at the front stop (2 o'clock); each well-timed false cast shrinks the landing-accuracy circle; release at 2 to deliver. Bad timing gives a sloppy, splashy landing (loud plop raises wariness). Too many false casts over the fish spooks it. Option 2, **simple cast**: hold to aim, release to cast, and the drill is only an animation. Option 1 is more tenkara; option 2 is more cozy.
- A soft landing on a dry fly or kebari matters more than distance.

### C. Drift (the heart)
- The fly drifts with the current along the seam it landed in (the water already has seam data).
- The player holds the **rod tip** (up/down, and left/right to lead the fly). Tip high keeps the line off the water; tip too low lets line touch faster or slower current and creates **drag**, shown as a small V-wake behind the fly and a skating fly. Fish refuse dragged flies; a spooky fish may stop feeding.
- **Sasoi:** tap to pulse a kebari; good in slow pockets, spooks fish if spammed (already approved, GEMINI-IDEAS #10).
- A drift ends naturally downstream; you lift and recast. A good drift through a hot seam is when takes happen, so the "wait" becomes steering.

### D. The take (strike)
- Species and fly decide the take: **dry fly** = visible rise (small fish splashy and fast; big fish a slow sip where striking too early pulls it out of its mouth); **kebari subsurface** = a flash or the line twitching or stopping; **nymph/keiryu** later = watch the line or indicator only.
- **Fake-outs:** refusals (a fish noses up and turns away), leaves and bubbles in the seam, a small fish nipping. Like Animal Crossing's nibbles, reading them is the skill.
- Strike = a quick lift (tap). The window depends on the species (from data). Early = fly pulled away (the lane is a bit more wary); late = the fish spits it.

### E. The fight (rod, angle, feet)
- The hooked fish has a **position and direction** on the water and runs (toward cover, fast water, downstream).
- The player holds **rod angle** (side pressure, left/right) and **height**. Pull opposite to the run to turn and tire the fish; pull the same way and it runs freely. **Rod bend** shows load; the rod creaks near the tippet's limit.
- **Feet:** walking downstream with a big fish (no reel!) reduces load and is often the right move: footwork as a skill.
- The tippet breaks when load stays above its limit (the gear stat). Fast water multiplies load. **Soft gating stays:** an over-tier fish pulls too hard to turn and usually breaks off, with the reason stated ("too strong for 4X tippet in fast water"). Rare skilled saves (following it into slack water) are possible, but over-tier fish are never reliable.
- Snags: running into a boulder seam can wrap the line, so turn the fish away from it.
- Target length: 5-15 s small, 15-30 s big. **[ASK TOPHER]**

### F. Landing and release
- Steer the tired fish into slack water near your feet, lift the rod high (tenkara rods are long, so you reach for the line or tippet), and press to net when its head comes up.
- Keep or release. Release is a short, calm moment (hold the fish in the current until it swims off): the cozy beat, and it already ties into ecology.

### Idle mode
Stays as designed (DESIGN.md) but reuses this system: the camp chair runs auto drifts and auto takes in one lane at a third of the rate, with small fish only, like Cast n Chill's idle mode.

### Gear hooks (Phase 2 ready)
Rod length = reach and how soft it is (absorbs runs); line length = reach; tippet = max load; fly type = take style plus visibility; all through the existing Modifiers pipeline.

### Accessibility and assists (settings)
Auto-strike, a visible tension meter, slower fish, and "relaxed casting" (option 2). Cozy players should never be blocked by reflexes.

## 5. Feedback channels (what the player reads, at 64 px sprites)
- Water: seams and foam lines (exist), fish shadows (new), rise rings by species (exist, need variety), V-wake for drag (new).
- Line: a sagging catenary on the water (drag risk) vs straight and off the water (good); rendered already, needs states.
- Rod: bend vs load (exists, procedural, attached to the hand).
- Sound: soft plop vs splashy plop, creak under load, different take sounds (the synth tool can generate variants).
- Camera: during the fight, frame angler and fish together (camera already frames talking NPCs).

## 6. Build plan for a builder (each item = one checkpoint, tests + gshot + keybot updated)
- **R1 Reach and aim:** reach ring, point targeting, cast to a point (simple cast first), lanes found from the landing point.
- **R2 Drift and drag:** rod-tip control, line-on-water drag model using lane current, V-wake, refusals, sasoi.
- **R3 Takes:** per-species take styles from data, fake-outs, strike windows; rise visuals per style.
- **R4 Fight:** fish position, runs and cover, side pressure and footwork, load vs tippet, snags, camera framing.
- **R5 Landing, release and assists:** steer to slack water, net timing, release moment, assist settings.
- **R6 Cast rhythm** (Topher picked it: do it; it may move earlier, right after R1).
- Each step: update `keybot.gd` so the keys-only full game still finishes (`GSHOT_FAST=1 tools/gshot tests/scenarios/b9_full_loop.json`), plus the natural autoplay, so balance stays testable.

## 7. Questions for Topher
1. Cast: rhythm drill (option 1) or simple aim and release (option 2)? Or rhythm only for advanced rods?
2. Controls: keyboard only, mouse for aiming, or gamepad first (sticks suit rod angle very well)?
3. Difficulty: how often should a decent player lose a fish? Is a lost big fish fine as long as the reason is clear?
4. Fight length that feels right for a small char vs a trophy?
5. How do takes really look and feel to you: what do you watch for on the water and the line?
6. Wading: should standing in shallow water be a positioning tool now (it changes reach and spooks fish)?

## Sources
- Cast n Chill: [NoobFeed review](https://noobfeed.com/reviews/cast-n-chill-review), [Vice review](https://www.vice.com/en/article/cast-n-chill-is-an-idle-and-active-fishing-game-that-has-become-my-new-go-to-when-i-want-to-relax-review/), [GameIndustry review](https://www.gameindustry.com/reviews/game-review/cast-n-chill-delivers-a-perfectly-peaceful-fishing-adventure/), [GamerBlurb idle mode](https://gamerblurb.com/articles/cast-n-chill-idle-mode-guide-explanation)
- Animal Crossing: [Nintendo tips](https://play.nintendo.com/news-tips/tips-tricks/fishing-new-horizons-tips-and-tricks/), [iMore guide](https://www.imore.com/animal-crossing-new-horizons-fishing-guide)
- Dredge: [wiki: Minigame](https://dredge.wiki.gg/wiki/Minigame), [Game Developer interview](https://www.gamedeveloper.com/design/trawling-in-the-deep-how-black-salt-games-made-spooky-fishing-rpg-i-dredge-i-)
- Stardew: [PC Gamer, Barone on the minigame](https://www.pcgamer.com/games/life-sim/a-lot-of-people-hate-it-but-i-think-its-fun-eric-barone-backs-stardew-valleys-fishing-minigame-but-does-admit-that-it-starts-too-hard), [PC Gamer critique](https://pcgamer.com/games/life-sim/fishing-minigames-are-the-worst-and-im-not-afraid-to-say-it)
- Red Dead Redemption 2: [TechRadar guide](https://www.techradar.com/how-to/red-dead-redemption-2-fishing-guide-from-small-fry-to-deadliest-catch), [GameSpot guide](https://www.gamespot.com/articles/red-dead-2-fishing-guide-how-to-fish-tips-for-catc/1100-6462779)
- Design: [Aversa, taxonomy of fishing mini-games](https://davideaversa.it/blog/game-design-taxonomy-fishing-mini-games/), [Xiao, The Anatomy of Fishing Mini-Games (DiGRA)](https://dl.digra.org/index.php/dl/article/download/1911/1910), [The Game Dev's Guide to Fishing Minigames](https://gamedevsjourney.substack.com/p/the-game-devs-guide-to-fishing-minigames), [Bugnet: designing a fishing minigame](https://bugnet.io/blog/how-to-design-a-fishing-minigame-people-enjoy)
- Tenkara: [Wikipedia](https://en.wikipedia.org/wiki/Tenkara_fishing), [Tenkara USA techniques](https://tenkarausa.com/blogs/tenkara-fishing-tips/techniques-for-tenkara), [TenkaraBum Japanese techniques](https://www.tenkarabum.com/japanese-tenkara-techniques.html), [Minnesota DNR Conservation Volunteer](https://dnr.state.mn.us/mcvmagazine/issues/2022/may-jun/tenkara.html)
- Note: the research mostly used search summaries; the tenkara and game-mechanic claims match several sources each, but the review details (for example Cast n Chill controls) come from single reviews.

## 8. Gemini review (2026-12-08)

### 8.1 Readability at 1280x720 (64x64 sprites, `fov = 28°`, `_cam_offset = (0, 4.2, 6.0)`)
At the current camera setup (`7.32 m` from angler, `28°` vertical FOV), screen scale is ~`197 px/m` horizontally and ~`112 px/m` foreshortened along Z, and `dof_blur_far_distance = 10.0` already starts blurring active water beyond `z ≈ -2.6`. Several cues in sections 4 and 5 will not read unless built specifically for this viewport:

- **Line going taut (primary take cue, section 0):** `_line_mesh` is currently a 1-pixel `PRIMITIVE_LINE_STRIP` in pale cream (`Color(0.98, 0.95, 0.82)`). Against light-blue water and white seam boxes, a 1px line straightening from a `0.28 m` sag is nearly invisible and aliases badly.
  - *Fix:* Render the line as a camera-facing ribbon (`PRIMITIVE_TRIANGLE_STRIP`, 2–3 px screen width, tapering at the tippet) in real tenkara **hi-vis blaze orange or chartreuse** (actual tenkara level lines are fluorescent specifically for reading takes). On a real take: snap the catenary straight in 1–2 frames with a brief bright-white flash traveling from fly to tip, kick the entry point along the fish's run vector with a crisp white water-slice streak, and play a sharp taut-twang/zip SFX.
- **V-wake for drag:** A realistically sized V-wake behind a tiny fly will blur into noise against the existing white rectangular `Seam_*` boxes, especially near the far bank under DoF.
  - *Fix:* Exaggerate the chevron to ~`0.45–0.65 m` long (high-contrast white/cyan alpha gradient) that widens as drag increases; tint/darken the submerged dragging portion of the line so the player sees *why* it is dragging (line touching faster water); add a subtle surface-skitter SFX.
- **Fish shadows:** A realistic 25 cm (`~25 px`) translucent shadow on the flat opaque water plane (`Color(0.22, 0.48, 0.62)`) will vanish or look like a boulder shadow.
  - *Fix:* Render stylized dark-indigo ovals (`y = water_y + 0.01`) scaled `1.5–1.8x` real length with a gentle 2-segment tail sway so Tier 1 vs Tier 3/4 fish read immediately; add a brief bright silver-white flank flash when a subsurface fish turns on a kebari.
- **Rod bend (load vs tippet limit):** `_rod_mesh` is also a 1px dark-brown `PRIMITIVE_LINE_STRIP` that disappears against far-bank tree trunks (visible in `shots/b9_rod/04_cast_west.png`).
  - *Fix:* Switch to a tapered 3D ribbon/tube (4 px at grip -> 2 px at tip) with a warm bamboo highlight or thin dark edge. Bend into a deep parabolic arc (`6:4`/`7:3` tenkara flex), add high-frequency tip shudder above 80% load, shift the tippet/line to warning-red above 85% load, and drive escalating bamboo/line creak SFX (Cast n Chill's strongest feedback channel).
- **Spook cues:** A single "wary ripple" will not tell the player *why* fish stopped rising.
  - *Fix:* Pair three clear diegetic cues: (1) fish shadows darting away from the angler with a sharp twin-V boil wake + splash SFX; (2) concentric boot-ripple rings radiating from the angler when wading or jogging near the edge; and (3) a brief non-intrusive callout (e.g. muted `"Fish spooked (too close)"` in the context hint) so pillar 6 ("every failure has a visible reason") always holds.
- **Camera & DoF:** Push `dof_blur_far_distance` from `10.0` to `14.0+` so active water is never blurred (only far-bank trees). Pull `_cam_offset` back by ~`+0.8 y, +1.5 z` during aiming and fighting so the reach ring and angler+fish stay fully in frame.

### 8.2 Scope and revised build plan (R1–R7)
Claude's R1–R6 has three structural problems:
1. **R4 (Fight) is too big for one builder milestone** — it combines 2D fish AI, water/boulder collision, snags, rod side-pressure/height physics, fight footwork, tier-scaled `+1 tier` load math, and dynamic camera framing. Split it.
2. **Cast rhythm is deferred to R6**, contradicting Topher's desire to get the rhythm cast in early and forcing the builder to write and throw away simple-cast input and `keybot.gd` logic twice. Move rhythm cast to R2.
3. **Wading and distance-scaled spooking are missing from R1–R6**, despite being explicit section 0 decisions.

Recommended 7-checkpoint order (mechanics first, placeholder animations until after R7):
- **R1 — Reach ring, point aim, wading bounds & seam lookup:** Effective reach from equipped `rod + line`, water-clamped aim reticle, shallow-water `wade_bounds` in area JSON, landing point -> seam/lane lookup.
  - *Done when:* Unit test proves longer rod/line expands reach and wading brings an out-of-reach lane inside the ring; `gshot` shows the reach ring, aim reticle, and fly landing at the aimed point.
- **R2 — Rhythm cast (12-to-2) + Relaxed Cast assist:** 12 o'clock / 2 o'clock cadence shrinking the accuracy circle, sloppy/splashy landing on bad timing, false-cast counter, plus `relaxed_cast` assist toggle.
  - *Done when:* Unit test proves on-beat release yields smaller scatter and lower splash wariness than off-beat; `gshot` shows accuracy circle shrinking across false casts and fly landing inside it.
- **R3 — Drift, rod-tip control, drag & sasoi:** Continuous seam current advection, high-vs-low rod tip input keeping ribbon line off water, drag detection + exaggerated V-wake + fish refusal, and sasoi pulse (entice in slow water, spook on spam).
  - *Done when:* Unit test proves high tip = drag-free drift, low tip in fast seam = drag refusal, and 1–2 sasoi pulses boost bite weight while 4+ spooks; `gshot` shows clean high-tip drift vs low-tip V-wake.
- **R4 — Fish shadows, distance-scaled spooking & per-species takes:** Visible fish shadows, distance-scaled wariness from running/wading/shadow/splash with fast recovery, primary taut-line take + directional slide, species take styles & windows, and fish fake-outs (refusals/nibbles).
  - *Done when:* Unit test proves wariness falls off with distance and recovers in <=25 s, fake-outs never hook on strike, and early/late strikes fail by species window; `gshot` shows fish shadows, darting spook wake, and a taut-line take frame.
- **R5 — Fight core (2D fish runs, rod angle, footwork & +1 tier load):** Water-bounded 2D fish position and run/rest AI, side-pressure + angler footwork reducing load, tier-scaled duration/load where `+1 tier` is hard-but-landable and `+2 tier` snaps with plain-English reason, ribbon rod bend + creak SFX, angler+fish camera framing.
  - *Done when:* Unit test proves opposite rod angle + following downstream lands a `+1 tier` fish while `+2 tier` snaps; `gshot` shows bent ribbon rod, fish position, and angler+fish both framed.
- **R6 — Cover pressure, landing, release & assists:** Near-cover extra resistance (boulders/lily pads), steering tired fish into near-bank slack water + net range check, calm release hold beat, and full assist toggles (`auto_strike`, `show_tension_meter`, `slower_fish`).
  - *Done when:* Unit test proves netting requires low stamina + proximity and `auto_strike` hooks real takes while ignoring fake-outs; `gshot` shows near-bank net prompt and calm release moment.
- **R7 — Idle mode parity, KeyBot & Natural Autoplay:** Wire camp-chair idle mode onto the new drift/take loop (1/3 rate, <=40% max size, never out-earns active) and update `keybot.gd` + `Autoplay._run_natural` end-to-end.
  - *Done when:* Idle-vs-active simulation test passes, 3-seed `--autoplay natural` finishes with distinct results, and `GSHOT_FAST=1 tools/gshot tests/scenarios/b9_full_loop.json` reaches `end_screen_reached: true`.

### 8.3 Missing pieces
1. **Scale reconciliation between real tenkara reach (7–8 m) and current area geometry:** `stream.json` water is only `4.2 m` wide (`z = -0.5` to `-4.7`) and the `fov = 28°` viewport is only `~6.5 m` wide at the angler. A literal `7.3 m` reach ring would cover the entire stream plus far-bank trees from dry land and extend past both screen edges — nullifying wading and rod/line length upgrades. *How to make section 0 work:* Compute horizontal reach honestly from real tenkara geometry (a rod held at ~55° gives `rod_m * cos(55°) + line_m * 0.70`, not `rod + line` flat on the ground) multiplied by a `reach_world_scale` tuning knob, and widen `stream.json` / `pond.json` water slightly (~`6.0–6.5 m`) so Tier 1 reaches near/mid seams from the bank, wading unlocks mid-far seams, and Tier 2–3 rods/lines unlock the far pockets cleanly.
2. **Spatial seam/current data model:** Lanes in `stream.json` and `pond.json` are single points (`pos`, `current_speed`), not spatial zones. Point-targeted drift needs `sample_current(world_pos) -> Vector2` from data: represent each lane as a 2–3 point polyline or oriented box (`points`/`size`, `width`, `flow_dir`, `current_speed`, `quality`) in JSON, with boulders automatically carving a small downstream slack-water pocket.
3. **Water boundary & wading zone data:** `bounds.min_z = -0.35` currently locks the angler on dry grass. Area JSON needs a `wade_bounds` (or `wade_min_z` / shoreline polygon) defining knee-deep wadeable water vs deep water, wired to the existing `wade` animation, boot ripples, and water-footstep SFX.
4. **2D fish bounds & cover interaction:** Hooked fish need a water-clamping helper (rect for streams, union of `pond_lobes` for ponds) and boulder repulsion so a running fish never clips onto dry grass or inside a rock.
5. **Reach ring clamping to water:** The ring overlaps bank, boulders, and trees; aiming must clamp/project the target onto valid water and visually dim the ring arc over dry land.
6. **Shadow projection for spooking:** `_sun` is fixed at `rotation_degrees = (-48, 32, 0)`. Define shadow-on-water spooking explicitly as a cheap ray projection of the angler's position along `_sun.global_transform.basis.z` onto `y = 0` so it matches the rendered shadow exactly.
7. **Cancel aim & early lift:** The doc does not specify how to cancel aiming without casting or lift a dead drift early to recast. Both need explicit actions.
8. **Idle mode, `keybot.gd`, and `Autoplay._run_natural` contracts:**
   - Camp-chair idle mode needs a dedicated `IdleDriver` inside `Fishing` (reusing drift/take/fight math with `auto_strike`, `auto_fight`, `idle_rate_mul = 0.333`, `idle_size_cap_ratio = 0.4`, no trophies, no release bounty).
   - `keybot.gd` (keys-only) needs read-only state getters (`get_aim_pos()`, `get_cast_beat()`, `get_take_kind()`, `get_fish_pos()`, `is_net_ready()`) so it can press aim/beat/strike/rod-angle/movement/net keys via `Input` without mutating game state, and must ignore `FAKEOUT` events.
   - `Autoplay._run_natural` should pass the same high-level input struct (`aim_vec`, `beat_release`, `rod_tip_vec`, `strike`, `move_vec`, `net`) into `Fishing.advance_time(...)` so headless 3-seed runs test the real loop.

### 8.4 Cuts and simplifications for V1
- **Cut boulder line-wrap snags (replace with cover-resistance zones):** True 3D line-wrapping around obstacles is finicky to render and frustrating to unwrap. Instead, letting a fish reach a boulder/lily-pad zone gives it a stamina-recovery / extra-load boost — same tactical incentive to steer fish away from cover, zero geometry bugs.
- **Cut leaf/bubble fake-outs:** Keep *fish* fake-outs (refusal nose-up, small nibble — Animal Crossing's best beat). Ambient leaf/bubble fake-outs will read as visual glitches next to white seam markers at 720p.
- **Cut crouch as a separate stance/key:** Use two speeds instead — normal walk is quiet, holding Run (`Shift` / `LB`) is fast and spooks nearby fish. Avoids needing a crouch animation and maps cleanly to analog sticks.
- **Cut multi-step "lift high then grab tippet" landing:** Steering a tired fish into near-bank slack water (`<= 2.2 m`) and pressing Net is already a distinct, satisfying finish.
- **Keep rhythm cast to 1–2 false casts (not mandatory 3+):** Real small-stream tenkara is often one crisp back-cast and forward delivery. Make 1 back-cast -> 2 o'clock release a full valid cast, with 1 optional extra false cast tightening the reticle further before false-cast spooking kicks in.

### 8.5 Top risks
1. **World/camera scale mismatch (highest risk):** Building a literal `7–8 m` reach ring inside a `4.2 m` wide stream and `6.5 m` wide camera frustum makes wading, positioning, and rod/line length upgrades meaningless. Fix the scale math and water width in R1 before building anything else.
2. **Keyboard control overload during fights:** Simultaneously moving the angler (`WASD`) and controlling rod angle + tip height can feel awkward on keyboard if inputs conflict. Mouse-for-aim/rod-angle + `WASD`-for-feet (with Arrow keys as keyboard-only rod fallback) is essential so fights feel intuitive rather than fiddly.
3. **Tuning drift across R1–R6 breaking the playable loop:** Switching from a fixed 14 s tension bar to 2D fish runs, `+1 tier` skill saves, fake-outs, and near-bank netting creates many soft-lock/stall traps (fish stuck out of net range, runaway fight times, `keybot.gd` failing to finish). Keeping unit tests and `keybot.gd` green at every checkpoint — not waiting until the end — is critical.

### 8.6 Recommended starting tuning (`data/tuning.json` and `data/items.json`)
Add `length_m` to lines in `data/items.json` (`line_level_t1`: `3.0`, `line_braided_t2`: `3.6`, future long level line: `4.2`).

- **Reach (effective horizontal dead-drift reach):**
  - Formula: `reach_m = (rod_length_m * 0.55 + line_length_m * 0.70 + 0.40) * reach_world_scale`
  - `reach_world_scale`: `0.85` (assuming stream water widens to ~`6.0 m`; use `0.65` if keeping `4.2 m`) -> gives ~`3.7 m` (T1: `3.3m` rod + `3.0m` line), ~`4.2 m` (T2: `3.6m` + `3.6m`), ~`4.7 m` (T3: `3.9m` + `4.2m`).
- **Cast rhythm:**
  - `cast_beat_seconds`: `0.65` (half-cycle 12 <-> 2 o'clock)
  - `cast_perfect_window_s`: `0.14` (`scatter_m`: `0.25`, splash wariness `0.0`)
  - `cast_good_window_s`: `0.26` (`scatter_m`: `0.55`, splash wariness `0.08`)
  - `cast_sloppy_scatter_m`: `1.10` (splash wariness `0.25`)
  - `cast_safe_false_casts`: `2` (3rd+ false cast over water adds `0.15` wariness each)
- **Strike windows (base seconds, before `matched_fly_window_mul: 1.35`):**
  - `strike_window_taut_kebari_s`: `0.75`
  - `strike_window_dry_splash_s`: `0.65`
  - `strike_window_dry_sip_s`: `1.05`, `dry_sip_early_lockout_s`: `0.20` (big fish slow sip)
  - `strike_window_nymph_s`: `0.60`
  - `fakeout_chance`: `0.22`
- **Fight length & load (by fish tier `1..5`):**
  - `fight_duration_by_tier_s`: `[6.0, 11.0, 18.0, 26.0, 34.0]`
  - `over_tier_1_load_mul`: `1.45` (hard-but-landable with opposite rod angle + footwork)
  - `over_tier_2_load_mul`: `2.60` (snaps in ~`1.5–2.5 s` with plain-English message)
  - `fast_water_load_mul`: `1.35` (when `current_speed >= 1.1`)
  - `cover_zone_load_mul`: `1.30` (boulder/lily-pad proximity)
  - `snap_sustain_seconds`: `0.55`
  - `net_range_m`: `2.2`, `net_stamina_threshold`: `0.15`
- **Spooking (gentle, distance-scaled, fast recovery):**
  - `spook_max_distance_m`: `4.5` (linear falloff to `0.0` at `>= 4.5 m`)
  - `spook_run_rate_per_s`: `0.35`, `spook_wade_rate_per_s`: `0.22`, `spook_shadow_rate_per_s`: `0.18`
  - `spook_sasoi_spam_threshold`: `3` (pulses in `5.0 s`, adds `0.20` wariness)
  - `spook_wary_threshold`: `0.60` (triggers darting-shadow cue; `spook_penalty_mul: 0.5` — never `0.0`)
  - `spook_recovery_seconds`: `18.0` (wariness decays back to `0` in ~18 s)

### 8.7 Controls (input actions only — Keyboard+Mouse, Keyboard-only, Gamepad)

| Action (Godot Input Action) | Keyboard + Mouse (primary) | Keyboard-only | Gamepad |
|---|---|---|---|
| Walk / Wade / Fight footwork (`move_*`) | `WASD` | `WASD` | Left Stick |
| Jog / Run (`run`) | Hold `Shift` | Hold `Shift` | Hold `LB` / `L1` |
| Aim point / Rod angle & tip height (`aim_*` / `rod_*`) | Mouse cursor (world raycast in aim; screen offset in drift/fight) | `Arrow Keys` | Right Stick |
| Cast rhythm / Strike / Net (`cast_action`) | `LMB` or `Space` (tap/release on 12-to-2 beat; hold-release in Relaxed Cast) | `Space` | `RT` / `R2` or `A` (Cross) |
| Sasoi pulse (`sasoi`) | `RMB` tap or `Q` | `Q` | `RB` / `R1` or `X` (Square) |
| Cancel aim / Lift line early (`cancel_cast`) | `RMB` hold (0.25 s) or `X` | `X` or `Backspace` | `B` (Circle) |
| Interact / Talk / Travel (`interact`) | `E` | `E` | `Y` (Triangle) |
| Keep / Release (`keep_fish` / `release_fish`) | `K` / `R` | `K` / `R` | `A` / `B` (when Catch panel open) |
| Hatch check (`hatch_check`) | `H` | `H` | `D-Pad Down` |
| Notebook / Pause (`notebook` / `pause`) | `Tab` / `Esc` | `Tab` / `Esc` | `View` / `Menu` |

**Assists (Pause -> Settings, persisted in Save):** `relaxed_cast` (hold-and-release instead of 12-to-2 beat), `auto_strike` (hooks real takes automatically, ignores fake-outs), `show_tension_meter` (shows numeric/bar load HUD), `slower_fish` (`0.7x` fish run speed, `1.35x` strike windows).

## 9. FINAL BUILD PLAN (Claude, 2026-12-08, approved by Topher)
Merges sections 0-8. Section 0 still overrides everything. Gemini's 8.1 readability fixes, 8.3 missing pieces, 8.4 cuts, 8.6 tuning and 8.7 controls are ADOPTED, with these five changes:
1. **Every checkpoint keeps the bot green.** `keybot.gd` and `Autoplay._run_natural` are updated IN the checkpoint that changes the loop, not at the end. Each checkpoint is done only when `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json` reports `done:true` and the 3-seed natural autoplay finishes.
2. **Order changed:** spooking and fish shadows move after the fight (they are the easiest to leave out, and Topher wants them gentle).
3. **Line length is its own cheap choice**, not tied to tier: level lines in 3.0 / 3.6 / 4.5 m. Longer = more reach, but more line sags toward the water, so drag comes sooner and the drift is harder to keep clean (the real tenkara trade-off). Rods keep their tiers and lengths.
4. **Controls:** sasoi = `Q` / tap right mouse button / `RB`; cancel aim or lift early = `X` / `Backspace` / `B` only (no tap-vs-hold on the same button).
5. **Spook recovery starts at 11 s** (not 18 s); `spook_penalty_mul` never reaches 0.

### Checkpoints (one builder milestone each; placeholder animation is fine until all are done)
- **R1 Scale, reach and aim.** Widen stream water to ~6.0 m and pond to fit; lanes become zones (polyline or box with width, flow_dir, current_speed, quality) plus `sample_current(pos)`; `wade_bounds` per area; `length_m` on rods and lines (+ two new line lengths); reach formula `(rod*0.55 + line*0.70 + 0.40) * reach_world_scale`; reach ring (dimmed over land); point aim clamped to water (mouse, arrows, right stick); fly lands at the aim point (simple release for now); landing point -> lane zone; camera pull-back while aiming; DoF far distance 14. *Done when:* unit tests prove longer rod/line = bigger reach and wading brings an out-of-reach zone inside the ring; gshot shows ring, reticle and fly at the aimed point; bot green.
- **R2 Rhythm cast + relaxed-cast assist.** 12/2 o'clock beat, 1 back cast = valid, 1 optional false cast tightens, 3rd+ false cast adds gentle wariness; scatter and splash by timing; `relaxed_cast` setting. *Done when:* unit test: on-beat release = smaller scatter than off-beat; gshot shows the accuracy circle shrinking; bot green (bot casts on the beat).
- **R3 Drift, rod tip, drag, sasoi + readable line.** Fly advected by `sample_current`; rod tip high/low; drag when line touches faster water (longer line drags sooner); exaggerated V-wake; refusals of dragged flies; sasoi. Line becomes a hi-vis ribbon (orange/chartreuse), rod a tapered ribbon. *Done when:* unit tests for high tip = clean, low tip in fast seam = drag + refusal, sasoi 1-2 helps / spam hurts; gshot shows clean vs dragging drift; bot green.
- **R4 Takes.** Primary cue: line snaps taut then slides off in the fish's swim direction (flash + twang SFX); per-species take styles and windows (8.6 numbers); fish fake-outs (nose-up refusal, small nibble) that never hook; early/late strike reasons; `auto_strike` assist. *Done when:* unit tests for windows, fake-outs, auto_strike; gshot shows a taut-line take frame; bot green.
- **R5 Fight.** Fish has a 2D position clamped to water, run/rest behaviour, boulder repulsion; rod side angle + height; footwork downstream reduces load; tier-scaled duration and load; **+1 tier landable but hard, +2 tier snaps with a plain-English reason**; fast-water and cover-zone load multipliers; rod bend, creak, red line near the limit; camera frames angler + fish; `show_tension_meter`, `slower_fish` assists. *Done when:* unit test: correct technique lands a +1 tier fish, +2 snaps; gshot shows bent rod and both framed; bot green.
- **R6 Landing and release.** Steer the tired fish within `net_range_m` into slack water, net prompt, keep/release, calm release beat. *Done when:* unit test: net needs low stamina + range; gshot shows net prompt and release; bot green.
- **R7 Spooking and fish shadows.** Stylized shadows (1.5-1.8x, tail sway), distance falloff (0 at 4.5 m), run/wade/shadow (sun-ray projection)/false-cast sources, 11 s recovery, three cues (darting shadow + boil, boot ripples, short "Fish spooked (too close)" hint). Walk is quiet, run spooks; no crouch. *Done when:* unit test: falloff and recovery; gshot shows spook cues; bot green.
- **R8 Idle mode on the new loop.** Camp chair drives drift/take/fight with auto assists at 1/3 rate, <=40% size, no trophies; never out-earns active play. *Done when:* idle-vs-active sim test passes; bot green.
- **After R8: animation pass** (Claude's sprite pipeline): cast rhythm, drift stance, strike, fight lean, footwork, net, release.

### Cut from V1 (from 8.4)
Line-wrap snags (replaced by cover zones), leaf/bubble fake-outs, crouch, the "grab the tippet" landing step.

### R3 decisions (Topher, 2026-12-09)
- **R2.2 baseline:** Lock-and-hold swing cast and side-pressure fight feel much better as-is; keep the bare bones and tweak later.
- **Good dead drift:** No ripples coming from the fly as it sits on the surface, and no tension in the line (light/slack off the water).
- **Dragged drift:** Visible ripples fanning out like a boat wake behind the fly, tension builds in the line so it feels/looks taut, and the rod tip noses down slightly under the drag tension.
- **Rest of R3 spec (section 9):** Approved as written.
