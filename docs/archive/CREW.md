# CREW.md: the local Qwen4 crew on Tenkara Morning

The crew tool lives in `~/Projects/crew` (`crew` on PATH; `tools/crew` here is a shim). **Read
`~/Projects/crew/ORCHESTRATING.md` first**: roles, queue format, lint, running, hand-offs, end of milestone. This
file holds only what is specific to this game. Settings: `crew.toml`; agent rules: `crew/AGENT.md`.

## Why the crew exists
Topher, in his words: "use as little of my usage limits from Claude and Gemini as possible to get as much of the
game done as possible, and then later we can finish by polishing things up using Gemini or Claude. But I want the
meat and bones to be produced by QWEN4."

## Workers on this game
Default crew: tomato (L, M, S), msi (S only: Topher 2026-12-10, it slows runs), cloud (reviews only). Beelink is
too slow for the default crew (`--workers tomato,msi,beelink`). The breaker is opt-in to save OpenRouter credits
(Topher 2026-12-10): add `--workers tomato,msi,cloud,breaker` only when jobs keep passing review but failing in play.
Tomato pauses while Topher plays: `tools/launch.sh` runs `crew pause tomato`, and `crew.toml [pause]` also pauses
it while a windowed Godot runs. Its job is re-queued, not failed.

## Godot specifics
- **Agents' `godot` has a time limit** (`crew/bin/godot`): 10 min for authors, **4 min for reviewers and the
  breaker** (Topher 2026-12-10: a reviewer's probe that never quit held the only reviewer for 10 min), or
  `GSHOT_TIMEOUT` + 1 min if longer. A probe script with an error never reaches `quit()` and would hang. The
  dispatcher's own checks don't go through it. Override with `CREW_AGENT_GODOT_TIMEOUT` (seconds).
- **Import settings come from the main checkout:** `*.import` files are gitignored, so `crew/setup.sh` copies them
  from here into each worker's folder and re-imports when they changed. Change an asset's import settings in the
  main checkout, not in a crew folder.
- **Godot `.uid` files** for owned scripts are allowed automatically.
- **Scope unit-test checks to the job's own test files.** `tests/run_tests.gd` takes `TEST_ONLY=a.gd,b.gd` and
  `TEST_SKIP=c.gd` (a name in `TEST_ONLY` that does not exist fails the run). Presets: `test:test_x.gd`, `suite`.
  - Test job: `TEST_ONLY=test_x.gd` must FAIL on `test_x.gd` (and not with "could not load"). Mark it
    `"expect_red": true` or title it "Failing test: ..." so lint checks that.
  - Code job: `test:test_x.gd` passes with no `SCRIPT ERROR`; then the suite with `TEST_SKIP=` the other pairs'
    still-red files shows no `FAIL`.
  - Never `tail -3 | grep ' 0 failed'`: the summary is not in the last 3 lines once a test prints (2026-12-10).
- **A milestone integration branch is cut from main when it starts:** merge main into it for later runner changes.
- **A check that writes files makes them part of the job**: `build_truth_suite.gd` regenerates
  `tests/npc/truth_suite.json`; list it in `owns`.
- **Check commands:** unit tests as above; visual or flow scenarios
  `tools/crew-check gshot tests/scenarios/<x>.json --fast --expect key:value`; bot runs
  `tools/crew-check autoplay campaign --seed 1 --expect finished:true --expect catches:>=10`.
- **Looks and feel are Topher's.** Jobs that change how something looks end in a gshot check that saves frames.
  Reference pictures (Octopath) live in `~/Games/vibes/tenkara-reference/` and never go in this public repo.

## End of milestone (game steps)
Run the full suite and a natural autoplay in `~/Games/vibes/tm-crew/_integration/` (first time:
`godot --headless --path . --import`, or every texture fails to load). Open some frames. Merge to `main` only after
Topher's "continue".

## History
Built and piloted 2026-12-09 in `~/Games/vibes/tm-crewtool/` (branch `crew-tool`, kept until the game ships:
`crew/runs/m0-pilot/` and `crew/reports/m0-pilot.md`). Moved out into `~/Projects/crew` on 2026-12-10 so other
projects can use it. The crew follows `AGENTS.md` except where its "Crew agents" section says otherwise.
