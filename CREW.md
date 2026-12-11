# CREW.md: orchestrating the local Qwen4 crew

Read this if you (Claude, Gemini, or Topher) are asked to run the crew. Design and reasons: `docs/superpowers/specs/2026-12-09-crew-design.md`.

## Why the crew exists
Topher's goal, in his words: "use as little of my usage limits from Claude and Gemini as possible to get as much of the game done as possible, and then later we can finish by polishing things up using Gemini or Claude. But I want the meat and bones to be produced by QWEN4."

So the cloud model plans, writes the queue, judges the results and polishes. Qwen4 writes the bulk of the code. The orchestrator's tokens go on two things: a good queue at the start and an honest review at the end. Not on babysitting the middle.

## Roles
- **Topher**: approves milestones, judges how things look and feel. Nothing reaches `main` without his "continue".
- **Orchestrator** (Claude or Gemini, one at a time): writes the queue, runs `tools/crew run`, reads the report, writes fix-up jobs, reports to Topher, merges to `main` after his OK.
- **Dispatcher** (`tools/crew`, no AI): hands jobs to free workers, runs checks, retries, gets a review, commits and merges into the milestone branch.
- **Workers** (Qwen4 through Pi, all working in git worktrees on Tomato under `~/Games/vibes/tm-crew/<worker>/`; only the model runs elsewhere).

## Workers
| Worker | Model runs on | Reached at | Context | Speed (decode) | Gets |
|---|---|---|---|---|---|
| tomato | Tomato RX 6700 XT | 127.0.0.1:8083 | 256K (jobs use up to 128K) | ~55 tok/s | L, M, S |
| msi | msilaptop RTX 3050 4 GB | ssh tunnel 127.0.0.1:18083 | 64K | ~28 tok/s | S only (Topher 2026-12-10: it slows runs; tomato takes M and L) |
| cloud | OpenRouter `deepseek/deepseek-v4.1-flash-1017` | https (key from `~/.hermes/.env`) | 128K | fast | reviews only, never codes |
| breaker | same OpenRouter model | https | 128K | fast | after a review approves: hunts for cheating and test gaps; read + bash only, never codes or reviews |
| beelink | Beelink 680M iGPU | ssh tunnel 127.0.0.1:18087 | 128K | ~14 tok/s | S, and reviews (not in the default crew; `--workers tomato,msi,beelink`) |

Default crew: tomato, msi, cloud [Topher 2026-12-09: Beelink too slow; a cheap cloud model reviews, Qwen4 still writes all the code. Topher 2026-12-10: the breaker is opt-in to save OpenRouter credits: add it with `--workers tomato,msi,cloud,breaker` only when jobs keep passing review but failing in play].

**The breaker** runs after the reviewer approves a job. It reads the diff, the brief and the tests the checks run, and asks one question: does this pass by cheating (hard-coded answers, skipped logic, tests that assert too little or call a path the game never uses), or does the brief ask for something no test covers? It replies `SOUND` or `GAPS:` with fixes. `GAPS` sends the job back to the author once; the checks must pass again, then the breaker looks again. A second `GAPS`, or a gap in a file the author does not own (usually a test written by an earlier job), goes to needs-orchestrator with the breaker's notes: write a fix-up job for the test. It is proportionate: at most 3 gaps, and only where wrong player-visible or brief-required behaviour could pass (caching, counters, performance and test tidiness are not gaps unless they are the brief's main point); its second look gets its first notes and checks those, instead of re-auditing. An unreachable or unclear breaker never blocks a merge (the job's note says so). A review or breaker reply cut off at the model's output limit is asked again, never read as a verdict. It runs on OpenRouter, so it is never "busy" and can check several jobs at once. It is not in the default crew: bring it in with `--workers tomato,msi,cloud,breaker`. Its runs are in `crew/runs/<m>/<job>/<worker>-<time>/break-N/`.
**Status `waiting-review`:** the job's work and checks are done and it is queued for a reviewer (there is usually one: the cloud). Not a hang.

**Who gets which job:** ready jobs are handed out biggest first (L, M, then S), and each job goes to the smallest free worker that may take it, so S jobs land on msi and Tomato stays free for M/L; Tomato still takes S jobs when msi is busy. No need to pin `worker` just to keep msi busy.

The dispatcher never lets a worker review its own job. The cloud reviewer is first choice, then Beelink, msi, tomato. Cloud review spend is OpenRouter credits, not Claude/Gemini limits.
Tomato pauses itself while Topher plays (`tools/launch.sh` calls `crew pause tomato`; its job is re-queued, not failed). Beelink pauses above 95 °C and resumes below 85 °C. The laptop is kept awake for the run.

## Writing a queue
One folder per milestone, one JSON file per job, run in file-name order (deps permitting): `crew/queue/<milestone>/NN-<id>.json`.

```json
{
  "id": "fact-sheet",
  "title": "Fill FactSheet.build() from real game data",
  "size": "M",
  "worker": "any",
  "deps": ["fact-sheet-test"],
  "owns": ["game/scripts/npc/fact_sheet.gd"],
  "context": ["tests/test_fact_sheet_full.gd", "game/scripts/journal.gd", "PROGRESS.md#B4"],
  "brief": "Make every assertion in tests/test_fact_sheet_full.gd pass by reading Journal, TrophyLog and Shop data. No hard-coded answers.",
  "checks": ["godot --headless --path . -s tests/run_tests.gd 2>&1 | tail -3 | grep -q ' 0 failed'"],
  "review": true,
  "max_attempts": 3
}
```

Rules:
- **Every job has a check that fails if the work is skipped.** A check that passes on an untouched repo is worthless. The dispatcher also fails any job that changed nothing.
- **Tests must use the game's real call path.** The pilot's test called `FactSheet.build()` with invented question kinds; it passed, two reviewers approved, and the game (which always asks `"free"`) never showed the facts. Name the real caller in the brief.
- **Test first as its own job.** "Write the failing test" (S) comes before "make it pass" (M/L), so the author of the code cannot bend the test. The test file belongs to the first job only.
- **`owns` is the whole permission.** Changing any other file fails the job. Agents ask for outside changes with `NEEDS:` lines, and the job is then `blocked` for you to sort out. Godot `.uid` files for owned scripts are allowed automatically.
- **Import settings come from the main checkout:** `*.import` files are gitignored, so before a job the dispatcher copies them from `~/Games/vibes/tenkara-morning` into the worker's folder (and re-imports if they changed). Change an asset's import settings in the main checkout, not in a crew folder. Checks no longer need the old `test_ambience_loops` exception.
- **Stopping a run:** Ctrl-C, a plain `kill` (SIGTERM) or closing the terminal all stop every Pi and put unfinished jobs back in the queue. Only `kill -9` skips that; then the next run re-queues whatever was left mid-flight (orphaned Pi processes may need stopping by hand: `pgrep -af 'pi -p --mode json'`).
- **Adding jobs mid-run works:** the dispatcher re-reads the queue folder every poll (2 s), so a job file you add (or a still-queued job you edit) during a run is picked up and handed to an idle worker. Jobs already started keep their brief.
- **Godot has a time limit for agents:** when Pi runs, `godot` is a wrapper (`tools/crewlib/pi-agent/bin/godot`) that stops it after 10 min for authors and **4 min for reviewers and the breaker** (Topher 2026-12-10: a reviewer's probe that never quit held the only reviewer for 10 min) (or `GSHOT_TIMEOUT` + 1 min, whichever is longer) and says why. A probe script with an error never reaches `quit()` and would otherwise hang the job until its limit. The dispatcher's own checks don't go through it. Override with `CREW_AGENT_GODOT_TIMEOUT` (seconds).
- **Scratch space:** agents may put throwaway files (API probes) in `.crew-scratch/` in their worktree; the ownership check ignores it and it is never committed. Don't forbid probing in a brief: it is how a weak model checks an API before coding.
- **Scope unit-test checks to the job's own test files.** Test-first pairs leave a deliberately red test merged until its code job lands, so a check that demands the whole suite green (or no `SCRIPT ERROR` anywhere) fails innocent jobs running in parallel. `tests/run_tests.gd` takes `TEST_ONLY=a.gd,b.gd` and `TEST_SKIP=c.gd`; a name in `TEST_ONLY` that does not exist fails the run.
  - Test job: `TEST_ONLY=test_x.gd godot --headless --path . -s tests/run_tests.gd` must FAIL on `test_x.gd` (and not with "could not load").
  - Code job: the same `TEST_ONLY=test_x.gd` run must pass with no `SCRIPT ERROR`; then the whole suite with `TEST_SKIP=` the other pairs' still-red test files must show no `FAIL`.
  - The milestone's last job (or the end-of-milestone pass) runs the whole suite with no filter.
  - A milestone integration branch is cut from main when it starts: merge main into it to get later runner or tool changes.
- **A check that writes files makes those files part of the job.** Example: `build_truth_suite.gd` regenerates `tests/npc/truth_suite.json`; list it in `owns` or the job fails its ownership check.
- **Size for the weakest worker allowed to take it.** S: one file, under ~150 lines changed, 20 min. M: a few files, 45 min. L: tomato only, 90 min. If in doubt, split.
- **Briefs are short; context is pointers.** Name the files and PROGRESS.md/PLAN.md sections to read; do not paste them. Qwen4 reads files itself.
- **Checks commands:** unit tests `godot --headless --path . -s tests/run_tests.gd`; visual or flow scenarios `tools/crew-check gshot tests/scenarios/<x>.json --fast --expect key:value`; bot runs `tools/crew-check autoplay campaign --seed 1 --expect finished:true --expect catches:>=10`. Agents run checks too, so keep them under a few minutes.
- **Looks and feel are Topher's.** The crew cannot see. Jobs that change how something looks end in a gshot check that saves frames; you or Topher look at the frames.
- `crew/queue/` is committed; `crew/state/` and `crew/runs/` are not.

## Running
```bash
tools/crew list                               # milestones and counts
tools/crew up                                 # optional: check all three models answer
tools/crew run m3-foo --who claude            # attended run (Ctrl-C safe; lock released)
tools/crew run m3-foo --who gemini --overnight  # unattended: 10 h deadline, models it started are stopped after
tools/crew status m3-foo                      # one line per job
tools/crew report m3-foo                      # crew/reports/m3-foo.md
tools/crew retry <job-id>                     # after you fixed a blocked/failed job's brief
tools/crew pause|resume tomato
```
Logs per job: `crew/runs/<milestone>/<job>/<worker>-<time>/` (prompts, Pi output, check logs, guard log, the Pi session).
Results land on branch `crew/<milestone>/integration`; each job's own commit is on `crew/<milestone>/<job-id>` with a `Crew-Job: <id>` trailer.

## End of milestone
1. `tools/crew report <milestone>` and read it all: failures, blocked jobs, NEEDS lines, review notes.
2. Spot-check a few merged diffs (`git log -p crew/<m>/integration`), especially the ones reviewers approved quickly.
3. Write fix-up jobs into the same queue (or do a tiny fix yourself if describing it costs more), then run again.
4. Run the full unit tests and a natural autoplay in `~/Games/vibes/tm-crew/_integration/` (first time: `godot --headless --path . --import`, or every texture fails to load). Open some frames.
5. Report to Topher: what was built, what failed, frames to look at. Merge `crew/<milestone>/integration` into `main` only after his "continue".

## History
The crew was built and piloted on 2026-12-09 in a separate worktree, kept for reference until the game ships: `~/Games/vibes/tm-crewtool/` (branch `crew-tool`). Its `crew/runs/m0-pilot/` holds every prompt, model output, guard block and review from the pilot; `crew/reports/m0-pilot.md` is the summary. Lessons from it are the rules above.

## Rules for orchestrators
- One orchestrator at a time. `crew run` takes the lock `crew/ORCHESTRATOR` (stale after 12 h). If it is held by someone else, stop and tell Topher.
- Do not edit files a queued or running job owns while a run is going. The crew works on its own branches, so `main` is safe, but your edits will conflict at merge time.
- Prototype yourself only when it is cheaper than describing it (a key test, a tricky interface). Otherwise queue it.
- Spend tokens on the queue and on the end review, not in the middle. Do not watch a run.
- Never weaken a check to get a job through. Rewrite the job.
- The crew follows `AGENTS.md` except where the "Crew agents" section there says otherwise.
