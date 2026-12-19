# Weather system — design-plan task (rewritten 2026-12-16 via /sharpen)

Goal: settle the weather system's design so it can be built (planned-queue item 6),
with any settleable choice settled by OBSERVATION instead of opinion, and
product/preference choices left for Topher. Deeper, not bigger: one design pass,
no implementation, no merge.

## Where things stand (verified 2026-12-16)

- `Fishing.bite_weight()` (`game/scripts/fishing/fishing.gd:610`) already multiplies in
  `bite.weather[weather_id]` when tuning `weather_enabled` — the flag does not exist
  in `data/tuning.json`, so the term is permanently 1.0. Plumbing exists, system does not.
- 31 of 32 species already have drafted weather blocks in `data/species.json`
  (overcast ×22, rain ×20, clear ×9; weights 0.9–1.6). Vocabulary implied:
  clear / overcast / rain / snow.
- DESIGN D6 canon: weather is a fishing input; snow-cover is a global value built while
  it snows, melting over 1–2 game days, driving a world-space up-facing snow shader on
  3D models, winter card swaps, ice at water edges. Snow follows weather, not calendar.
- No spec doc, no weather code, no weather content in `research/` beyond the above.

## 1. Raw material (read these BEFORE writing anything)

- `data/species.json` weather blocks — the drafted weights are the constraint the
  design must satisfy; count them yourself, don't trust prose.
- `research/fishing-feel.md` — the digest's weather/spawn notes.
- `../tenkara-reference/research/` — the 12 RAW Gemini dossiers. Grep for
  weather/rain/snow/storm and skim the weather-relevant sections of
  environment-terrain, procedural-animation, and fishing-feel. The digests are
  derivative; the dossiers are the primary material. Quote dossier claims with file+line.
- `docs/design/2026-12-15-research-ingest-design.md` D3/D6 — what the brainstorm
  already decided, so the plan doesn't re-litigate it.
- The actual shipped games, for real numbers: Stardew (weather tables + rain fish),
  COTW (weather/wind pressure on animals). Primary beats digested.

## 2. Methods and tools (specific)

- Generator class: Markov transition table per season vs weighted daily roll vs
  scripted/scriptable events. Evaluate all three against the species weights
  (can each produce overcast-heavy stretches? streaks long enough for rain-1.5 fish?).
- Calibration: write ONE Python simulation (`tools/` scratch is fine) that runs the
  drafted `species.json` weights through each generator class and measures, per
  season: share of days by weather, mean rain streak length, and the distribution of
  best-available bite share across species (does any species starve or dominate?).
  Numbers decide the generator class — this is an experiment, not a taste call.
- Test harness: extend `tools/gauntlet-npc.py` truth-suite generation with weather
  questions ("Is it going to rain?" style, what the fact sheet must stay true about);
  add a gshot scenario that forces weather ids via eval and checks bite selection
  shifts as designed (deterministic, `GSHOT_FAST=1`).
- Look coupling: note where a snow-cover uniform would hook `SceneLook`/shaders —
  one paragraph, no shader work in this pass.

## 3. Prototype and recommend (settleable by observation)

Prototype with the simulation ANY choice an experiment can settle: generator class,
transition parameters, streak lengths, season weather tables, how hard rain fish are
allowed to dominate. For each, state the measured evidence and recommend the option
the observations support — observed result drives the recommendation, not prior taste.

## 4. Topher decides (no experiment settles these)

- Which weathers exist and their names (is `snow` in v1, or clear/overcast/rain first?).
- Whether NPCs mention/forecast weather (fact-sheet truth burden vs cozy value).
- Whether weather gates anything besides bite share (travel? NPC mood?).
- v1 scope vs weather-driven snow/seasonal-art split (queue item 6 vs 7 boundary).
- Anything the simulation surfaces that looks like a balance lever only a designer
  should turn (e.g. rain-1.6 fish frequency).

## Deliverable

One spec at `docs/design/2026-12-16-weather-system.md`: generator choice + measured
evidence table, recommendation per settled choice, explicit question list for Topher,
v1 scope proposal, look/snow hookup note. Docs only — no game code, no merge.