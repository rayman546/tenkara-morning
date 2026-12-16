# Research Ingest + Living-World Canon Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Record the 2026-12-15 brainstorm decisions (D1–D10) in the live docs and file the 12 Gemini research dossiers as vetted digests linked from the backlog.

**Architecture:** Docs only. Raw dossiers go outside the public repo; one-page digests go in `research/`; `DESIGN.md` gets surgical canon edits; `MASTER.md` gets the decision log, backlog items and links; `AGENTS.md` gets one pointer line. Each task's "test" is a grep check written before the edit (fails) and re-run after (passes).

**Tech Stack:** Markdown, bash (`grep`, `git diff`), `jq` for extracting raw dossiers.

**Spec:** `docs/design/2026-12-15-research-ingest-design.md` (read it first; D-numbers below refer to it).

## Global Constraints

- Docs only: no `.gd`, `data/*.json`, tuning, art or crew queue changes.
- `DESIGN.md` has uncommitted mouse-steer A/B edits from another session: surgical `Edit`s only, never rewrite the file; `git diff DESIGN.md` must still show the mouse-steer hunk afterwards.
- Before touching `DESIGN.md`/`MASTER.md`, confirm no crew run is live: `pgrep -af 'tools/crew run|crew run'` from a script file (not inline, it matches itself) shows nothing, and `crew/queue/fish-mouse-steer/` is left untouched.
- Raw research never enters the repo; it lives in `~/Games/vibes/tenkara-reference/research/`.
- No stale names/numbers in live docs: `32 px/m`, `LFM3`, `Cedar Trading Post`, `Wren`, `Mirror Pond` (as live), `sun 9.5` fix, Windows paths.
- Research `[MY ESTIMATE]` numbers enter DESIGN only as "starting value, tune in playtest"; only brainstorm-agreed numbers are canon.
- Decisions tagged `[Topher 2026-12-15]`. Player-facing prose is not written here.
- Commit only after Topher reads the diff and says so.

## Review Focus

- Pre-existing `DESIGN.md` mouse-steer edits silently lost → Task 4 verifies the hunk survives.
- A stale research figure leaking into canon → Task 6 greps the stale list across DESIGN/MASTER/AGENTS/research digests (digests may name stale items only under their "Stale" heading).
- Conflicting canon (old Ecology/idle "default policy release" bullets left beside the new rules) → Task 4 greps that the old phrases are gone.
- A D-item recorded in neither DESIGN nor MASTER → Task 6 runs the D-item grep checklist.
- Raw dossiers accidentally copied into the repo → Task 6 checks `git status` shows no `*-raw*`/dossier files in the repo.

---

### Task 1: Raw dossiers outside the repo

**Files:**
- Create: `~/Games/vibes/tenkara-reference/research/<YYYY-MM-DD>-<slug>.md` ×12
- Create: `~/Games/vibes/tenkara-reference/research/INDEX.md`

**Interfaces:**
- Produces: the 12 file paths below, cited by every digest in Tasks 2–3.

Source text is already extracted in `/tmp/claude-1000/s/168303550535/scratchpad/research/*.md` (if the scratchpad was cleared, re-fetch with the Drive connector `read_file_content` by ID and `jq -r .fileContent`).

| Target file | Scratch file | Drive ID |
|---|---|---|
| `2026-12-08-pixel-anim-pipeline.md` | `pixel-anim-pipeline.md` | `1N3fZZlRQ--DSPh4iyOYmI-EkNzMgLDatv74xapRqbN0` |
| `2026-12-09-env-pipeline.md` | `env-pipeline.md` | `1bKvHO7rxvhKjWLz88ryjdpjHPsXmicg-pvGd6aEQG2Y` |
| `2026-12-12-ai-orchestrated.md` | `ai-orchestrated.md` | `1lcWSodiBWsh43ItsKzdrzMR43lHURsgo2Km3nSkghoI` |
| `2026-12-12-shipping-claude-qwen.md` | `shipping-claude-qwen.md` | `1sIili8_WGNbfsus8lnxcOmwt35npPjcKsSnKusxjv6k` |
| `2026-12-12-comfy-pipeline.md` | `comfy-pipeline.md` | `1eKkJFAalY8yniJuVCX_f_ZTIWiHMS-SLERSnV3zreZg` |
| `2026-12-12-terrain.md` | `terrain.md` | `1krfAj4HMb-7j5ZSB0GrdVPdCvZBKjR9hBq-gx7HsjGw` |
| `2026-12-13-audio.md` | `audio.md` | `1EeelQXmsEq-tpwub6FL-_WQeeeq_4Udwwxfmi9KzzRE` |
| `2026-12-13-npc-voice.md` | `npc.md` | `1nyvhBJqEfXMJkLZ9tSwaIxph7E095Q_3Wb--5uYLYmc` |
| `2026-12-13-fishing-feel.md` | `feel.md` | `1XTK_tH3RolOigxefa3ubMy907Tgjchpoehc3R5fTP9I` |
| `2026-12-13-hd2d-lighting.md` | `hd2d.md` | `1p2CYVuqPVYAIWLcjHC3aFMZp__1qPQWKLEj6Lc9eg4I` |
| `2026-12-13-commercial.md` | `commercial.md` | `1rGQci-QRv73EdOJ-UvWgq_Kz9pofogHgdKUiytkCwMI` |
| `2026-12-14-procedural-animation.md` | `anim.md` | `11Ry0oDuCx-lHskRjmgOklB_UOje19WyWQ2jIfYxthGw` |

- [ ] **Step 1: Check (fails):** `ls ~/Games/vibes/tenkara-reference/research/*.md | wc -l` → expect `0` (or dir missing).
- [ ] **Step 2: Copy** each scratch file to its target name (`mkdir -p` the dir first).
- [ ] **Step 3: Write `INDEX.md`:** one row per dossier — date, full Drive title, `https://docs.google.com/document/d/<ID>/edit`, local file name, digest name in the repo (from Task 2–3 table). Header line: "Raw Gemini dossiers. Background only; never canon. Repo digests in `tenkara-morning/research/`."
- [ ] **Step 4: Check (passes):** `ls ~/Games/vibes/tenkara-reference/research/*.md | wc -l` → `13`; `git -C ~/Games/vibes/tenkara-morning status --short | grep -c research` → `0` (nothing in repo yet).

---

### Task 2: Digests — game feel, animation, look

**Files:**
- Create: `research/README.md`, `research/fishing-feel.md`, `research/procedural-animation.md`, `research/hd2d-lighting.md`

**Interfaces:**
- Consumes: Task 1 file names + Drive IDs.
- Produces: digest paths `research/<name>.md` used as links in Tasks 4–5. Full digest set (Tasks 2+3): `fishing-feel`, `procedural-animation`, `hd2d-lighting`, `npc-voice`, `audio`, `commercial`, `art-pipelines`, `environment-terrain`, `process`.

**Digest template (every digest, about one page):**
```
# <Topic> — research digest
Source: <Drive title> (<date>) · raw: ../../tenkara-reference/research/<file> · <Drive link>
Read DESIGN.md first; where this disagrees, DESIGN wins.
## Adopted (→ backlog item / D-number)
## Already done
## Parked (→ backlog item)
## Rejected (why)
## Stale — ignore
## Recipes worth keeping (translated to 64 px/m, current names)
```

Content per digest (from spec D7–D10 and the dossiers):
- `fishing-feel`: Adopted — hook slip, rod–line triangle 60°–120°, weaker hookset on mistime, fly keeps drifting after a miss (D7); in-world fight cues: 3-state rod bend (0–30 / 31–75 / 76–100 % load), line-pitch audio 320–880 Hz, gamepad rumble map (D10 Next); keiryu vs honryu rod tradeoffs (D8); 10-habitat table as areas 3–10 menu; slot-limit and C&R biology as flavour for stock (D1). Rejected — "no idle" (D9), per-fish hook-shy + pool pressure (D9), co-op permit fees as a sink (no decision; list under Parked as sink idea). Stale — `FISHING-REWORK.md` R-numbering (R4–R8 there ≠ DESIGN's R4–R8), Snell's-window numbers as canon. Recipes — rod angle → drag rule, sasoi pulse/pause/pull/plunge mapping, Ishigaki downstream approach (R7 spooking).
- `procedural-animation`: Adopted Next — rod tip spring + 16–20 node substepped line (no Cosserat). Parked — SecondOrderDynamics juice class, shader fish cards + streambed shadow (J1/R7), wind shader vertex colours (seasonal art), frog/dragonfly wildlife, decal contact shadows. Rejected — Cosserat rod, raycast-IK salamanders, Kármán phase-locking, per-clump interactive foliage, post-process palette quantizer. Stale — 32 px/m numbers (double all px sizes for 64 px/m), Mirror Pond koi spine, Cedar Trading Post, Wren, Godot 4.8 classes.
- `hd2d-lighting`: Already done — m10c blowout (per-area sun ≈2.55–2.75, glow 0.65 override base `look.json`). Parked — QuadMesh lit sprites + SHADOWS_ONLY proxy (sprite lighting), DrawableTexture2D outfit compositing with zero-clear (outfits), refraction depth-reject (water polish), DOF blur ≤ 0.06, MSAA+SMAA no TAA, alpha_to_coverage off, avoid AreaLight3D/SDFGI on RDNA2, Vulkan for dev. Stale — sun 2.1 / AgX white numbers as targets.
- `README.md`: index table (digest → source date → main backlog items) + rule "digests are background; DESIGN wins; raw files live outside the repo".

- [ ] **Step 1: Check (fails):** `ls research/*.md 2>/dev/null | wc -l` → `0`.
- [ ] **Step 2: Write the four files** from the template and content above.
- [ ] **Step 3: Check (passes):** `ls research/*.md | wc -l` → `4`; `grep -L "DESIGN wins" research/*.md` → empty; `grep -n "32 px" research/*.md` hits only under "Stale".

---

### Task 3: Digests — voice, audio, commercial, pipelines, process

**Files:**
- Create: `research/npc-voice.md`, `research/audio.md`, `research/commercial.md`, `research/art-pipelines.md`, `research/environment-terrain.md`, `research/process.md`
- Modify: `research/README.md` (add rows)

**Interfaces:**
- Consumes: Task 2 template and README.

Content:
- `npc-voice`: Parked — Moonshine Small streaming as P6 default candidate; sidecar guard-rails (input cap, output filter, `-np 1`, PID supervision) → required before Steam; sherpa-onnx Kokoro parked (Topher keeps Python Kokoro); 4-tier hardware fallback as packaging note. Rejected — LFM3 switch (Raon-1 Nano chosen by gauntlet). Note: temperature advice is LFM3-specific, ignore.
- `audio`: Adopted into DESIGN now — licensing rule (CC0 / Sonniss GDC only, no BBC RemArc, no shipped AI audio; AI only for offline scratch). Parked — 6-bus layout + master limiter −1 dBTP, `area_mask = 1` on 3D players (4.7 change), AudioStreamRandomizer layering, loudness −20 to −22 LUFS, music state machine + 180–360 s quiet gaps (music is happening, D9). Rejected — GDScript AudioStreamGenerator for beds.
- `commercial`: Adopted — Steam target (D9), placeholder rule (D9), provenance list started now, export filters (`tools/ tests/ crew/ art/ docs/ *.md` out, `data/*.json` in). Parked — separate .pck on Windows, Authenticode incl. sidecars, AI weights as optional free DLC, GodotSteam pin, Auto-Cloud exclusions (chat transcripts), Live-Gen AI disclosure + overlay report hook. Stale — "92% ready" score.
- `art-pipelines` (12-08 pixel pipeline + 12-12 ComfyUI): Already done — Blender 3D→2D characters, `tools/char-build`, palette snap. Parked — Oklab master-palette lock (unified palette item), lossless PNG + flood-fill matte, Apache-2.0 model swap (FLUX.2-klein-4B, Qwen-Image-2512) for the placeholder replacement. Stale — Windows ComfyUI/Zluda notes, 64×64 npc-sprite sizes.
- `environment-terrain` (12-09 env pipeline, already archived as `docs/archive/research/GEMINI-HD2D-ENVIRONMENT.md`, + 12-12 terrain): Already done — most env decisions (absorbed into DESIGN look canon). Parked — hybrid procedural terrain + DEM for areas 3–10; Gaea EULA bans agents; DA3 license split. Rejected — world models / Gaussian splats for playable ground.
- `process` (two Claude+Qwen docs, near-duplicates): Already done — single orchestrator + local worker, living docs (MASTER/DESIGN/AGENTS), human playtest gate. Parked — reasoning budget cap for Qwen4 crew, tscn lint hook. Note: 12-12 "AI-Orchestrated" is an earlier draft of the same report.

- [ ] **Step 1: Check (fails):** `ls research/*.md | wc -l` → `4`.
- [ ] **Step 2: Write the six digests and add their README rows.**
- [ ] **Step 3: Check (passes):** `ls research/*.md | wc -l` → `10`; `grep -c "^| " research/README.md` ≥ `10` (header + 9 rows); `grep -n "LFM3" research/*.md` hits only under "Rejected"/"Stale".

---

### Task 4: DESIGN.md canon edits (surgical)

**Files:**
- Modify: `DESIGN.md` — Goals/Non-goals (~38–66), Long-term vision (~76–101), Fishing canon idle bullet (~172–175) + fight fail-rules area, Systems rules (~212–241), Art & asset conventions licensing/audio (~308–318).

**Interfaces:**
- Consumes: digest paths from Tasks 2–3; spec D1–D9 and "Claude's calls".

- [ ] **Step 1: Safety checks.** Crew idle (Global Constraints). Save `git diff DESIGN.md > /tmp/claude-1000/s/168303550535/scratchpad/design-pre.diff`; confirm it contains `fight_mouse_steer_mode`.
- [ ] **Step 2: Check (fails):** each of these greps returns nothing: `grep -n "Living world" DESIGN.md`, `grep -n "idle_stock_mul" DESIGN.md`, `grep -n "42 s per game hour" DESIGN.md`, `grep -n "Steam is the eventual target" DESIGN.md`.
- [ ] **Step 3: Edits** (`Edit` tool, one region at a time):
  - Non-goals: replace the "Not shipping to Steam…" bullet with **Steam is the eventual target** `[Topher 2026-12-15]` + placeholder rule one-liner; keep the "human-led art, Topher-edited text" clause.
  - Long-term vision: add **Music is happening** `[Topher 2026-12-15]`; weather promoted to a fishing input; late-night fishmonger unlock.
  - New `### Living world [Topher 2026-12-15]` under Systems rules with subsections Stock (D1), Drift (D2), Bite share (D3 + example schema block for season 3×4, time keys, weather map, marked "schema to finalize when built"), Clock & day (D4 incl. wake rule), Market hours (D5), Weather & seasonal art (D6), Trophy fish (own rule set, later; current window rule stays). Mark every number not agreed in the brainstorm as starting value.
  - Systems rules: rewrite **Ecology** bullet to point to Living world (remove "release adds, keep subtracts… carrying capacity" logistic text); **Seasons & time** bullet: 2 shipped, target 4, 14 days/season; **Economy** bullet: add market hours.
  - Fishing canon idle bullet: default policy **keep**; idle keeps/releases move stock at ¼ (`idle_stock_mul = 0.25`).
  - Fishing canon after "Fail rules unchanged": `**Fish-loss trials (Topher 2026-12-15, D7):**` hook slip + spook to cover (60–120 s starting value), rod–line triangle 60°–120°, weaker hookset on mistime, fly drifts on after a miss; existing rules stay until trials replace them; research link `research/fishing-feel.md`.
  - New `### Gear as stats [Topher 2026-12-15]` near Long-term vision tiers: tier raises stats; rod types carry tradeoffs (keiryu/honryu); line/tippet/fly/bait have stats; carry gear raises limits; stat list = separate design pass.
  - Art & asset conventions: licensing line → placeholder rule + "provenance list required"; add audio licensing rule (CC0/Sonniss GDC, no shipped AI audio).
- [ ] **Step 4: Check (passes):** the four Step 2 greps each hit; `grep -n "default policy release" DESIGN.md` → nothing; `grep -n "Not shipping to Steam" DESIGN.md` → nothing; `git diff DESIGN.md | grep -c fight_mouse_steer_mode` ≥ `1`.

---

### Task 5: MASTER.md + AGENTS.md updates

**Files:**
- Modify: `MASTER.md` (header date line, Current state, Candidate backlog, Open decisions, Doc map); `AGENTS.md` (doc map / read-order line).

**Interfaces:**
- Consumes: digest paths; DESIGN section names from Task 4 (`Living world`, `Gear as stats`).

- [ ] **Step 1: Check (fails):** `grep -n "2026-12-15 research ingest" MASTER.md` → nothing; `grep -n "research/" AGENTS.md` → nothing.
- [ ] **Step 2: Edits:**
  - Header: "Last updated: 2026-12-15 (research ingest + living-world decisions)".
  - Current state: bullet **2026-12-15 research ingest** — 12 dossiers digested in `research/`, decisions D1–D10 in DESIGN (Living world, fish-loss trials, gear as stats, Steam target, music), spec `docs/design/2026-12-15-research-ingest-design.md`.
  - Candidate backlog, new items (each with `research/` link): Living-world build (stock, drift, bite share, clock 42 s/h + 14-day seasons, sleep/wake, market hours, idle keep + ¼); Fish-loss trials + in-world fight cues + rod/line upgrade (**Next** candidate, one milestone); Gear stats design pass; Weather system (promoted); Seasonal art (option B + snow-cover shader + wind shader); Music; Provenance list + placeholder replacement; Late-night fishmonger; Trophy fish rule set; Species realism (later).
  - Annotate existing items per spec D10 (J1/R7 → `procedural-animation.md`; sprite lighting, outfits, look polish → `hd2d-lighting.md`; P6 → `npc-voice.md`; real SFX → `audio.md`; bundle/packaging → `commercial.md`; areas 3–10 → `fishing-feel.md` + `environment-terrain.md`; unified palette → `art-pipelines.md`). Remove the stale "Fish-on-the-line feel (Topher 2026-12-14)" backlog item (done) and change "Music? (undecided)" to "Music (decided 2026-12-15)".
  - Open decisions: remove "Music… later" music part and "Fish fight mechanics design" (superseded by built fish-feel + D7 trials); add: gear stat list; exact market close (6 vs 7 PM); season/time/weather matrix contents per species; trophy fish rule set; milestone ordering now includes the new candidates.
  - Doc map: add rows `research/` (vetted digests; DESIGN wins) and `docs/design/` (dated specs/plans).
  - AGENTS.md: one line where it lists docs to read: "`research/` = vetted research digests (background; DESIGN wins on conflict). Raw dossiers live outside the repo."
- [ ] **Step 3: Check (passes):** Step 1 greps hit; `grep -n "Music? (undecided)" MASTER.md` → nothing; `grep -c "research/" MASTER.md` ≥ `8`.

---

### Task 6: Whole-change verification and hand-off

**Files:** none modified.

- [ ] **Step 1: D-item checklist** — each grep hits in DESIGN.md or MASTER.md: `0.08 × (1 − s)²` (D1), `half-life` (D2), `weather weight` (D3), `42 s per game hour` (D4), `late-night fishmonger` (D5), `snow-cover` (D6), `hook slip` (D7), `Gear as stats` (D8), `Steam is the eventual target` (D9), `research/fishing-feel.md` (D10).
- [ ] **Step 2: Stale scan:** `grep -n "32 px\|LFM3\|Cedar Trading Post\|Wren\|sun_energy 9.5" DESIGN.md MASTER.md AGENTS.md` → no lines added by this change (compare against `git diff`).
- [ ] **Step 3: Repo hygiene:** `git status --short` lists only `DESIGN.md`, `MASTER.md`, `AGENTS.md`, `research/`, `docs/design/`, plus the pre-existing `crew/queue/fish-mouse-steer/` and `crew/reports/fish-mouse-steer.md`; no raw dossier files.
- [ ] **Step 4: Hand-off:** show Topher `git diff --stat` and the DESIGN "Living world" section; commit only on his OK:

```bash
git add research/ docs/design/ MASTER.md AGENTS.md
git add -p DESIGN.md   # stage only this change's hunks; leave the mouse-steer hunk to its owner unless Topher says include it
git commit -m "docs: ingest Gemini research digests + living-world decisions (2026-12-15)"
```
