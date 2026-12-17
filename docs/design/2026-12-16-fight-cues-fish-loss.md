# 3b. Fight cues + fish loss (2026-12-16, Topher's calls in)

Builds on 3a rod/line v2 (`docs/design/2026-12-16-rod-line-v2.md`). Research:
`research/fight-cues-rod-line.md`, `research/fishing-feel.md`. DESIGN (D7) wins on conflict.

## Today

- `fight.gd`: lateral 1D fight. `rod_angle` −1…1 is **side steering** (opposition = −rod_angle × run_dir);
  `tension`, `stamina`, surges, `over_tension_time` → `snapped` after 0.55 s (reasons over_tier /
  surge / overload), `line_out` past 4.5 m → lost. No rod height in a fight.
- Strike: early/late → miss (`escaped("late")`); a hooked fish is hooked equally well whatever the timing.
- Audio: one-shots only (splash, line_snap). No rumble. Debug fight bars on the HUD.

## Cues (shape + sound + rumble, never colour alone)

1. **Rod (3a)** carries the main read: straight / arc / deep bend + tremor.
2. **Tension audio:** two looping layers (low line hum, high taut creak) crossfaded and pitched by
   tension through baked curves (pitch 0.75→1.85, −40→−8 dB). A short warning creak while
   `over_tension_time` accrues. Placeholder loops synthesized with `tools/sfx-synth.py` (audio rule: no
   shipped AI audio; real foley later).
3. **Rumble (gamepad):** weak motor = head-shakes in the sweet spot, strong motor above 0.75, pulse while
   over-tension accrues; stop on every fight exit and on pause.
4. **Water:** spray at the line entry above 0.75; a boil/flash on surges.
5. **HUD:** the debug bars go; an **optional minimal tension arc** stays for accessibility.

## Fish loss (fly + line kept unless the tippet breaks)

- **Hook slip (barbless):** slack too long — tension < 0.12 for ~1.4 s → `hook_slipped`; the fish bolts
  for cover and that lane is spooked 60–120 s. Fly kept.
- **Rod–line zone:** see question B.
- **Weak hookset:** a strike near the edge of the window hooks "lightly" → the slip timer is shorter
  (~0.8 s) for that fight. Good timing = normal.
- **Snap** stays for sustained redline (unchanged maths), the only loss that costs tippet/fly.

## Topher 2026-12-16 (after playing 3a)

- **A:** the minimal tension arc is **ON by default** (setting: Arc / Full bars / Off).
- **B:** rod–line zone **not now** (dropped from 3b). Instead: **when the fish runs, the rod must bend toward
  it** ("it didn't look like the pole bent a lot towards the fish").
- **C:** a hook slip spooks the lane; 60–120 s is fine for now.
- **D:** early game stays relaxed: tier-scaled loss timers.

## Build spec

### Fish loss (logic; `fight.gd`, `fishing.gd`, `data/tuning.json`)
- `fight_slip_tension` 0.12, `fight_slip_s` by tier `[2.6, 2.0, 1.4, 1.2, 1.0]` (tier 1–5). Slack below the
  threshold accrues `slack_time`; above it decays at 2× rate. Over the limit → `outcome = "slipped"`,
  `fail_reason = "slack"` (weak hookset: `"weak_hookset"`).
- No slip in the first 0.8 s after the hookset (grace).
- **Weak hookset:** a strike in the outer 25 % of the bite window (either edge) hooks weakly →
  that fight's slip limit × 0.6. `fight.weak_hook: bool`.
- **Tier-scaled overload:** `snap_sustain_s` by tier `[0.95, 0.75, 0.55, 0.55, 0.55]` (today's 0.55 from tier 3 up).
  Snap maths otherwise unchanged.
- Fishing: `escaped("slipped")`; message "The hook pulled free — keep the line tight." (weak:
  "Light hookset — it shook loose."); fly and tippet kept; the hooked lane spooked for `slip_spook_s` 90 s
  (60–120 band, data) through the existing lane spook (`cast.spook_multiplier`).

### Cues (presentation; new `game/scripts/fishing/fight_cues.gd` + `data/fight_cues.json`)
- Pure mapping funcs (tested): `audio_for(tension) -> {hum_pitch, hum_db, creak_pitch, creak_db}`
  (pitch 0.75→1.85 clamped ≥ 0.05; hum −40→−14 dB, creak silent < 0.5 then −30→−8 dB), and
  `rumble_for(tension, over_time, surging) -> Vector2(weak, strong)` (weak 0.10–0.35 in 0.3–0.75; strong
  0.40–0.85 above 0.75; pulse while over-tension accrues; while surging, strong motor +0.15 (clamped 1.0) at tension ≥ 0.3).
- A node that owns two looping `AudioStreamPlayer`s (`line_hum.wav`, `line_creak.wav`), smoothed (no
  steps), started on `hooked`, stopped on every exit (landed/escaped/state change/pause), and calls
  `Input.start_joy_vibration` only when `Input.get_connected_joypads()` is non-empty; **always**
  `Input.stop_joy_vibration` on exit and on pause.
- **Rod bends toward the running fish** (area_base): in FIGHTING the rod's lateral bend follows the line's
  pull: `pull_side` = camera-right × clamp((fish lateral offset from the rod) / 2 m, −1, 1) × load ×
  `rod.pull_gain` (data, ~0.9), added to steering side pressure. A fish running hard left at load 0.6 must
  visibly bend the tip left.
- **HUD:** new minimal **tension arc** next to the angler (shape + colour: arc length = tension, a notch at
  the redline, pulses red while over-tension accrues; a thin second arc for line out). Default **Arc**;
  pause-menu setting "Fight Gauge: Arc / Full / Off" (Full = today's bars). Surge banner stays.
- Placeholder loops from `tools/sfx-synth.py` (seamless 2 s loops): `line_hum.wav` (low tonal hum
  ~110 Hz + noise), `line_creak.wav` (taut creak/squeal ~900 Hz band noise with slow wobble).

## Topher's play (2026-12-16 night) → round 2

"I let the line go slack and still caught the fish … the rod still doesn't give enough visual cue. Couldn't
hear the audio cues. Arc is good though."

1. **Slack is unreachable (bug).** `fight.gd` target load = `0.50·clamp(opposition,0,1) + 0.16` → floor 0.16 >
   slip threshold 0.12; the tests set tension directly. **New rule (Claude, default; Topher may change):
   following the fish gives slack.** Opposition < 0 (rod pointed the same way the fish runs) lowers the
   load: `base = 0.16·(1 + opposition)` for opposition in [−1, 0) (full follow → 0). Centred stays 0.16.
   Tier-scaled slip timers then decide when the hook pulls free. Tests must drive slack through
   `step(dt, rod_input)` only, never by setting tension.
2. **Audio inaudible.** Loops are forced with `loop_end = 0` (may be a zero-length loop) and the levels are far
   under the ambience (hum −40 dB at rest; creak silent < 0.5). Fix the loop region to the full sample count,
   and set levels relative to the ambience (`Sfx` AMB_DB): hum ≥ ambience − 4 dB from tension 0.2, rising to
   ambience + 6 dB at 1.0; creak audible from 0.35. Verify by rendering: record the master bus with
   `AudioEffectRecord` for 1 s of fight at tension 0.3 and 0.9, and report the RMS of each layer vs ambience.
3. **Rod cue too weak at game distance.** Target in **screen pixels at the default gameplay camera**
   (1600×900): the drawn tip moves ≥ 70 px between load 0.2 and 0.9, and ≥ 40 px toward a fish 2 m to the
   side at load 0.6. Options the crew may combine: more bend in the top half, the tip dipping toward the water
   under load, a thicker rod, stronger overload tremor (visible ≥ 3 px). Keep the arc unchanged.
