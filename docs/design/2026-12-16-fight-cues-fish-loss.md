# 3b. Fight cues + fish loss (DRAFT 2026-12-16, needs Topher's calls before queueing)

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

## Questions for Topher

A. **HUD default:** rod + sound + rumble only, with the minimal arc as an opt-in setting — or arc on by
   default and opt-out? (Claude: arc ON by default until playtests prove the rod reads alone.)
B. **Rod–line zone with our controls:** the fight has no rod-height input. Options:
   1. *Steering = zone:* pointing the rod the same way the fish runs ("pointing at the fish") for too long
      during a surge → slip/snap risk; holding full opposition too long → overload. No new input.
   2. *Add rod height in fights* (the drift already has `rod_tip_height`): low tip = pointing, high = high-
      sticking; the zone is a real 2-axis triangle. New input on mouse-Y / stick-Y.
   (Claude: option 1 for 3b, option 2 later if fights feel one-dimensional.)
C. **Spook length** after a slip: 60–120 s of that lane, or until the player moves to another lane?
D. **Fish loss for tier 1–2:** generous (long slip timer, slow over-tension) so early game stays cozy?
   (Claude: yes, tier-scaled timers.)
