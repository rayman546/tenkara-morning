# Commercial readiness, store AI rules & packaging — research digest

Source: "Commercial Readiness, Live-AI Storefront Rules & Godot Packaging - Deep Research" (2026-12-13) ·
raw: `../../tenkara-reference/research/2026-12-13-commercial.md` ·
https://docs.google.com/document/d/1rGQci-QRv73EdOJ-UvWgq_Kz9pofogHgdKUiytkCwMI/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins. Not legal advice; re-check rules before launch.

## Adopted (→ backlog / spec D-number)

- **Steam is the eventual target (D9).**
- **Placeholder rule (D9):** anything made with a non-commercial model — chiefly **Qwen-Image-2.1 /
  2.1-Turbo** (Qwen Research Licence), also briaai RMBG-2.0 (CC BY-NC), FLUX.2-klein-9B — is a
  placeholder to replace before release. Commercially licensed output may stay (Godot MIT, Blender
  outputs, Qwen4 Apache-2.0, FLUX.2-klein-4B, Qwen-Image-2512 Apache-2.0).
- **Provenance list, started now:** one row per shipped asset — file, tool/model, licence, date,
  human edits. Turns placeholder replacement into a lookup.

## Already done

- Separate-process NPC model (store review and crash isolation both want this).
- Export-safe sprite loading via `load()` (DESIGN gotcha 6).

## Parked (→ backlog "packaging")

- **Steam AI disclosure:** both pre-generated AI assets and **live-generated AI** (our NPCs + TTS) must
  be disclosed on the store page; live-gen needs documented guard-rails and an in-game way to report
  output. Valve reviewers actively try to break live AI input fields (an app was retired for it in
  2026) → NPC guard-rails (see `npc-voice.md`) are required.
- **AI weights as an optional free DLC** (auto-download off): ~200 MB base game, model opt-in; does
  not remove the disclosure duty.
- **Export hygiene:** exclude `tools/ tests/ crew/ art/ docs/ *.md`, include `data/*.json`, strip test
  autoloads in an `EditorExportPlugin`, atomic saves
  (`OS.set_use_file_access_save_and_swap(true)`).
- **Windows:** export the `.pck` beside the `.exe` (embedding breaks code signing); Authenticode-sign
  the exe **and** every sidecar (Smart App Control kills unsigned children); Azure Artifact Signing is
  the cheap route; Shader Baker only on a Windows GPU machine.
- **Steamworks:** GodotSteam pinned to the SDK in use; Auto-Cloud syncs saves only — exclude settings,
  shader cache and NPC chat transcripts. All inference stays on-device (privacy: nothing leaves the PC).
- **Credits:** Godot licence text via `Engine.get_license_text()`; model licence files bundled
  verbatim (some licences terminate if notices are missing).
- Google/Gemini/Nano Banana: dev-time only, never a live runtime service (API 18+ terms).

## Rejected (why)

- Nothing rejected; most of this simply waits for packaging.

## Stale — ignore

- "92 % production ready" score; LFM3 licence notes; Steam Deck "Verified" checklist as current work.

## Recipes worth keeping

- 10-point go/no-go checklist (raw §8.3) — reuse when packaging starts.
