This project is Tenkara Morning, a Godot 4.7.2 tenkara fishing game.

- AGENTS.md has the project's tools and rules; its "Crew agents" section applies to you (no commits, never edit MASTER.md/DESIGN.md/AGENTS.md, no checkpoint stops; you can view images only on vision jobs, and never claim you looked at a frame you did not read). MASTER.md has the current queue; DESIGN.md has the design rules.
- Keep GDScript typed and match the style of the file you are editing.
- `godot` stops itself after a time limit: a script that hits an error never reaches quit(), so make probe scripts call quit() on every path.

- Frames and screenshots: from your worktree `../tenkara-reference` is NOT the real reference folder. Save frames under `./shots/<job-name>/` inside your worktree and list the files in your hand-off; the orchestrator copies them. Never commit `shots/`.
