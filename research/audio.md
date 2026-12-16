# Audio, adaptive soundscape & sound design — research digest

Source: "Tenkara Morning Audio, Adaptive Soundscapes & Sound Design - Deep Research" (2026-12-13) ·
raw: `../../tenkara-reference/research/2026-12-13-audio.md` ·
https://docs.google.com/document/d/1EeelQXmsEq-tpwub6FL-_WQeeeq_4Udwwxfmi9KzzRE/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins.

## Adopted (→ backlog / spec D-number)

- **Audio licensing rule (into DESIGN now):** shipped audio = human-made or recorded, CC0 (Freesound
  CC0, Kenney) or Sonniss GameAudioGDC bundles (royalty-free, no attribution). **No BBC Sound Effects**
  (RemArc licence is non-commercial). No CC-BY / NC stems. **No AI-generated audio or music ships**
  (avoids Steam's AI-content badge, keeps copyright); AI audio only for offline scratch ideas. Keep a
  provenance row per sound and a saved copy of the licence page on the day it was downloaded.
- **Music is happening (D9)** — the design rules below attach to it.

## Already done

- `Sfx` autoload with per-area ambience bed + one-shots (synth placeholders from `tools/sfx-synth.py`;
  Topher may swap real recordings by file name).

## Parked (→ backlog "real SFX/ambience" and "Music")

- **Bus layout:** Master, Music, Ambience, StreamWater, SFX, Voice; hard limiter on Master at
  −1 dBTP; Music ducks under Voice, Ambience ducks a little under SFX (sidechain compressors).
- **Godot 4.7 gotcha:** `AudioStreamPlayer3D.area_mask` default changed 1 → 0 (GH-107679) — set it to 1
  or reverb/area bus zones silently do nothing.
- **Layering:** split one-shots into attack/body/tail and use `AudioStreamRandomizer` (no repeats);
  river as several `AudioStreamPlayer3D`s along the water, not one point.
- **Music design:** `AudioStreamInteractive` states explore → cast/drift → fight → catch; Stardew-style
  silence: a 90–120 s piece, then 180–360 s of no music where water/birds/insects carry it; never true
  digital silence (quiet wind/room-tone floor). Small acoustic palette (nylon guitar, shakuhachi,
  woodblocks, soft keys) is a suggestion, Topher decides.
- **Comfort:** integrated loudness −20 to −22 LUFS, loudness range 6–9 LU, soft high end (gentle
  roll-off above ~9 kHz on mechanical sounds), no sudden loud transients; optional "night/portable"
  compression mode.

## Rejected (why)

- GDScript `AudioStreamGenerator` for water/wind beds — main-thread hitches crackle the audio.
- Stable Audio 3.0 for anything shipped — licence revenue cliff; AI audio not shipped anyway.

## Stale — ignore

- Unconfirmed Godot 4.7.1 16-bit ALSA truncation claim; Steam Deck calibration as a current task.

## Recipes worth keeping

- Bus/limiter/ducking diagram and 4-phase migration (raw §8.1).
