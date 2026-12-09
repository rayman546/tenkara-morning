# Crew: local Qwen4 agents build the game, a cloud model orchestrates (design)

Status: APPROVED by Topher 2026-12-09. Author: Claude (brainstorm with Topher).

## Why
Topher wants the "meat and bones" of Tenkara Morning built by his local Qwen4 models, spending as
little Claude and Gemini usage as possible; the cloud models come back for polish later. So the
expensive models do only the two things they are best at per token: **deciding what to build**
(turning a milestone into small, checkable jobs) and **judging the result** (at the end of a milestone).
Everything in between is local: building, retrying, checking, reviewing.

Either Claude (Claude Code) or Gemini (Antigravity) can sit in the orchestrator chair. Neither is the
permanent boss. The orchestrator may hand any job to any local agent.

## Goals
- Qwen4 writes the game code, tests, data and tools of a milestone; the cloud writes the job queue and
  reads one summary at the end.
- One command (`tools/crew`) that any orchestrator can drive from a shell. No model-specific setup.
- Every job is checked automatically (tests / gshot / scripts) before it counts as done.
- Agents cannot step on each other, on Gemini/Claude, or on `main`.
- Tomato's own agent gets out of the way when Topher plays or the GPU is needed.
- Runs unattended (e.g. overnight) and leaves an audit trail.

## Non-goals (for now)
- Qwen does not plan milestones (approach C, later, once B has a track record).
- No code runs on msilaptop/Beelink except their model servers (no repo clones there).
- No automatic merge into `main`.
- No changes to the other machines' configs (bind addresses, firewalls, sudo).

## Anti-goals (would be a failure even if it "works")
- The orchestrator is woken every few minutes (that is approach A, and burns the usage we're saving).
- A job "passes" because its check was empty or trivial.
- An agent edits files it was not given, deletes things, pushes, or rewrites history.
- `main` breaks, or Topher's play session is interrupted by the crew grabbing the GPU.

## Approaches considered (Topher picked B)
- **A. Rounds (the YouTube video):** orchestrator writes orders and reviews results every round. Most
  control, but the orchestrator is awake all the time (290K tokens over 26 rounds in the video).
- **B. Queue + dumb dispatcher (CHOSEN):** the orchestrator writes a queue of small jobs with automatic
  checks once; a plain script dispatches, checks, retries, and gets each diff reviewed by a local agent;
  the orchestrator returns at milestone end. Cheapest cloud use that still has real quality gates.
- **C. Qwen also plans:** cheapest, but Qwen's planning is the weakest link today; drift would go
  unnoticed for hours. Revisit after B.

## The crew (measured 2026-12-09)
| Worker | Model server | Reached from Tomato as | Context | Decode | Job sizes |
|---|---|---|---|---|---|
| `tomato` | Strata Qwen4 on Tomato, :8083 (strata-qwen4-256k unit) | `http://127.0.0.1:8083/v1` | 256K (use <= 128K per job) | ~55 tok/s | L, M, S |
| `msi` | Strata Qwen4 on msilaptop, :8083 (llama-qwen4 unit) | SSH tunnel `127.0.0.1:18083` | 64K | 28.5 tok/s | M, S |
| `beelink` | Strata Qwen4 on Beelink, :8087 (llama-server-qwen4 unit, normally STOPPED) | SSH tunnel `127.0.0.1:18087` | 128K | ~14 tok/s (reads ~100 tok/s) | S, and REVIEW |

Sizes: **S** = one file or data change, < ~100 lines, brief + 1-3 context files. **M** = a feature in 2-4
files, < ~300 lines. **L** = cross-cutting, needs big context or runs gshot loops. Review = read a diff +
brief and give a verdict (reading-heavy, writing-light: ideal for the slow-decode Beelink).

## How it works

### 1. Topology: the three agents' hands are on Tomato; their brains are on three machines
All three Pi agents (the part that edits files and runs commands) run on Tomato, each in its own git
worktree. Each one thinks with a different model: `tomato` with Tomato's own Qwen4 on its GPU, `msi` with
the laptop's, `beelink` with the Beelink's, over HTTP. The
msilaptop and Beelink servers only listen on 127.0.0.1 (and msilaptop's ufw blocks LAN), so
`tools/crew` opens SSH tunnels (`ssh -N -L 18083:127.0.0.1:8083 msilaptop`,
`ssh -N -L 18087:127.0.0.1:8087 toph@<beelink>`). Consequences: every agent has Godot, the tests, gshot
and one filesystem; nothing to sync; the remote machines only need their model server running.
(Pi was also installed on the Beelink in ~/.local; not needed by this design, harmless.)

### 2. Isolation
- **Worktrees:** `~/Games/vibes/tm-crew/<worker>/` (outside the project, so Godot never imports them),
  one per worker, reused between jobs.
- **Branches:** each milestone has an integration branch `crew/<milestone>` cut from `main`. Each job
  works on `crew/<milestone>/<job-id>` cut from the integration branch, and is merged back into the
  integration branch by the dispatcher when it passes. `main` is only touched by the orchestrator at
  milestone end, after Topher has seen the result (HANDOFF rule 8 stays).
- **Ownership:** each job lists the files (globs) it may change. After the agent finishes, the
  dispatcher compares `git diff --name-only` with that list; anything outside = job fails, diff dropped.
  If an agent needs a change in a file it doesn't own, it writes the request into its result
  (`NEEDS: <file>: <what>`) and the job ends `blocked`; the orchestrator handles blocks at milestone end
  (usually by adding a job).
- **Pi config:** a project-local agent dir `tools/crew/pi-agent/` (models.json with the three
  endpoints, settings, a crew system-prompt append). Topher's personal `~/.pi/agent` is not loaded as-is
  because it carries the Vivian persona (~450 words of banter every turn), 14 Omarchy/research skills,
  web_search/web_fetch (prompt-injection surface) and generate_image (would grab the GPU mid-run); on the
  64K laptop every prompt token counts, and keeping the two separate means tuning one never breaks the
  other. Useful pieces are copied in on purpose: the model endpoints, and the Blender MCP server for
  environment jobs later (per-job opt-in). Tools: read, write, edit, bash.
- **Guard extension** (`tools/crew/pi-agent/extensions/guard`): refuses bash commands that delete or
  move files (`rm`, `mv` outside the worktree, `find -delete`, `git rm`), touch git state (`git push`,
  `git reset`, `git checkout`, `git rebase`, `git commit --amend`, branch deletes), install packages, use
  sudo/ssh/systemctl, or write outside the worktree. The dispatcher, not the agent, commits.

### 3. Jobs and queues
A queue is a folder `crew/queue/<milestone>/` with one JSON file per job, written by the orchestrator:
```json
{
  "id": "m1-03-streamfield-sample",
  "title": "StreamField.sample_world() over the existing lanes",
  "size": "M",
  "worker": "any",
  "deps": ["m1-01-streamfield-test"],
  "owns": ["game/scripts/stream_field.gd", "tests/test_stream_field.gd"],
  "context": ["ENVIRONMENT.md#6", "game/scripts/area_base.gd:sample_current"],
  "brief": "Plain-English task, the acceptance criteria, and what NOT to do. Short.",
  "checks": [
    "godot --headless --path . --import",
    "godot --headless --path . -s tests/run_tests.gd",
    "tools/crew-check gshot tests/scenarios/b9_full_loop.json --expect done:true"
  ],
  "review": true,
  "max_attempts": 3
}
```
Rules the orchestrator follows when writing jobs (in CREW.md):
- Every job has at least one check that would FAIL if the job were skipped. Usually the orchestrator
  makes the first job of a feature "write the failing test" (S, cheap) and the next "make it pass".
- Checks are commands with exit codes; gshot/autoplay checks go through a small wrapper
  (`tools/crew-check`) that turns "done:true", "catches >= N", "no ERROR lines" into exit codes.
- Briefs are short and self-contained; context is pointers (file + symbol/section), not pasted text.
- Size each job for the weakest worker that may take it.
- Anything that needs Topher's eyes (how it LOOKS or FEELS) is collected for the milestone-end report,
  not judged by the crew.
- Jobs needing the NPC model (npc-serve) or ComfyUI are marked `"gpu": true`; they run only when
  Tomato's model is paused, or are left for the orchestrator's end-of-milestone run.

### 4. The dispatcher (`tools/crew`, Python, no AI)
Loop while the queue has work:
1. Pick a `ready` job (deps merged) for each free worker whose size fits; `worker` pins it if set.
2. Reset that worker's worktree to the job branch; write `crew/runs/<milestone>/<job>/brief.md`
   (crew rules + job brief + owned files + checks).
3. Run `pi -p --agent-dir tools/crew/pi-agent --provider <worker> --session <run dir>` in the worktree,
   with a wall-clock limit (S 20 min, M 45, L 90).
4. Ownership check (2). Then run the checks in the worktree.
5. Fail: feed the failing command + last ~80 lines of output back to the SAME Pi session and retry, up
   to `max_attempts`; then mark `failed` with the log.
6. Pass and `review: true`: the `beelink` worker (or another free one, never the author) gets the brief
   + diff and must answer `APPROVE` or `CHANGES: <list>`. CHANGES go back to the author once as a retry;
   a second CHANGES marks the job `needs-orchestrator` (no more loops).
7. Dispatcher commits the job (`crew(<worker>): <title>`, trailer `Crew-Job: <id>`) and merges into
   `crew/<milestone>`; a merge conflict re-queues the job on the new integration head (once).
Everything is logged under `crew/runs/` (prompt, Pi session, check output, review, timings, tokens).

Commands for the orchestrator (and Topher):
`tools/crew up` (tunnels + start/verify model servers) · `tools/crew run <milestone> [--overnight]` ·
`tools/crew status` · `tools/crew report <milestone>` · `tools/crew pause|resume [worker]` ·
`tools/crew retry <job>` · `tools/crew down`.

### 5. Sharing Tomato's GPU
- `tools/crew pause tomato` is called by `tools/launch.sh` (Topher plays) and before ComfyUI or the NPC
  model are started; `resume` after. Paused = finish the current Pi turn, take no new job.
- If the Tomato model server isn't up and nothing else holds the GPU, `crew up` starts
  `strata-qwen4-256k`; if something else holds it, the `tomato` worker just sits out.
- The Beelink's Qwen4 unit is "solo" there (stops Faye's local models); `crew up` starts it through the
  switchboard and `crew down` stops it. Faye's default provider is OpenRouter, so she keeps working.

### 6. Orchestrating (Claude or Gemini)
- `CREW.md` (new, project root) is the playbook: roles, worker table, job format, job-writing rules, the
  milestone loop, and the end-of-milestone checklist. HANDOFF.md, AGENTS.md and GEMINI.md get one line:
  "If you are asked to orchestrate, read CREW.md."
- One orchestrator at a time: `crew/ORCHESTRATOR` holds who and since; `tools/crew run` refuses if
  another orchestrator holds it (stale after 12 h).
- The milestone loop: (1) read ROADMAP/PLAN + last report; (2) write the queue (the main cloud cost);
  (3) `tools/crew run`; (4) leave; (5) come back to `tools/crew report`: a one-page summary (per job:
  status, attempts, files, check tails, review verdict) plus the gshot frames worth looking at;
  (6) fix-up jobs for failures/blocks, or rerun; (7) look at a FEW frames, write Topher the checkpoint
  report; (8) after Topher's "continue", merge `crew/<milestone>` into `main`.
- The orchestrator may prototype or write a key test itself when that is cheaper than describing it
  (Topher: fine), but the bulk of the code is the crew's.
- Gemini as builder: while a crew milestone runs, Gemini does not edit `main` files the queue owns; the
  simplest rule is that during a crew milestone Gemini is either the orchestrator or idle.

### 7. First run (pilot)
Milestone `m0-pilot`, three real but small jobs, one per worker, to measure speed, retry rate and review
quality before anything big:
- `tomato` (M): fill the thin NPC fact sheets from journal/trophy/species/shop data (ROADMAP item);
  check = unit test on FactSheet fields + truth-suite builder runs (the live truth suite needs the NPC
  model, so the orchestrator runs it at the end).
- `msi` (M): `tools/strip-batch`: turn `art/outgoing/angler/*.png` + a pose list into the input strips
  for the remaining animations (cast, hookset, fight, net, run, wade); check = a pytest on 2 fixtures.
- `beelink` (S + review): review ART-3's diff against its brief and write a bug list
  (`crew/runs/m0-pilot/art3-review.md`); then review the two jobs above.
Success = all three land without the orchestrator stepping in, and the report reads cleanly.

## Topher's decisions (2026-12-09)
- **Overnight unattended runs: yes** ("try to trust it"). So: `crew run --overnight` must be safe to leave:
  wall-clock limits per job, a whole-run deadline, temperature watch on the Beelink (pause its worker if
  Tctl > 95 C), laptop kept awake for the run (systemd-inhibit over ssh), and a morning report.
- **Faye loses her local models during runs: fine.** She stays on OpenRouter (her default). She could also
  use the Beelink's Qwen4 (`llamacpp-qwen4`), but the server answers one request at a time, so her replies
  would queue behind crew jobs; not recommended during runs.

## Left to the builder (of the crew tool)
Exact guard-extension API (Pi extension docs), wrapper names, log formats, how Pi's token counts are
captured, worktree reset mechanics, tunnel keep-alive.

## Calls Claude made (Topher can override)
- Agents run on Tomato with remote models via SSH tunnels (not on each machine).
- Integration branch per milestone; only the orchestrator merges to `main`, after Topher's OK.
- The Beelink is the default reviewer; a job is never reviewed by its own author.
- Max 3 attempts per job, one review round-trip, then it waits for the orchestrator.
- Personal Pi config (`~/.pi/agent`) is not used by the crew.
