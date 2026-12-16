You are the orchestrator for Tenkara Morning, a cozy HD-2D tenkara fishing game in Godot 4.7.2 at
~/Games/vibes/tenkara-morning (public GitHub repo rayman546/tenkara-morning; push main after merge).
Start in /home/tomato/Games/vibes/tenkara-morning (always cd to the main checkout before editing
queue/docs; the shell sometimes defaults to the ~/Games/vibes/tm-crew/_integration worktree).

Read in order first: MASTER.md → DESIGN.md → AGENTS.md → ~/Projects/crew/ORCHESTRATING.md.
Old docs live in docs/archive/ and are history only. This handoff written 2026-12-16.

CURRENT STATE (2026-12-16):
- main = 43ddcc7 pushed (docs/handoff commit on top of 68d3a1b: fish-batch-2 sprites + roster doc;
  code main before that = 3f125ee m28). Full suite 358/0 on code main (386/0 on the living-world-core
  integration below). Working tree clean.
- JUST FINISHED ON INTEGRATION, NOT MERGED: milestone `living-world-core` on branch
  `crew/living-world-core/integration` @ `f1c77a9`; verified suite 386/0 in
  ~/Games/vibes/tm-crew/_integration. Crew 1h50, 5 merged + 3 superseded fixups. Report
  crew/reports/living-world-core.md; queue crew/queue/living-world-core/.
  What it does: clock 42 s/game hour (day_length_seconds 1008), 14-day seasons, wake 5 AM, drowsy 1 AM,
  sleep 2 AM -> wake 7 AM at player_house + autosave; clock now actually ticks in play and freezes in
  pause/modals; hour-driven day/night look (data/daylight.json blended by SceneLook; interiors
  unchanged); stock/drift/bite-share ecology rewrite (species_stock per area, bite blocks for the 12
  existing species from docs/design/2026-12-15-fish-roster-32.md, release +0.08*(1-s)^2, keep -0.055*s,
  idle x0.25, drift half-life 2 game days when away, bite_weight = stock x season x time x weather with
  weather 1.0 until weather exists, overall bite rate independent of stock, sakuramasu wired into
  stream2); save v2 with "ecology" blob + v1 migration; new_season regrowth retired. species_caps and
  old species fields kept so existing tests stay green.
  Review frames opened by previous orchestrator:
  ~/Games/vibes/tenkara-reference/review/2026-12-15-living-world-day-night/ (4: dawn 06:00, midday
  12:00, dusk 18:00, night 00:00) + docs/art/look-notes/living-world-clock.md. Rough edges: WaterMist
  never clears at midday; dawn warmth subtle; dusk reads overcast not golden; night water glitter too
  bright/busy, near bank brighter than water, white aim arc brightest thing; small pale blob upper-left
  treeline at night.
- 20 NEW FISH SPRITES DONE (2026-12-15): Nano Banana 3 batch 2, all chopped and pushed (68d3a1b) into
  game/assets/fish/ as 160x80 RGBA (fish_oikawa_t1, tamoroko_t1, aburahaya_t1, yoshinobori_t1, dojo_t1,
  ugui_t2, rainbow_trout_t3, brown_trout_t3, namazu_t3, ito_t4, wakasagi_t1, medaka_t1, bitterling_t1,
  pumpkinseed_t2, tench_t3, largemouth_bass_t3, unagi_t3, grass_carp_t4, snakehead_t4, sea_bass_t4).
  Contact sheet art/review/fish_batch2_contact.png; raw sheets art/incoming/sheet_fish_*_v1.jpeg.
  NOT yet in data/species.json — roster data job is next after living-world-core.
- MILESTONES DONE EARLIER (all merged/pushed): save-fix (save slot 0 + travel autosave), m28 player
  house interior (shell, 12 furniture, 7 cards, town HOUSE door, interior render flags; frames
  2026-12-15-m28-player-house/; rough edges logged: dark DOF blobs, room-2 camera outside east wall,
  futon blocking angler, floating fish-print card, "B shop" hint inside the house), fish-feel,
  fish-feel-fix, npc-facts-dialogue, angler-v2, m27, m26...
- PARKED, NOT MERGED: `fish-mouse-steer` on local branch `crew/fish-mouse-steer/integration` @ 98de641
  (relative/screen mouse fight steering + pause-menu MouseSteerToggle; 352/0 on branch; cut from before
  c5b8ed7). Topher keeps deferring the A/B live test — do not merge until he says "continue"; do not
  queue over its files (game/scripts/area_base.gd, data/tuning.json, game/ui/pause_menu.*). Note
  living-world-core rewrote area_base.gd/tuning.json heavily, so that branch will need a merge/rebase
  and likely a rebase of the toggle when he finally decides.
- Topher has live-played m28 (liked it: "looks pretty good for now") and save-fix is on main awaiting
  a title Continue test. Fish-mouse-steer steering untested.
- Fish roster decision (Topher 2026-12-15): target 32 species total = 12 existing + 20 new drafted in
  docs/design/2026-12-15-fish-roster-32.md (10 stream, 10 pond; oddballs Namazu, Largemouth Bass,
  Unagi, Snakehead, Suzuki). Bite tables approved as drafted ("go with whatever you draft for now").
  Long-term goal eventually 150 fish; animation of new fish via sprite-kit later.

FIRST ACTIONS:
1) Spot-check `git log -p 68d3a1b..crew/living-world-core/integration -- game/scripts/clock.gd
   game/scripts/world/ecology.gd game/scripts/fishing/fishing.gd game/scripts/save.gd` (clock pacing,
   sleep/wake/autosave target, stock/drift formulas, bite weights, save v2 migration), and look at the
   day/night frames yourself.
2) Report to Topher with the living-world-core summary, rough edges, and how to try it live
   (`cd ~/Games/vibes/tm-crew/_integration && tools/launch.sh`). Stop for his "continue" before merging
   to main unless he has already said so.
3) On his OK: merge `crew/living-world-core/integration` --no-ff into main (message ending
   Co-Authored-By: Claude Code <noreply@anthropic.com>), run full suite on main (expect 386/0), update
   MASTER.md (main hash, 386/0, living-world-core history row, move current-state bullet to merged,
   open decisions with rough edges), commit MASTER + queue + report, push origin main.
4) THEN next on the approved order (nothing queued yet — confirm with Topher or proceed if he green-lights):
   - **`fish-roster-32` data job**: add the 20 new species to data/species.json (ids, names, tiers,
   min/max cm, area_id stream/pond, seasons, active_hours compatible with bite block, preferred_flies,
   sprite path res://game/assets/fish/<id>.png, bite block) per docs/design/2026-12-15-fish-roster-32.md;
   add their stock to stream2/pond species_stock; update FactSheet/area caps tests that count species;
   autoplay/full-loop/trophy tests to still pass; tests first. Note trophies (char, koi) stay
   window-based; sakuramasu already added by living-world-core. Existing tests that assert species
   counts per area will need updating (test_area_stream expected 6 caps, test_art1_fish, test_npc_facts_v2,
   test_fact_sheet_full, test_hub_and_pond). Sprites exist already so test_art1_fish should pass once
   wired.
   - **`living-world-economy`**: Hana market hours (~6 AM-6/7 PM, exact close open decision; closed
   outside hours with a message; Hana fact sheet includes her hours), idle default policy keep with x0.25
   stock (already in Ecology.keep/release mul path; change idle.gd default + tests), keep/release prompt
   shows the sell price (the "toss it back" moment). Late-night fishmonger is a later unlock, not this.
   - Then: fish-loss trials + in-world fight cues + rod/line upgrade (absorbs trivial fish-hud fixes
   "broke on a Tippet!" wording + empty Line Out bed; don't gold-plate debug bars) → gear stats design
   workshop (Topher) → J1 animated-fish install (sprite-kit) → weather system → seasonal art →
   Hana's market interior → NPC dialogue polish (prose edit pass, Dot hot-water, greeting twice, Mirror
   Pond naming, distinct Hana voice) → pond smoothing/rim → angler-v2 tone/hand_r (Claude tools job) →
   TRELLIS prop dressing pass → rest of backlog. Order lives in MASTER "Planned queue".

CREW RULES / PREFERENCES:
- Solo jobs go to Tomato only (`"worker":"tomato"`, run `--workers tomato,cloud`). msi is slow; only for
  genuine parallel fill. Keep tunables in data/tuning.json, not code.
- Crew tests run in package form only: `cd ~/Projects/crew && python3 -m unittest discover -s
  crewlib/tests -t . -q`.
- Never commit ~/Games/vibes/tenkara-reference/ content (reference dir: real path was moved to
  ~/Pictures/Tenkara Morning Reference then UNDONE — it lives at ~/Games/vibes/tenkara-reference/;
  ~/Pictures/Tenkara Morning Reference/ holds only 6 copied fish-prompt attachments: palette +
  sheetA/B raw jpeg + contact pngs + style sheet; GeminiNB3 outputs live in ~/Pictures/GeminiNB3 outputs/).
  Crew agents never edit MASTER/DESIGN/AGENTS.
- Never kill a `crew watch` process — Topher may be watching. Don't watch a run; use crew wait/status/
  report. `crew run` startup deep-lints ~30-60 s; `crew wait` may say "no run live" if called too early —
  wait for the lock in ~/.local/state/crew/ORCHESTRATOR or pgrep.
- `crew followup <job>` creates NNb-<id>-fix.json; edit its brief and owns, set dependent impl jobs'
  deps to the fix id, `crew retry <job>` if a blocked job needs requeueing, then `crew run` again.
- `crew/queue/` is committed with the milestone; `crew/state`/`runs` are not. owns supports globs and
  `dir/**`; .import/.uid sidecars are auto-owned; `.source.json` is NOT auto-owned (include it in owns).
- Tests first as separate jobs; copy visual review frames to
  ~/Games/vibes/tenkara-reference/review/YYYY-MM-DD-<name>/ and open EVERY frame yourself; stop at
  every milestone for Topher's "continue"; metric units; ask when design is unclear. Never weaken a
  check; if a job NEEDS files it can't own, make a followup on the owning job rather than widening
  permissions silently.
- Open decisions in MASTER currently include: fish-mouse-steer A/B; NPC dialogue rough edges (Topher
  prose edit pass, Dot hot-water 2/108, greeting twice, Mirror Pond vs Circumference Pond naming);
  angler-v2 hand_r/tone; living-world-core checkpoint + rough edges; m28 playtest rough edges; market
  close time 6 vs 7 PM; trophy rule set (char/koi); J1 fish-animation install; 900k town target;
  pond gate hardness; music/audio recording route; voice input timing. Bite tables content RESOLVED
  (approved draft). Keep MASTER as single place scope lives: anything Topher decides goes there, dated,
  before it goes into a crew queue.
- Reference frames / look notes: docs/art/look-notes/; review frames live outside repo.
- When Topher says "hold off", stop and wait. When he gives playtest/bug notes, turn them into a
  test-first crew queue on Tomato, run it, review frames/tests, report, merge only on his OK.
