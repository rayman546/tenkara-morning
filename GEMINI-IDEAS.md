# Tenkara Morning — Brainstorming & Plan Refinements (Gemini)

> **APPROVED (Topher, 2026-12-08): all items in this file.** Tracked with phases in `ROADMAP.md`; the soft-gating and hub-NPC decisions are also written into DESIGN.md and PLAN.md B6.

> **Note:** This document captures design refinements, technical recommendations, scope trims, and new cozy HD-2D Tenkara ideas from our brainstorming session. `DESIGN.md`, `PLAN.md`, `AGENTS.md`, and `PROGRESS.md` are intentionally left untouched for now so we do not collide with Claude while it finishes the toolchain/angler work. Once Claude wraps up, we can fold the approved items into `DESIGN.md` and `PLAN.md`.
>
> **Skeleton Build Note:** When building the Godot skeleton, we will also maintain a `LESSONS-LEARNED.md` gotchas log (Godot 4.7 quirks, scene/import traps, GDScript pitfalls, `gshot` nuances) so Qwen-4 and any follow-on agent do not get hung up on the same issues.

---

## 1. Plan & Design Refinements to Sync

### Soft Gating (No Hard Area Locks)
* **Target docs:** `DESIGN.md` (Scenes, Soft gating), `PLAN.md` (Global Constraints, Task B6)
* **Decision:** Every area is walkable from the start—no hard "buy gate item to unlock Area 2" lock. Instead, higher-tier areas contain bigger, more valuable species alongside smaller fish. Low-tier rods/tippets can only land the small fish and will snap on larger/trophy fish, creating a natural gear progression toward better rods, lines, and tippet.

### Modular Individual Clothing Pieces
* **Target docs:** `DESIGN.md` (Foundations #5, Outfits), `PLAN.md` (Task B1 `Angler`), `AGENTS.md` (Sprite route)
* **Decision:** Keep individual wearable equipment slots (`hat`, `vest`, `shirt`, `pants`, plus procedural `rod` in Godot) rather than baking whole outfits into single sheets.
* **Why:** Individual pieces carry gameplay modifiers through the unified `Modifiers` pipeline (e.g., hats that hold extra flies, vests/pants that increase how many collapsible rods you can carry).
* **Pipeline implication:** In the MPFB2 → pixel pipeline, design the sprite system for modular swaps from day one (separate composable per-slot layers or clean per-slot overlays sharing one animation clock) so new hats/vests/pants/shirts can be added as data + layer sheets without combinatorial art explosion.

### Non-Blocking Kokoro TTS & Distributable Bundling
* **Target docs:** `DESIGN.md` (Constraints, NPCs), `PLAN.md` (Task A2, Task B4), `AGENTS.md` (Tools table)
* **Technical fix:** Never call `tools/kokoro-say` synchronously via `OS.execute` on Godot's main thread—a 0.6–1.3 s block per sentence will freeze water, animations, and subtitles. Run TTS generation on a background `Thread` / `WorkerThreadPool` or via a lightweight persistent local sidecar process.
* **Packaging goal:** Keep all paths relative and sidecar launches clean (game + Raon-1 Nano + Kokoro) so the project can later be bundled into a standalone executable or tarball for easy friend playtesting.

### Compact Full Local Fact Sheet for NPCs
* **Target docs:** `PLAN.md` (Task B4 `FactSheet.build`)
* **Decision:** Drop fragile `question_kind` intent classification/routing. Since an area's live truth (active hatch, top hot spots, recent player catches/releases, shop/gear info) fits easily into ~8–12 concise lines (well under a 2k–4k token budget), always pass the compact full local fact sheet + NPC persona and let Raon-1 Nano answer naturally from it.

### Fishing Controls & Visual Affordances (B2 Prerequisite)
* **Target docs:** `DESIGN.md` (Core loop), `PLAN.md` (Task B2)
* **Decision:** Before writing B2 code, explicitly nail down:
  * How the player aims a cast and picks a lane (aim reticle/arc).
  * How lanes and current speed are read visually on the water.
  * Visual cues for dead-drift vs. drag refusal, the rise ring, and rod-tip tension/flex during a fight.

### Idle Fishing in Phase 1 (Economy Calibration + Modifiers)
* **Target docs:** `DESIGN.md` (Idle fishing), `PLAN.md` (Task B3)
* **Decision:** Keep idle fishing in Phase 1 so we can validate the game's economy and budget early.
* **Progression:** Hook idle bite rate and idle size-cap bonuses into the unified `Modifiers` pipeline so late-game gear/items can make idle fishing meaningfully more profitable over time—while still never out-earning active play.

### Ambient Audio & SFX
* **Target docs:** `DESIGN.md` (The game / Look), `PLAN.md` (Task B2 / B5)
* **Decision:** Add a looping mountain-stream ambient bed plus core fishing SFX (cast whoosh, fly plop, rise splash, line tension creak, footsteps) to complement spoken NPCs and carry the cozy morning atmosphere.

---

## 2. Phase 1 Scope Simplifications (Trim / Defer)

* **Save Migration (`version:0 -> version:1`)** (`PLAN.md` Task B1): Keep `"version": 1` in `user://save_<slot>.json` from day one, but defer writing migration code and fake `version:0` fixtures until a v2 schema change actually exists.
* **Unused Phase 4–5 Stub JSONs (`food`, `outfit`, `pet`)** (`PLAN.md` Task B1): Keep `Registry` and `Modifiers` generic over any string `type` so future types drop right in, and author those item JSONs when we reach Phases 4–5 instead of cluttering Phase 1 with unused placeholder files.
* **Strict Silhouette IoU in `sprite-check` for Blender/MPFB2 Renders** (`PLAN.md` Task A4, `data/sprite_standard.json`): Silhouette IoU was designed to catch AI image-generator pose drift. For deterministic Blender/MPFB2 renders, keep cell-size, palette-cap, and hard-alpha checks, and skip strict IoU so it doesn't block expressive poses.
* **Hub NPC Count** (`DESIGN.md` Scenes, `PLAN.md` Task B6): Ship Phase 1 with **1 memorable shopkeeper in the Hub** + **1 fellow angler on the stream in Area 1** rather than two direction-giving hub NPCs—proving the full NPC/TTS/economy loop with half the persona and sprite overhead.

---

## 3. New Cozy HD-2D Tenkara Vibe Features (Mapped to Phases)

### Visible Current Seams & Pockets *(B2 / B5)*
Subtle animated foam streaks and current lines on the water surface so players can visually read fast seams vs. slow pockets behind boulders—turning "drag = refusal" into an intuitive, readable water skill.

### Kebari "Sasoi" (Fly Pulse) *(B2)*
Tenkara's reverse-hackle *kebari* flies pulse and breathe when you gently twitch the rod tip. Adding a single optional tap during the drift lets you entice hesitant fish in slow pools (while spamming it spooks them), capturing authentic tenkara feel with zero UI clutter.

### "Sit & Watch" + Morning Mist *(B5)*
Pausing or sitting on a bankside boulder gently widens/zooms out the camera, **fades out the minimal HUD completely**, brings up the stream ambience, and reveals subtle fish shadows or distant rise rings—rewarding patience and making the *"Morning"* in *Tenkara Morning* palpable.

### Weather & Light Shifts *(B3 / B5)*
Data-driven weather tied into the season/time tables: morning mist burning off into dappled sunbeams, or a light drizzle that triggers an insect hatch and breaks up the water surface (shrinking the fish spook radius).

### Diegetic Field Notebook (All-in-One Menu) & Ultra-Minimal Live HUD *(B1 / B3 / B5, expanding in later phases)*
* **Ultra-minimal live HUD:** Outside the notebook, keep only a tiny corner indicator (time, creel count, active fly)—and fade even that out during "Sit & Watch" mode.
* **Opening transition:** Pressing `Tab` / `N` plays an "open notebook" pose on the angler, gently eases the 3D camera in (letting tilt-shift DoF soften the stream behind you), and opens a **two-page paper spread** with bookmark tabs and crisp paper-turn SFX while water ambience continues softly.
* **Clock behavior:** Pauses the in-game clock while reading by default, with a player option (at new game / in settings) to let time keep ticking instead.
* **Approved 4-tab 2-page spread layout:**
  1. **Gear & Loadout:** *Left:* Active loadout (rod, line, tippet, fly) + individual clothing slots (`hat`, `vest`, `shirt`, `pants`) with modifier badges. *Right:* Pack & tackle box to inspect and equip owned gear/clothing.
  2. **Stream & Notes:** *Left:* Area, season, day, time-of-day sun arc, weather, and combined active modifiers. *Right:* Auto-jotted hatch checks and the last 2–3 NPC tips heard in this area.
  3. **Creel & Camp:** *Left:* Current creel (kept fish, cm, tier, est. sell price, capacity bar, release option). *Right:* Money, camp-chair idle fishing settings (keep/release default, current idle rate/size cap), and Save / Settings.
  4. **Catch Catalog:** *Left:* Species index (inked silhouettes vs. caught pixel stamps by area). *Right:* Personal best (cm), caught vs. released counts, winning fly/season/time, and field notes—naturally seeding the Phase 4 Museum.

### NPCs Reacting to Recent Player Actions *(B4)*
Include recent player catches, releases, and trophies in the local fact sheet so streamside NPCs comment naturally on what you just did (*"Saw you put that big char back—good on you, this pool's been thin lately"*).
