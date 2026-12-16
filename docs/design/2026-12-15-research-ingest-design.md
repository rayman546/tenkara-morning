# Research ingest + living-world decisions — design (2026-12-15)

Owner: Topher (all decisions). Written by Claude (orchestrator) from the 2026-12-15 brainstorm.
Status: **awaiting Topher's approval.** Nothing here is built or edited yet.

## Intent and why

Topher commissioned 12 Gemini deep-research dossiers (Google Drive folder "Game Dev", 2026-12-08 →
2026-12-14). Development is paused so that research can (a) inform the backlog items it supports and
(b) reopen a few design calls. The brainstorm also settled a set of new "living world" rules (ecology,
bite rates, clock, weather, seasons). This work records all of it in the live docs so the next
milestones are planned from one consistent canon.

Success = a crew agent or Claude reading `MASTER.md` → `DESIGN.md` → `AGENTS.md` finds every decision
below, each backlog item points at vetted research, and no stale research number can be mistaken for
canon.

## Goals

- Write the brainstorm's decisions into `DESIGN.md` as canon (marked `[Topher 2026-12-15]`).
- Log decisions, new backlog items, research links and the next-milestone candidates in `MASTER.md`.
- One vetted digest per dossier in `research/` (repo), translated to current names/scale.
- Keep the 12 originals outside the public repo for reference.

## Non-goals

- No code, data, tuning or art changes. This is docs only.
- No queue re-ordering beyond adding candidates; Topher orders the queue in a separate step.
- No crew queue files.

## Anti-goals

- A stale research number (32 px/m, LFM3, Mirror Pond, Cedar Trading Post, Wren, Windows paths,
  sun 9.5/glow 2.0 fix) appearing in live docs as if current.
- Research `[MY ESTIMATE]` figures written into DESIGN as decided numbers. Only numbers Topher agreed
  in the brainstorm become canon; everything else is labelled "starting value, tune in playtest".
- Clobbering the uncommitted `DESIGN.md` edits (mouse-steer A/B) or the in-flight `fish-mouse-steer`
  crew work.
- 1 MB of raw Gemini text in the public repo.

## Constraints

- `MASTER.md` and `DESIGN.md` are orchestrator-only; Claude is acting as orchestrator.
- `DESIGN.md` currently has uncommitted changes from another session: edit surgically (targeted
  insertions/replacements), never rewrite the file.
- Before editing, check no live crew run is merging (`crew` status / reports), per AGENTS.md.
- Repo is public: raw research and anything copyright-sensitive stays in `../tenkara-reference/`.
- Commit only when Topher says so.

## Approaches (picked: A)

- **A. Digests in repo, raw outside (picked by Topher).** `research/<topic>.md` digests; raw copies in
  `~/Games/vibes/tenkara-reference/research/`; DESIGN gets new canon sections; MASTER gets decisions +
  links. Agents only see vetted, translated content.
- B. Fold everything straight into DESIGN/MASTER, cite Drive titles — rejected: recipes (rod spring
  constants, shader setups) have no home; crew can't reach Drive.
- C. Commit all 12 originals + digests — rejected: ~1 MB of stale/estimated text in a public repo that
  agents may follow.

## Decisions to record (Topher 2026-12-15)

### D1. Fish stock (replaces population-as-count)

- Each species in each water has a **stock** `s` in (0, 1]. Valuable fish start low (starting stock is
  per species per water, in data).
- **Release:** `s += k_rel × (1 − s)²` with `k_rel = 0.08`. **Keep:** `s −= k_keep × s` with
  `k_keep = 0.055`. Diminishing returns both ways. (≈12 releases 5%→50%, ≈48 to 80%.)
- Stock scales that species' **share** of bites in that water, not overall bite frequency.
- The keep/release prompt shows the fish's sell price (the "do I toss it back" moment).
- Constants live in `data/tuning.json`; starting values, tune in playtest.

### D2. Drift

- While the player is **away** from a water, each stock there drifts toward its starting level
  (both directions) with half-life **2 game days**. While the player is **in** that area, stock is
  frozen (only keep/release move it).
- Drift is expressed in **game days**, so changing day length or season length rescales it
  automatically (test required when built).
- The current logistic regrowth in `ecology.gd new_season()` is retired; the season-start hook itself
  stays for other season-change work.

### D3. Bite share

`bite share = stock × season weight × time-of-day weight × weather weight`

- **Season weight:** 3 values per season (early/mid/late) = 12 per species per year, smoothly
  interpolated. 0 = absent (vanish vs trickle is per species in data). Supports cross-season species
  (e.g. bass late spring → early summer).
- **Time-of-day weight:** a few keyed points (dawn, morning, midday, evening, night) interpolated;
  replaces the hard `active_hours` gate.
- **Weather weight:** per species, only listed weathers; unlisted = 1.0.
- Hatch rules (matched fly shortens wait, widens strike window) stay as they are, layered on top.
- Matrices are data (`species.json` or a new per-species table — builder's call, one source of truth).

### D4. Clock and day

- Pace: **42 s per game hour** (Stardew's 0.7 s/game minute). **14 days per season.** Both in tuning.
- Wake at **5 AM**. Night is playable for night fish. From ~**1 AM** drowsy cue (yawn, slight dim);
  at **2 AM** fade to sleep, wake at home. Nothing is lost; the cost is the next dawn (wake later,
  e.g. 7 AM, proportional to how late you stayed up).
- Stardew-style windows: day fish, evening fish, night fish, rain fish, etc. (via D3 weights).

### D5. Market hours

- Hana's market open ~**6 AM to 6–7 PM** (exact close in tuning; workshop in playtest).
- A **late-night fishmonger** is a later progression unlock (doubles as a late-game money sink).
- **Fish don't spoil.** The cost of a night haul is creel space.
- Hana's fact sheet includes her hours so her answers stay true.

### D6. Weather and seasonal art

- **Weather becomes a fishing input** (D3), not only cozy polish; weather system moves up the backlog.
- Seasonal art = **option B:** season palette tint on everything (exists via `seasons.json`) + real
  variants only for trees (leafy/autumn/bare) and flat card art (grass/foliage cards, small props).
- **Snow follows weather, not calendar:** a global snow-cover value builds while it snows and melts
  over 1–2 game days after. It drives a world-space up-facing snow shader on all 3D models (roofs,
  ledges, rocks), winter card swaps, and ice at water edges. Clear winter day = bare ground, dry roofs.
- Characters change clothes per season through the planned outfit layers.

### D7. Fish loss — trials (build, playtest, keep or cut)

- **Barbless hook slip:** instead of (or alongside) snapping, the hook slips and the fish spooks into
  cover; fly/line return undamaged. Research suggests 60–120 s cooldown on that fish — starting value.
- **Rod–line triangle:** keep the rod–line angle in a 60°–120° control zone; outside it the fish
  gains (straight pull → slip/break risk). Needs a readable rod bend.
- **Mistimed strike = weaker hookset** instead of a miss (Dredge-style); a missed strike leaves the
  fly drifting (COTW-style).
- Existing fail rules stay until trials replace them. "+2 tiers effectively impossible" stays.

### D8. Gear as stats

- Higher tiers **raise stats** (Topher). Rod **types** also carry tradeoffs (research: keiryu = short,
  light, tight cover; honryu = long, heavy line, wind, big water).
- Line, tippet, fly and bait each get stats. Vests/hats/creels raise carry limits (rods carried,
  creel size, flies). `carry_capacity` modifier already exists in `creel.gd`; store/gear items do not.
- **The stat list itself is a separate design pass** (not decided here).

### D9. Scope and canon changes

- **Idle fishing stays** (research's "no idle" rejected); idle default becomes keep, stock effect ¼ (see Claude's calls).
- **Music is happening** (was undecided). Research audio rules attach to it.
- **Steam is the eventual target.** DESIGN non-goal "Not shipping to Steam…" becomes a goal-level
  statement. Consequences: NPC guard-rails become required for a public build; start a provenance list
  now.
- **Placeholder rule:** assets made with a non-commercial model (Qwen-Image-2.1 is the main one) are
  placeholders to replace before Steam; commercially licensed tool output can stay.
  *(Confirmed by Topher 2026-12-15.)*
- **Kokoro (Python) stays**; sherpa-onnx parked until Topher wants to compare.
- **Species realism** (fish where/with whom they really live; yamame vs amago slopes) = later feature;
  for now species can share waters.
- **Rejected from research:** LFM3 model switch (Raon-1 Nano chosen via gauntlet), lighting overhaul
  (already solved by per-area overrides), per-fish hook-shyness and per-pool pressure (stock + drift
  cover it).

### D10. Research filing (backlog links)

| Research | Status | Backlog item |
|---|---|---|
| In-world fight cues (3-state rod bend, line-pitch audio, rumble) | **Next** | with D7 trials; feeds the "replace debug bars" workshop |
| Procedural rod + line upgrade (tip spring, 16–20 node line) | **Next** | with D7 trials |
| Fish as shader-animated cards + streambed shadows | Backlog | J1 decision + R7 |
| Foliage wind shader (blendkit vertex colours) | Backlog | seasonal art pass |
| Small wildlife (frogs, dragonflies, visible hatch) | Backlog | atmosphere / read-the-water |
| Lit QuadMesh sprites + shadow proxy | Backlog | existing "sprite lighting" |
| Water refraction fix, DOF/AA rules (no TAA, blur ≤ 0.06) | Backlog | look polish |
| Moonshine STT | Backlog | P6 voice |
| NPC guard-rails (input cap, output filter, sidecar) | Backlog → required for Steam | packaging |
| Audio bus layout, licensing (CC0/Sonniss, no shipped AI audio), quiet gaps | Backlog; licensing rule into DESIGN now | real SFX + music |
| Qwen-Image-2.1 provenance list | Backlog; start list now | packaging |
| 10-habitat watershed set | Backlog | areas 3–10 menu |
| Steam packaging (signing, AI weights as optional free DLC, export filters) | Backlog | packaging |

## The written output (what the builder produces)

1. **Raw copies:** the 12 dossiers as Markdown in `~/Games/vibes/tenkara-reference/research/`
   (outside repo), file names `YYYY-MM-DD-<slug>.md`, plus an `INDEX.md` with title, date, Drive link.
2. **Digests:** `research/README.md` (index + "how to use: digests only, never the raw files as
   canon") and one digest per topic in `research/`. Each digest: source title/date/Drive link;
   **Adopted** (with backlog pointer); **Already done**; **Parked**; **Rejected (why)**; **Stale
   names/numbers to ignore**; **Recipes worth keeping** (translated to 64 px/m and current names).
   Near-duplicate dossiers share one digest (the two "Claude + Qwen" process docs; the 12-08 and 12-12
   pixel pipeline docs may share one). Digest length: about one page.
3. **DESIGN.md:** new "Living world" section (D1–D6) under Systems rules, replacing the current
   Ecology/Seasons bullets where they conflict; fishing canon gains a "Trials" note (D7); a gear stats
   note (D8); goals/non-goals updated (D9: Steam, music); licensing line updated (placeholder rule);
   audio licensing rule. Surgical edits only.
4. **MASTER.md:** "Last updated"; a decision log entry for 2026-12-15 (one line per D-item); candidate
   backlog gains new items (living-world build, fish-loss trials + cues + rod/line, gear stats design
   pass, weather system, seasonal art, music, provenance list, late fishmonger, species realism) with
   `research/` links; existing items annotated with research links per D10; open decisions updated
   (remove resolved; add: gear stat list, exact market close, season/time/weather matrices content,
   placeholder-rule confirmation); doc map gains `research/` and `docs/design/`.
5. **AGENTS.md:** one line in the doc map/rules: research digests in `research/` are background;
   DESIGN wins on conflict.

## Claude's calls (flagged for Topher to check)

- **Wake-later rule:** bed by midnight → wake 5 AM; otherwise wake = 5 AM + hours past midnight. Auto-
  sleep at 2 AM makes 7 AM the latest wake. Starting value. (Topher confirmed 2026-12-15.)
- **Trophy fish** (Golden Pond Koi, Old Cedar Char) get their **own unique rule set** (not stock);
  designing it is a later pass. Current trophy-window rule stays until then. (Topher confirmed.)
- **Weather weight = 1.0 for everything** until a weather system exists; the term is in the formula
  from day one so data can be written ahead. (Topher confirmed.)
- **Idle fishing and stock (Topher 2026-12-15):** idle default policy changes from **release to keep**.
  Idle keeps and releases (including creel-full auto-releases) move stock at **¼ strength**
  (`idle_stock_mul = 0.25` in tuning). This is a behaviour change to record in DESIGN's idle rules.
- **Placeholder rule** confirmed by Topher as written in D9.

## Left to the builder

- Exact section placement and wording in DESIGN/MASTER, as long as every D-item is findable.
- Digest grouping and file names.
- Whether the season/time/weather matrices are specified as a schema sketch in DESIGN now (recommended:
  a short example block, marked "schema to finalize when built").

## Verification

- Every D-item findable by grep in DESIGN or MASTER.
- `grep -n "32 px\|LFM3\|Cedar Trading Post\|Wren" DESIGN.md MASTER.md` finds no new stale hits.
- `git diff DESIGN.md` shows the pre-existing mouse-steer edits intact.
- Raw research absent from the repo (`git status` shows only `research/`, `docs/design/`, and doc edits).
- Topher reads the diff before any commit.
