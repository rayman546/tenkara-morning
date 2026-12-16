# Local NPC models, TTS & STT — research digest

Source: "Local LLM NPCs, On-Device TTS-STT & Godot Packaging - Deep Research" (2026-12-13) ·
raw: `../../tenkara-reference/research/2026-12-13-npc-voice.md` ·
https://docs.google.com/document/d/1nyvhBJqEfXMJkLZ9tSwaIxph7E095Q_3Wb--5uYLYmc/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins.

## Adopted (→ backlog / spec D-number)

- **Keep the separate-process (sidecar) design** for `tools/npc-serve` — a GPU fault in the model must
  not take the game window down. Already how it works; recorded as a rule, not a change.

## Already done

- Separate llama-server process on `127.0.0.1:8090`, thinking off, fact-sheet grounding, "I don't know"
  rule, gauntlet + 108-case truth suite (DESIGN systems rules).

## Parked (→ backlog)

- **P6 voice input:** default candidate **Moonshine Small Streaming** (MIT, ~123 M params, ~165 ms
  chunk latency, CPU-only so it leaves the GPU alone); low-end fallback whisper.cpp `base.en-q5_1`.
  Capture via `AudioEffectCapture`, resample 48 kHz stereo → 16 kHz mono; open question: buffer drift
  under load.
- **Guard-rails — required before Steam (D9):** cap player input length (~120 chars), deterministic
  output filter (blocklist, length cap ~280 chars), keep the user text fenced in the prompt, game
  supervises the sidecar PID and survives it dying (silent llama-server abort on device-lost),
  `-np 1` to stop multi-slot KV cache eating VRAM, context ≤ 4096 on Windows (2 s TDR).
- **Hardware tiers for a public build:** dGPU → model on GPU; handheld/APU → model on CPU threads;
  budget → smaller model on CPU; "no AI" fallback → scripted fact-sheet lines + chips. → packaging.
- **TTS alternatives (Topher keeps Python Kokoro for now):** sherpa-onnx ≥ 2.0 runs Kokoro-82M with no
  espeak-ng (GPL-free); KittenTTS v0.8 nano (Apache-2.0, ~24 MB) as a tiny fallback. Compare only when
  Topher wants to. Kokoro voice-pack attribution question (kokoro-onnx issue #214) → provenance list.
- **Pronunciation:** add tenkara words (amago, kebari, iwana) to the TTS lexicon and listen.

## Rejected (why)

- **Switching to LFM3-1.7B** — Raon-1 Nano was chosen through Topher's gauntlet (20/20, 10/10
  held-out, truth suite 106/108). The dossier's temperature advice (0.3–0.5) is LFM3-specific; our
  validated setting stays 0.1.
- In-engine GDExtension model bindings — stale projects, GPL espeak bundled, crash takes the game down.

## Stale — ignore

- "Decommission kokoro-say immediately", LFM3 benchmarks/licence, Steam Deck as current target.

## Recipes worth keeping

- Four-layer prompt defence (scoped fact slice, in-character "I only know…" framing, delimited player
  text, deterministic post-filter) — raw §3.3; our prompt already covers the first three.
