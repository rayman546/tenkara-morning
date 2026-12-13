# HANDOFF: how any LLM picks up Tenkara Morning

## Roles
- **Topher** (human): approves every checkpoint. Says "continue" or gives corrections. Judges how things LOOK; the builder cannot.
- **Orchestrator (Neon)**: splits PLAN.md Part B into tasks, dispatches them, collects results, enforces the rules below, and reports to Topher at checkpoints. It does not edit code itself unless acting as the builder.
- **Builder** (Gemini in Antigravity, or any model): does one task at a time, following AGENTS.md.
- **Claude** (when present): owns `tools/`, DESIGN.md, PLAN.md and the main angler art. If a tool is missing or broken the builder writes it under "Tool requests" in PROGRESS.md and stops that task.

- **The crew** (local Qwen4 on Tomato, msilaptop, Beelink via `tools/crew`): builds the meat and bones from a job queue. If you are asked to orchestrate the local crew, read `CREW.md`.

- **Sprite animation** (`~/Projects/sprite-kit`, added 2026-12-13): fish swim/hooked animations are made by the same local crew in that repo. Queue them with `tools/new-fish-batch`; see "Animated sprites" in `AGENTS.md`. 3D models still come from Claude via Colab/TRELLIS.

Long-term backlog and open decisions: `ROADMAP.md` (tick boxes only, do not add/remove items).

## State on 2026-12-09
Fishing rework R1, R2, R2.1, R2.2 and art passes ART-1..3 are done (see the end of `PROGRESS.md`). The local crew is live (`CREW.md`); its pilot milestone m0-pilot is merged. Next on the fishing plan: R3 (`FISHING-REWORK.md` section 9).

## State on 2026-12-08 (historical)
Done and committed: toolchain (gshot screenshots, kokoro-say TTS, npc-serve + Raon-1 Nano NPC model, sprite-check, npc-sprite character builder), the real angler (8 animations, 3 views) at `game/assets/characters/angler/`, `CharacterSprite` node, look-dev scene `game/scenes/angler_preview.tscn` (shots in `shots/angler/`). NOT started: PLAN.md Part B (game code). Start at **Task B1, Checkpoint 1**.

## Rules that survive any model (do not relax)
1. One task at a time; tests first (`godot --headless --path . -s tests/run_tests.gd`), then implement, then a `tools/gshot` scenario.
2. See the game ONLY via `tools/gshot`, one run at a time (it takes ~100 s). Open EVERY screenshot and write one line per frame saying what you actually see. Not seen = UNVERIFIED. Never say "verified" for something only read.
3. Per item label: TESTED / CHANGED / NOT A BUG, log in PROGRESS.md (What changed / What I ran / Label per item / Could not verify).
4. Do not edit `tools/`, DESIGN.md, PLAN.md, AGENTS.md. Do not hand-edit character PNGs: change `data/characters/<name>.json` and run `tools/npc-sprite build`.
5. After adding a script with `class_name`, run `godot --headless --path . --import` before gshot (see tools/GODOT-NOTES.md).
6. The GPU (RX 6700 XT, 12 GB) is shared with local models. Cloud builders do not need it, but the NPC model does at runtime; never run image generation or model swaps during a milestone test. Image generation only via `~/imagegen/make_image.py`, only when Topher or the plan says.
7. Commit AND push after each task (`git add <your files>; git commit; git push`; remote `origin` = private GitHub repo rayman546/tenkara-morning, branch `main`, auth already set up via gh). Stage only files you changed, never rewrite history or force-push, never touch files outside the project folder. If a push is rejected, `git pull --rebase` and retry; on a conflict, stop and tell Topher.
8. STOP at each checkpoint, report, and wait for Topher's "continue". Do not start the next milestone on your own.
9. Ask rather than invent when design is unclear; DESIGN.md wins over PLAN.md wins over your own ideas.

## Starting a session (any agent)
`cd ~/Games/vibes/tenkara-morning && git log --oneline | head` then read GEMINI.md/AGENTS.md, DESIGN.md, PLAN.md, and the last section of PROGRESS.md. Run `git status` first; if the tree is dirty, ask whose changes those are.
