# Building games with Claude + local Qwen4 — research digest

Sources: "Designing and Shipping Indie Games with Claude Code, Local Qwen 4, Godot 4" (2026-12-12),
raw `../../tenkara-reference/research/2026-12-12-shipping-claude-qwen.md`,
https://docs.google.com/document/d/1sIili8_WGNbfsus8lnxcOmwt35npPjcKsSnKusxjv6k/edit ·
"AI-Orchestrated Godot Game Development" (2026-12-12, an earlier draft of the same report),
raw `../../tenkara-reference/research/2026-12-12-ai-orchestrated.md`,
https://docs.google.com/document/d/1lcWSodiBWsh43ItsKzdrzMR43lHURsgo2Km3nSkghoI/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins. Crew mechanics live in `AGENTS.md` and
`~/Projects/crew`.

## Adopted (→ backlog / spec D-number)

- Nothing new; it confirms the current setup.

## Already done

- One orchestrator + local Qwen4 workers (no simulated "AI studio" of personas).
- Living single-writer docs: `MASTER.md` / `DESIGN.md` / `AGENTS.md`, archive frozen.
- Pillars + hard non-goals list against scope creep; human writes/edits all player-facing prose.
- Tests-first, headless runner that fails on `SCRIPT ERROR`, gshot visual check, human playtest gate
  ("green tests, boring game" is an anti-goal).

## Parked (→ crew tooling)

- **Cap Qwen4 reasoning** in crew calls (llama-server `--reasoning-budget`, e.g. 5000) and trap empty
  replies; thinking off for pure data/table jobs. If a worker fails the same spec twice, escalate.
- **Keep worker context small** (task spec + 1–2 relevant doc sections + one reference script).
- **`.tscn` lint hook** before merge; always `git mv` with `.uid` sidecars.

## Rejected (why)

- A separate "LLM wiki" folder — MASTER/DESIGN/AGENTS + these digests already fill that role.

## Stale — ignore

- Blender 5.2 references (we use 5.3), GUT/GdUnit4 recommendation (we have our own runner).

## Recipes worth keeping

- Eight failure modes of LLM-built games and their safeguards (raw §5 table) — use as a review list.
