# Handoff prompt: Tenkara Morning, next session (written 2026-12-18 ~15:00)

Paste this to start the session:

---

You're picking up as Tenkara Morning orchestrator. Topher is at the computer. Before anything else, refresh
context in this order, and say in two lines what state you found:

1. `~/Games/vibes/tenkara-morning/MASTER.md`. It holds all scope. Read the planned queue, the morning check list,
   and **"Topher playtest 2026-12-18 afternoon"** (his decisions plus 7 screenshot notes).
2. `AGENTS.md`, `CREW.md` (crew rules), `~/Projects/crew/ORCHESTRATING.md` (crew playbook).
3. Memory: the `handoff_crew_next_session`, `feedback_crew_does_the_work`, `feedback_crew_always_watch` and
   `gotcha_gshot_real_save` notes.
4. `git -C ~/Games/vibes/tenkara-morning log --oneline -15` and `crew status day-1218` (should be idle, all merged).

Rules that bit us recently:
- The crew does the work. I write specs, queues, MASTER and research digests, and build Claude-owned Blender assets.
- Every crew run gets a watcher.
- Tests come first, as separate jobs with `expect_red`.
- Open every review frame myself.
- **Never touch Topher's real save** (`~/.local/share/godot/app_userdata/Tenkara Morning/save_0.json`). Every
  Godot run uses a private `XDG_DATA_HOME`; run the suite by hand with `tools/run-tests`.

## Branches waiting on Topher
- `crew/overnight-1216/integration` (`4ce1198`): played; he liked it. Contains weather core, NPC polish, ui-fit,
  gear equip. **Ask: merge to main?**
- `crew/overnight-1218/integration` (`a043b20`): played; pond rim "much better". **Ask: merge?** (Hana's voice
  not answered yet.)
- `crew/day-1218/integration` (`f598051`): **not played yet.** Has the angler tone/hand fixes and the shoji night
  windows. Launcher: `bash ~/Games/vibes/tm-play-day1218/tools/launch.sh`. His "window still bright at 20:37" note
  came from the 1218 build, which lacks this fix: have him re-check on day-1218. Open question: the green
  overalls in cast/hookset/net.

## Start here (suggested order; confirm with Topher)
1. **NPC model judging session.** He's at the computer and wants to judge the NPC backend LLMs himself, side by
   side. Prior scripted trials are in `research/npc-models.md` (Raon thinking OFF kept; Granite 4.2 3B and
   Qwen3.5-2B tried). Use `tools/npc-serve`, `tools/gauntlet-npc.py` and the truth suite; give him the same
   questions to each model, blind if practical. Use the model-gauntlet skill. Stopping Qwen4 frees the GPU, so
   pause the crew first.
2. **Queue the approved logic work** (specs first, then crew jobs):
   - Dev time skip: sleep or skip to next morning / +N hours, regardless of tiredness, in the pause menu's dev
     section.
   - Weather streak caps (`docs/design/2026-12-18-weather-streak-caps.md`, approved). Needs the weather core:
     merge 1216 first, or base it on that branch.
   - Fish market install (ASSET-REQUESTS `20261218-fish-market-interior.md`, approved) plus the new ice-bed
     feature: it shows the fish he sold Hana the day before.
   - Chat input: Enter submits (note `133539`).
   - HUD top bar scales with window size, so the coin emblem is never pushed (note `133240`).
3. **NPC life content (approved, high priority).** Draft it with Topher. It covers week events, NPCs' opinions of
   each other, and small stories. It also covers a forecast: every NPC knows today's and tomorrow's weather, each
   from an in-character source (morning radio, "Hana told me"). Also a radio in the player's house.
   Back burner: a pocket radio with stations.
4. **Look notes** (each needs his eyes on frames):
   - Depth-of-field blur far too strong (`144153`).
   - Moonlight looks like spotlight pools and the angler is too dark at night (`143724`).
   - Pond outlet: a channel cutting through the hill at the bridge (`144019`). This is Claude-owned terrain work.
   - Idle-fishing chair must face the water (`144056`).

Later, not now: pond rim rocks/trees ("decoration after meat and bones"), and more pronounced rod-flex differences
(gear stats pass).

Each day: check Drive (`title contains 'Deep Research'`) for a new Gemini dossier and digest it into `research/`.
The 12-18 weather dossier is already in `research/weather.md`.
