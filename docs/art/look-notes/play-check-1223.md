# Play check 1223 — every water plays end to end

Two-view camera + fish shadows merged. Autoplay bot (seeds 1–3) on stream2, circumference_pond,
terraced_pool, cascade_steps, reed_marsh, plus natural mode where it applies. Nothing fixed —
observations only.

Commands used (from the worktree root):

- `GSHOT_FAST=1 GSHOT_TIMEOUT=600 tools/gshot --autoplay <area> --seed <N>` (verdict) and a scratch
  scenario in `.crew-scratch/` that additionally dumps the Journal catch list per run
  (`Journal._entries_by_area`, species + length per landed fish).
- `GSHOT_FAST=1 GSHOT_TIMEOUT=900 tools/gshot --autoplay natural --seed <N>`.

No `SCRIPT ERROR`, `TIMEOUT`, or Godot `ERROR` lines in any run log (`.crew-scratch/log_*.txt`,
21 gshot runs incl. two early stream2 repeats and the reed_marsh shadow probe). Lengths below are deterministic across seeds because the area-autoplay bot uses scripted
`trigger_rise` at a fixed size ratio (no length roll); natural mode rolls lengths.

## Per-area results (autoplay, policy=balanced)

| area | seed | landed/lost | catches | species × length | trophy | errors |
|---|---|---|---|---|---|---|
| stream2 | 1 | landed (finished) | 14 | iwana 22.8 cm ×7, yamame 27.0 cm ×6, trophy char 41.7 cm ×1 | Old Cedar Char (fish_char_trophy_t3) 41.7 cm | none |
| stream2 | 2 | landed (finished) | 14 | same as seed 1 | 41.7 cm | none |
| stream2 | 3 | landed (finished) | 14 | same as seed 1 | 41.7 cm | none |
| circumference_pond | 1 | landed (finished) | 14 | iwana 22.8 cm ×7, yamame 27.0 cm ×6, koi 58.1 cm ×1 | Golden Pond Koi (fish_koi_trophy_t4) 58.1 cm | none |
| circumference_pond | 2 | landed (finished) | 14 | same | 58.1 cm | none |
| circumference_pond | 3 | landed (finished) | 14 | same | 58.1 cm | none |
| terraced_pool | 1 | lost (finished=false) | 13 | iwana 22.8 cm ×7, yamame 27.0 cm ×6 | none | stuck: `trophy window inactive` |
| terraced_pool | 2 | lost (finished=false) | 13 | same | none | stuck: `trophy window inactive` |
| terraced_pool | 3 | lost (finished=false) | 13 | same | none | stuck: `trophy window inactive` |
| cascade_steps | 1 | lost (finished=false) | 13 | iwana 22.8 cm ×7, yamame 27.0 cm ×6 | none | stuck: `trophy window inactive` |
| cascade_steps | 2 | lost (finished=false) | 13 | same | none | stuck: `trophy window inactive` |
| cascade_steps | 3 | lost (finished=false) | 13 | same | none | stuck: `trophy window inactive` |
| reed_marsh | 1 | lost (finished=false) | 13 | iwana 22.8 cm ×7, yamame 27.0 cm ×6 | none | stuck: `trophy window inactive` |
| reed_marsh | 2 | lost (finished=false) | 13 | same | none | stuck: `trophy window inactive` |
| reed_marsh | 3 | lost (finished=false) | 13 | same | none | stuck: `trophy window inactive` |

The fishing loop itself lands every fish in all 15 runs (13–14 catches, no strike/fight failures,
no snaps). The three "lost" verdicts fail only at the bot's final trophy gate, not during fishing.

### Failure detail (exact command + error line)

Command (identical shape for each of the three areas, seeds 1–3):

`GSHOT_FAST=1 GSHOT_TIMEOUT=600 tools/gshot --autoplay terraced_pool --seed 1`

Verdict line (the "error" is the stuck reason; no script/Godot error is printed):

`EVAL {"area_id":"terraced_pool","catches":13,"cheats_used":false,"finished":false,"policy":"balanced","seconds":101.2,"seed":1,"stuck":["trophy window inactive"],"trophy_landed":false}`

Same line with `"area_id":"cascade_steps"` / `"area_id":"reed_marsh"` for their runs.

Cause (read-only observation): `data/areas/terraced_pool.json`, `cascade_steps.json` and
`reed_marsh.json` have no `trophy` block, so `Game.is_trophy_active()` (game/scripts/game.gd:435,
`if trophy.is_empty(): return false`) is always false for them and Autoplay.run appends
"trophy window inactive". stream2 and circumference_pond have trophy blocks and pass.

## Natural mode

Natural mode is hard-coded to the town → stream2 → Mirror Pond campaign
(`Autoplay._run_natural`, game/scripts/autoplay.gd); it does not visit circumference_pond,
terraced_pool, cascade_steps or reed_marsh, so it only exercises stream2 of the five.

`GSHOT_FAST=1 GSHOT_TIMEOUT=900 tools/gshot --autoplay natural --seed <N>`:

| seed | finished | catches (kept) | snaps | trophy | end screen | errors |
|---|---|---|---|---|---|---|
| 1 | yes | 30 (30) | 3 | landed | reached | none |
| 2 | yes | 25 (25) | 6 | landed | reached | none |
| 3 | yes | 27 (27) | 1 | landed | reached | none |

## Keybot

Not run. `game/scripts/keybot.gd` exists but nothing instantiates it (no scene, autoload, or
scenario references it — grep over `game/`, `tests/scenarios/`, `tools/`), and its campaign is
hard-coded to town → stream2 → pond, so it would not cover the other four areas anyway. It would
need a scenario wiring to run at all.

## reed_marsh — did caught fish come from a visible shadow?

No. In every reed_marsh autoplay run the 13 catches were scripted rises, not shadow bites:

1. The area-autoplay bot casts via `Fishing.cast(lane_id, …)` (game/scripts/fishing/fishing.gd:576),
   which does not call `ensure_shadows` — only `cast_to()` (line 547) builds shadows. Verified at
   runtime: after a full reed_marsh autoplay run, eval
   `get_tree().root.get_node("Fishing").get("shadows") != null` returned `false`
   (`.crew-scratch/log_reedmarShadow.txt`). So `shadows` was null for the whole run and the
   shadow-bite path (`_shadow_bite_decision`) never ran.
2. Zero catches in the Journal carry `"rolled": true` (shadow/natural rolls set
   `_rolled_length_cm` and mark the catch rolled); all 13 are the fixed-ratio scripted sizes
   (iwana 22.8 cm, yamame 27.0 cm).

`data/areas/reed_marsh.json` has `"fish_shadows": true`, so shadows do exist in real play
(natural/keybot paths aim at them via `_natural_aim_target` / `_pick_aim_target`), but the
area-autoplay verdict never exercises them. Whether visible-shadow fishing works in reed_marsh
remains UNVERIFIED by this check — no available bot plays it naturally.

## Labels

- stream2, circumference_pond autoplay + natural (stream2 leg): TESTED (verdicts read; catches
  parsed from Journal dumps).
- terraced_pool, cascade_steps, reed_marsh fishing loop: TESTED (13 catches each, verdicts read);
  their trophy gate: NOT A BUG in the water — missing `trophy` data blocks, reported above.
- reed_marsh visible-shadow catches: UNVERIFIED (no natural-mode bot for that area).
- Keybot: not run (no wiring).
