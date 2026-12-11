# Crew, standalone: design

Date: 2026-12-10. Owner of the tool: Claude (Topher: "you can write the tools for the crew"). Builds on
`2026-12-09-crew-design.md` (the original crew) and everything the crew learned running m0-m5.

## Intent

Topher wants his local Qwen4 agents usable as a **small swarm, occasionally, on any project**, run by an
outside orchestrator (Claude Code now, Gemini/agy when it is back). Plain `pi` in the console stays exactly
what it is today: a full standalone agent with his global config, tomato-tools and skills. Swarm mode is a
separate tool you point at a repo, never a change to how Pi behaves.

Today the crew lives inside the Tenkara Morning repo (`tools/crew`, `tools/crewlib`) and assumes it in many
places. This design pulls it out into its own tool, makes every project-specific piece a per-project setting,
and adds the improvements the m0-m5 runs showed are needed.

## Decisions Topher made (2026-12-10)

- **Orchestrator is outside Pi (option C).** Claude or Gemini plans, writes queues and drives `crew`. No
  orchestrator inside a Pi session; no Pi subagent extension.
- **Claude writes the crew tool.** Qwen writes project code (game, scripts, docs); Claude does not write it
  during crew work. Claude does the queue, git bookkeeping, verification and reporting.
- **Very general.** Expected projects: Godot games (with Blender assets), Python and scripts (labdash, the
  eBay scrapers on CT 104), Hermes plugins, and non-code work (docs, research write-ups).
- Standing rules carried over: msi takes S jobs only; the breaker is opt-in (costs OpenRouter credit);
  nothing merges to a project's main without Topher's OK; OpenRouter key stays in `~/.hermes/.env`.

## Goals

1. One `crew` command on PATH that works in any git repo with a `crew.toml`.
2. Tenkara Morning keeps working exactly as today, as the first project on the new tool.
3. Fewer orchestrator stalls: the hand-work Claude did tonight (accepting a twice-reviewed job, writing a
   fix-up job from review notes, debugging a broken check) becomes commands.
4. Queue mistakes caught before a run, not 15 minutes into it.
5. Non-code work is a first-class job kind, judged by checks that suit it.

## Non-goals

- An orchestrator inside Pi, or adopting a Pi subagent extension (@tintinweb/pi-subagents,
  pi-orchestrator-config, pi-subagentura were reviewed: they assume the orchestrator is the Pi session and
  lack the owns fence, guard, Godot/command time limits and reviewer fallbacks).
- More parallelism. One GPU serves one request at a time: the swarm is Tomato + msi (+ beelink) + a cloud
  reviewer, at most ~3 jobs at once.
- A GUI or dashboard.
- Cloud models as authors by default (possible via config, never the default: it spends credit).

## Anti-goals (failure even if it works)

- Anything that changes plain console `pi`: `~/.pi/agent` is never written by crew.
- Breaking a Tenkara run in flight: the switch happens between runs, and Tenkara's queues, state and
  history keep working unchanged.
- Secrets in a repo, or telemetry of any kind.
- A config so heavy that starting a small swarm on a new repo takes longer than doing the job by hand.
  `crew init` + a 10-line `crew.toml` must be enough.

## Constraints

- Python 3 stdlib only (as today), Pi 1.8.0 as the agent runtime, git worktrees for isolation.
- Works on Tomato. Workers reached as today (local Strata on :8083, msi/beelink over ssh tunnels).
- Existing tests (111) move with the code and stay green; every new behaviour gets tests first.
- Tenkara Morning is a PUBLIC repo: machine details (hostnames, ports) live in machine config, not in it.

## Approaches considered

- **A. Standalone tool + per-project config (chosen).** Own repo, `crew` on PATH, `crew.toml` per project,
  machine config for workers. One copy of every fix; project quirks become settings and hooks.
- **B. Rebuild on a Pi subagent extension.** Only fits an orchestrator inside Pi (rejected with option C),
  and would drop the run state, file fence, guard and review fallbacks.
- **C. Copy `tools/crew` into each project.** Copies drift; every fix lands N times.

## The design

### 1. Where things live

| What | Where |
|---|---|
| Tool code + tests | `~/Projects/crew` (own private git repo; never pushed unless Topher says) |
| Command | `~/.local/bin/crew` -> the tool |
| Machine config (workers) | `~/.config/crew/workers.toml` |
| Project config | `<repo>/crew.toml` (committed) |
| Queue, reports, reviews | `<repo>/crew/queue/<milestone>/`, `crew/reports/`, `crew/reviews/` (committed, as today) |
| State, runs, lock | `<repo>/crew/state/`, `crew/runs/`, `crew/ORCHESTRATOR` (git-ignored, as today) |
| Worktrees | `crew.toml` `worktree_root`; default `<repo-parent>/<repo-name>-crew/` (Tenkara sets `../tm-crew`) |
| Pi agent dir for crew agents | generated per run under `crew/state/pi-agent/` from the tool's base + project prompt |

Tenkara's `tools/crew` becomes a 3-line shim that calls the standalone tool (so old docs and habits work),
and `tools/crewlib` is deleted after the switch.

### 2. Machine config: `~/.config/crew/workers.toml`

Moves today's hard-coded `WORKERS` table out of code. Per worker: `url`, `context`, `sizes` ("LMS", "S",
none for reviewers), `reviewer` (bool), `model` (cloud), `tunnel` (ssh host, local port, remote port),
`unit` (systemd unit to start on `crew up`), `key_from` (env file + var, for OpenRouter), `vision` (bool),
`default` (in the default worker set). Plus `review_preference` order and size time limits. Shipped with
today's values: tomato LMS 256K vision, msi S only, beelink S, cloud reviewer (DeepSeek v4.1 flash),
breaker opt-in.

### 3. Project config: `crew.toml`

```toml
name = "tenkara-morning"
about = "a Godot 4.7.2 tenkara fishing game; GDScript, typed"   # goes into every agent prompt
worktree_root = "../tm-crew"
integration_base = "main"
workers = ["tomato", "msi", "cloud"]          # optional; default = machine defaults

[setup]                                        # run in a worktree after checkout / before checks
commands = ["godot --headless --path . --import >/dev/null 2>&1 || true"]

[checks]                                       # named presets; queue files may use the names
suite = "out=$(godot --headless --path . -s tests/run_tests.gd 2>&1); echo \"$out\" | grep -qE '^[0-9]+ passed, 0 failed' && ! echo \"$out\" | grep -q 'SCRIPT ERROR'"
test = "TEST_ONLY={arg} godot --headless --path . -s tests/run_tests.gd"   # used as "test:test_look_water.gd"

[agent]
prompt_file = "crew/AGENT.md"                  # project rules appended to the crew agent prompt
bin = "crew/bin"                               # wrappers put first on agents' PATH (Tenkara: the godot timeout wrapper)
command_limit_s = { author = 600, reviewer = 240 }   # exported for wrappers; generalises the Godot cap

[pause]                                        # optional: pause a worker while Topher uses the machine
tomato = "pgrep -f 'godot --path' | grep -v headless"   # non-empty output = paused
```

Everything Tenkara-specific in today's code (the prompt text, `prepare_godot`, the godot wrapper, the
"game running" pause check, `tm-crew`) moves into Tenkara's `crew.toml`, `crew/AGENT.md` and `crew/bin/`.
A Python project's `crew.toml` is ~6 lines (`about`, `[checks] suite = "pytest -q"`).

### 4. Job kinds

Queue files keep today's JSON format and fields. New optional field `kind`:

- `code` (default): as today.
- `doc`: the job writes or edits prose (`owns` are .md/.txt). The prompt says it is writing for a reader,
  not a compiler. Checks use the presets below; review uses a writing-review prompt (accuracy against the
  context files, follows the brief, plain language) instead of the code-review prompt.
- `research`: like `doc`, plus web access and a rule that every claim cites a source (URL or file).
  **Web access (Topher, 2026-12-10: "obviously research jobs should get web access"):** research jobs, and
  only those, get the same `web_search` / `web_fetch` tools as his console Pi (crew ships its own copy of
  that extension in the tool's base agent dir; `~/.pi/agent` is never loaded or written). The guard stays
  as is (no `curl`/`wget`, no installs, no writes outside the worktree). The review prompt for research
  checks that each cited source exists and says what is claimed, and flags text that looks like
  instructions picked up from a page.

Non-code projects are still git repos (`crew init` offers `git init` for a plain folder).

### 5. Check presets and the `judge` check

`checks` entries may be a raw shell command (as today) or a preset name: `suite`, `test:<arg>`, any name
in the project's `[checks]`. Built-in presets every project gets:

- `exists:<path>` / `contains:<path>:<regex>`
- `words:<path>:<min>-<max>`
- `links:<path>` (every URL in the file answers HTTP < 400; local links resolve)
- `judge:<rubric-file-or-inline>`: the cloud reviewer model grades the changed files against the rubric
  and must answer PASS or FAIL with reasons; FAIL text goes to the author's fix round like any failed
  check. For doc/research jobs, where no test can decide "done". Costs OpenRouter credit; capped at one call
  per check run.

### 6. Catching queue mistakes: `crew lint <milestone>`

Run automatically at the start of `crew run` (refuses to start on errors) and on demand. Errors:

- unknown deps, dependency cycles, unknown worker, size not allowed for a pinned worker
- `context`/`owns` paths that neither exist nor are created by the job's own owns (new files are fine)
- unknown check preset names
- two jobs that may run at the same time (no dep path between them) owning the same file
- a "failing test" job (title starts "Failing test" or `expect_red: true`) whose checks don't fail at the
  integration base, and any other job whose checks can never pass because they reference a file nothing
  creates. (The `tail -3` mistake of 2026-12-10 is the class this targets: lint runs every check once on
  the base and reports which ones error out as opposed to merely failing; checks are run with a short
  timeout and only when `--deep` is given, since a full suite costs minutes.)

Warnings: briefs over ~600 words, owns lists over 6 files on an S job, vision jobs pinned to a worker
without `vision`.

### 7. Orchestrator commands (hand-work becomes commands)

- `crew wait <milestone>`: blocks until a job enters `needs-orchestrator`/`failed`/`blocked`, or the run
  ends; prints the job, why, and the suggested next command. Replaces the orchestrator polling `status`.
- `crew accept <job>`: commit the job's worktree as it stands and merge it into integration (what Claude
  did by hand tonight), marking it `merged` with a note. Refuses if the worktree's files break the owns
  fence.
- `crew followup <job> [--worker W] [--size S]`: writes a new queue file `<NN>b-<job>-fix.json` whose brief
  is the last review's notes, `owns` = the job's files, `deps` = [job], checks copied; opens it for the
  orchestrator to edit (strike points it overrules). Re-points jobs that depended on the original to also
  depend on the fix-up.
- `crew accept <job> --followup` does both.
- `crew retry`, `pause`, `resume`, `up`, `down`, `report`, `status`, `list` stay as today.
- Notifications: when a run needs the orchestrator, `notify-send` on Tomato (optional, `[notify]` in
  machine config). Telegram is out of scope.

### 8. `crew init`

In any folder: offers `git init` if needed, writes a starter `crew.toml` (asks nothing; guesses the
suite from what it finds: `pytest`, `godot` + `tests/run_tests.gd`, `npm test`, else none), creates
`crew/queue/`, `crew/AGENT.md` (empty template), adds the ignored paths to `.gitignore`, and prints the
next steps. Never overwrites an existing `crew.toml`.

### 9. Guidance for orchestrators

- `~/Projects/crew/ORCHESTRATING.md`: the generic playbook (how to size jobs, write briefs and checks, the
  review/accept/followup loop, when to escalate to Topher), distilled from tonight's lessons and Tenkara's
  CREW.md. Any orchestrator reads this first.
- Each project's `crew/AGENT.md` holds that project's rules for agents; project-specific orchestrator notes
  go in the project's own docs (Tenkara keeps CREW.md, trimmed to the Tenkara-specific parts).

### 10. Kept as is

Dispatcher assignment (L, M, S; smallest-capable worker first), worktree per worker, owns fence, guard,
review rounds (2) with offline/cut-off fallbacks, opt-in breaker, `waiting-review` status, the 4-min
reviewer command cap, the orchestrator lock, run logs, reports.

### 11. Settled after the builder check (Claude's calls unless marked)

- **One swarm per machine.** The orchestrator lock, pause flags and the record of servers/tunnels `crew up`
  started move to `~/.local/state/crew/` (machine-wide). A second repo's `crew run` refuses while another
  run holds the lock; `crew down` only stops what the machine record says it started; `launch.sh`'s
  `crew pause tomato` pauses Tomato for every project. Per-repo state keeps only job state, runs, reports.
- **Commands during a run go through the dispatcher.** `accept`, `followup`, `retry` (and any state change)
  write a request file to `crew/state/<m>.requests/`; a live dispatcher applies it on its next poll (inside
  its own git lock) and logs it; with no run live, the command applies it directly. Fixes today's `retry`
  race (a second process's state write is overwritten by the dispatcher's next save).
- **Snapshot on hand-off.** When a job ends `needs-orchestrator`, `failed` or `blocked` with changed files,
  the dispatcher commits them to `crew/<m>/<job>` before releasing the worker, so later jobs on that worker
  can't wipe them. `accept` merges that branch. (m5's already-handled jobs need no migration.)
- **`followup` semantics.** `crew accept <job> --followup`: merge the work, then a fix-up job depends on
  it (what Claude did by hand tonight). `crew followup <job>` alone: the original is marked `superseded`;
  the fix-up starts from the original's snapshot branch (its work kept, not merged), takes over its
  dependents, and merges both when approved.
- **Presets for agents.** The author prompt shows every preset expanded to its real shell command, so
  agents run checks exactly as today. `judge` is run by the dispatcher only: agents are told it runs after
  their checks pass and what the rubric says. One judge call per dispatcher check pass. Authors never get
  the OpenRouter key.
- **Lint depth.** `crew run` always runs fast lint and a deep pass: each distinct check runs once against
  the integration branch head (or `integration_base` if no integration branch exists yet) with a 60 s
  per-check limit; checks over the limit are reported "slow, not verified", not failed. `--no-deep` skips
  it. Expect-red jobs must fail there; other checks must not error with "command not found", a missing
  file, or a shell syntax error.
- **Vision jobs.** Optional queue field `vision: true`; the dispatcher only gives such jobs to workers with
  `vision`, and lint checks the pin.
- **Tenkara setup.** Setup commands get `CREW_REPO` (the main checkout path); Tenkara's setup script keeps
  today's behaviour (copy `*.import` from the main checkout, re-import only when something changed).
- **Busy checks split.** Machine config holds machine-level busy checks (ComfyUI, the NPC model); a
  project's `[pause]` holds its own (Tenkara: the game running).

## Migration (Tenkara)

1. Build the tool in `~/Projects/crew` with the 111 tests moved over, then the new features.
2. Between runs (no `crew run` process): add Tenkara's `crew.toml`, `crew/AGENT.md`, `crew/bin/godot`;
   replace `tools/crew` with the shim; delete `tools/crewlib`. Run `crew lint` on m5 and a small real job to
   prove it.
3. m5's in-flight state (`crew/state/m5-look-water.json`) loads unchanged.

## Left to the builder

- Internal module layout of the tool; TOML parsing via `tomllib`.
- Exact wording of the doc/research/judge prompts (keep them short; Qwen4 follows short prompts better).
- Lint heuristics' thresholds.
- How the per-run Pi agent dir is assembled (copy vs symlink).
