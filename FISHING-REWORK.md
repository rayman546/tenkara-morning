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
