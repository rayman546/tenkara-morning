# Crew report: fight-cues

Run 2026-12-16T19:51:00.314 to 2026-12-17T20:33:19.817 (24h42). merged 29, blocked 1, needs-orchestrator 1, superseded 22.
Tokens (in/out) by worker: msi 768,104/244,509, tomato 3,883,690/1,482,353.

## Jobs

- **loss-tests** superseded | tomato | attempts 1 | 10m | files tests/test_fish_loss.gd
  - review: CHANGES by cloud
  ```
  superseded by loss-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/loss-tests/tomato-1797472260
- **loss-impl** superseded | tomato | attempts 1 | 13m | files data/tuning.json, game/scripts/fishing/fight.gd, game/scripts/fishing/fishing.gd
  - review: CHANGES by cloud
  ```
  superseded by loss-impl-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/loss-impl/tomato-1797473106
- **cue-sfx** superseded | msi | attempts 1 | 9m | files game/assets/audio/line_creak.wav, game/assets/audio/line_creak.wav.import, game/assets/audio/line_hum.wav, game/assets/audio/line_hum.wav.import, tools/sfx-synth.py
  - review: CHANGES by cloud
  ```
  superseded by cue-sfx-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/cue-sfx/msi-1797472260
- **cue-tests** superseded | tomato | attempts 1 | 13m | files tests/test_fight_cues.gd
  - review: CHANGES by cloud
  ```
  superseded by cue-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/cue-tests/tomato-1797474390
- **cue-impl** superseded | tomato | attempts 1 | 24m | files -
  - NEEDS: tests/test_fight_hud_bar.gd: test_struggle_track_tension_meter_assist asserts FightPanel.visible on in FIGHTING with show_tension_meter on, which contradicts tests/test_fight_cues.gd (and the spec's default-on tension arc, which hides the bars); update the assertion for the new default gauge (arc) or scope it to fight_gauge "full"
  ```
  superseded by cue-impl-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/cue-impl/tomato-1797475523
- **cue-frames** superseded | tomato | attempts 1 | 9m | files docs/art/look-notes/fight-cues.md, tests/scenarios/fight_cues.json
  - review: CHANGES by cloud
  ```
  superseded by cue-frames-fix
  ```
  - frames: /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues/01_fight_sweetspot.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues/02_fight_overtension.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues/03_fight_run_left.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues/04_fight_run_right.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues/05_fight_hook_slip.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/cue-frames/tomato-1797477196
- **loss-tests-fix** merged | tomato | attempts 1 | 1m | review APPROVE | tests/test_fish_loss.gd
- **cue-sfx-fix** merged | msi | attempts 2 | 7m | review APPROVE | tools/sfx-synth.py
- **loss-impl-fix** merged | tomato | attempts 1 | 6m | review APPROVE | data/tuning.json, game/scripts/fishing/cast.gd, game/scripts/fishing/fight.gd, game/scripts/fishing/fishing.gd
- **cue-tests-fix** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_fight_cues.gd
- **cue-impl-fix** merged | tomato | attempts 1 | 2m | review APPROVE | tests/test_fight_hud_bar.gd
- **arc-place** merged | tomato | attempts 1 | 5m | review APPROVE | game/ui/fishing_hud.gd, tests/test_fight_cues.gd
- **cue-frames-fix** merged | tomato | attempts 1 | 6m | review APPROVE | docs/art/look-notes/fight-cues.md, tests/scenarios/fight_cues.json
- **arc-place-2** merged | tomato | attempts 1 | 20m | review APPROVE | game/ui/tension_arc.gd, tests/test_fight_cues.gd
- **dark-line** merged | tomato | attempts 1 | 9m | review APPROVE | docs/art/look-notes/fight-cues-dark-line.md
- **riffle-seam** superseded | tomato | attempts 1 | 15m | files game/scripts/area_base.gd, tests/test_water_seams.gd
  - review: APPROVE by cloud
  ```
  superseded by riffle-seam-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/riffle-seam/tomato-1797480617
- **riffle-seam-fix** merged | tomato | attempts 3 | 34m | review APPROVE | game/scripts/area_base.gd, tests/test_water_seams.gd
- **r2-slack-tests** superseded | tomato | attempts 1 | 7m | files tests/test_fight_slack_live.gd
  - review: CHANGES by cloud
  ```
  superseded by r2-slack-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r2-slack-tests/tomato-1797484531
- **r2-slack** superseded | tomato | attempts 1 | 8m | files -
  - NEEDS: tests/test_fight_visual_sync.gd, tests/test_r2_rhythm_cast.gd: both drive full-follow fights that now (correctly per round-2 item 1) accrue slack and slip (`pond...` expects ≥150 same-direction steps, `same_direction_runs_out_line` expects `line_out` before the weak-hookset slip); they must be updated on the test track — e.g. center/oppose the rod during the stretch — since no formula can satisfy them alongside tests/test_fight_slack_live.gd.
  ```
  superseded by r2-slack-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r2-slack/tomato-1797485374
- **r2-audio-tests** merged | msi | attempts 1 | 16m | review APPROVE | tests/test_fight_audio_live.gd
- **r2-audio** superseded | msi | attempts 2 | 34m | files data/fight_cues.json, game/scripts/fishing/fight_cues.gd
  - review: CHANGES by cloud
  ```
  superseded by r2-audio-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r2-audio/msi-1797485550
- **r2-rod-tests** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_rod_cue_px.gd
- **r2-rod** merged | tomato | attempts 1 | 4m | review APPROVE | data/rod_line.json
- **r2-frames** superseded | tomato | attempts 1 | 12m | files docs/art/look-notes/fight-cues-r2.md, tests/scenarios/fight_cues_r2.json
  - review: CHANGES by cloud
  ```
  superseded by r2-frames-fix
  ```
  - frames: /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues-r2/01_rod_low_centered.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues-r2/02_rod_mid_oppose.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues-r2/03_rod_high_oppose_surge.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues-r2/04_fight_run_left_unsteered.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues-r2/05_rod_following_run.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues-r2/06_hook_slip_message.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r2-frames/tomato-1797488120
- **notes-tests** superseded | tomato | attempts 1 | 6m | files tests/test_playtest_notes.gd
  - review: CHANGES by cloud
  ```
  superseded by notes-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/notes-tests/tomato-1797489031
- **notes-impl** superseded | tomato | attempts 1 | 18m | files game/scripts/game.gd, game/ui/dev_notes.gd, game/ui/dev_notes.gd.uid, game/ui/dev_notes.tscn, game/ui/pause_menu.gd, game/ui/pause_menu.tscn, project.godot
  - review: CHANGES by cloud
  ```
  superseded by notes-impl-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/notes-impl/tomato-1797489562
- **notes-tool** superseded | msi | attempts 1 | 13m | files tools/playtest-notes, tools/tests/fixtures/playtest-notes/2026-12-16_140512.json, tools/tests/fixtures/playtest-notes/2026-12-16_140512.png, tools/tests/fixtures/playtest-notes/2026-12-16_141003.json, tools/tests/fixtures/playtest-notes/2026-12-16_141003.png, tools/tests/test_playtest_notes_tool.py
  - review: CHANGES by cloud
  ```
  superseded by notes-tool-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/notes-tool/msi-1797488767
- **notes-frames** superseded | tomato | attempts 1 | 6m | files docs/art/look-notes/playtest-notes.md, tests/scenarios/playtest_notes.json
  - review: CHANGES by cloud
  ```
  superseded by notes-frames-fix
  ```
  - frames: /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-playtest-notes/01_plain.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-playtest-notes/02_panel_open.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-playtest-notes/03_after_close_toast.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-playtest-notes/note_2026-12-17_011418.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/notes-frames/tomato-1797491514
- **r2-slack-tests-fix** merged | tomato | attempts 1 | 6m | review APPROVE | tests/test_fight_slack_live.gd
- **r2-slack-fix** merged | tomato | attempts 1 | 7m | review APPROVE | tests/test_fight_visual_sync.gd, tests/test_r2_rhythm_cast.gd
- **r2-audio-fix** merged | msi | attempts 1 | 6m | review APPROVE | tests/test_fight_cues.gd
- **r2-frames-fix** merged | tomato | attempts 1 | 2m | review APPROVE | docs/art/look-notes/fight-cues-r2.md
- **notes-tests-fix** merged | tomato | attempts 1 | 2m | review APPROVE | tests/test_playtest_notes.gd
- **notes-tool-fix** merged | msi | attempts 1 | 15m | review APPROVE | tools/playtest-notes, tools/tests/fixtures/playtest-notes/2026-12-16_140512.json, tools/tests/fixtures/playtest-notes/2026-12-16_141003.json, tools/tests/test_playtest_notes_tool.py
- **notes-impl-fix** superseded | tomato | attempts 1 | 8m | files game/ui/dev_notes.gd
  - review: CHANGES by cloud
  ```
  superseded by notes-impl-fix-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/notes-impl-fix/tomato-1797490706
- **notes-impl-fix-fix** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_playtest_notes.gd
- **notes-frames-fix** blocked | tomato | attempts 1 | 2m | files -
  - NEEDS: branch crew/fight-cues/notes-frames-fix (base 9b3b29a): merge crew/fight-cues/integration (contains c7cf1e8 / merge 074607e "notes-polish") into the job base before re-shooting — the re-shoot and repro-camera checks need the notes-polish build (whole-thumbnail fit `EXPAND_IGNORE_SIZE`, bold pin markers, `tools/playtest-notes` reading top-level `camera_position`/`camera_yaw`); HEAD predates it and `git merge-base --is-ancestor c7cf1e8 HEAD` fails, and I may not merge/commit myself.
  ```
  agent asked for changes outside its files
  ```
  - frames: /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-playtest-notes/01_plain.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-playtest-notes/02_panel_open.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/notes-frames-fix/tomato-1797492625
- **notes-polish** merged | tomato | attempts 1 | 11m | review APPROVE | game/ui/dev_notes.gd, tests/test_playtest_notes.gd, tools/playtest-notes, tools/tests/fixtures/playtest-notes/2026-12-16_140512.json, tools/tests/fixtures/playtest-notes/2026-12-16_141003.json, tools/tests/test_playtest_notes_tool.py
- **notes-frames-2** merged | tomato | attempts 2 | 9m | review CHANGES | docs/art/look-notes/playtest-notes.md, tests/scenarios/playtest_notes.json
- **r3-rod-tests** superseded | tomato | attempts 1 | 9m | files tests/test_rod_arc_r3.gd
  - review: CHANGES by cloud
  ```
  superseded by r3-rod-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r3-rod-tests/tomato-1797548135
- **r3-night-tests** merged | msi | attempts 1 | 10m | review APPROVE | tests/test_night_pool_light.gd, tests/test_night_pool_light.gd.uid
- **r3-sleep-tests** merged | msi | attempts 1 | 31m | review APPROVE | tests/test_futon_sleep.gd
- **r3-rod** superseded | tomato | attempts 1 | 18m | files data/items.json, data/rod_line.json, game/scripts/area_base.gd, game/scripts/fishing/rod_visual.gd, tests/test_rod_line_v2.gd
  - review: CHANGES by cloud
  ```
  superseded by r3-rod-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r3-rod/tomato-1797548991
- **r3-night** merged | tomato | attempts 1 | 7m | review APPROVE | data/daylight.json, game/scripts/area_base.gd, game/scripts/world/scene_look.gd
- **r3-sleep** superseded | tomato | attempts 1 | 14m | files data/areas/player_house.json, game/scripts/area_base.gd
  - review: CHANGES by cloud
  ```
  superseded by r3-sleep-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r3-sleep/tomato-1797558131
- **r3-frames** needs-orchestrator | tomato | attempts 2 | 33m | files docs/art/look-notes/playtest-r3.md, tests/scenarios/playtest_r3.json
  - review: CHANGES by cloud
  ```
  reviewer still wants changes:
  - Section A says steer-right frames 04-06 are the "same pose" as steer-left 01-03. They are not: the rod/line tip sits visibly farther right and lower (line starts near x=437,y=515 in 01 vs x=553,y=546 in 04), so describe the actual steer-left vs steer-right rod difference and compare it explicitly to Topher's requested base-left/arc-right note.
  - The rod/line colour labels are inverted in Section A: the pixels show the short curved ProceduralRod as pale cream and the long straight FishingLine as golden-orange/tan; name each correctly.
  - Remove or soften the per-rod “5:5 softer / 7:3 straighter” claims: the three frames read visually near-identical at 1600x900 and the note itself marks this UNVERIFIED; state only what is visible.
  - Frame 07 is not “even” as written: the pixels still show a bright pale sky/haze patch behind the central trees and a brighter teal water band against the dark bank. Keep the measured bank ratios, but describe that visible contrast rather than claiming the whole frame is even.
  ```
  - frames: /home/tomato/Games/vibes/tenkara-reference/review/2026-12-17-playtest-r3/06_steerright_rod_master_t3.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-17-playtest-r3/07_night_2200_angler_start.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-17-playtest-r3/08_dawn_0530_angler_start.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-17-playtest-r3/09_futon_prompt_2000.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-17-playtest-r3/10_futon_after_wake.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-17-playtest-r3/01_steerleft_rod_bamboo_t1.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r3-frames/tomato-1797559181
- **r3-notes-dir** merged | msi | attempts 1 | 6m | review APPROVE | tools/playtest-notes, tools/tests/test_playtest_notes_tool.py
- **r3-rod-tests-fix** merged | tomato | attempts 1 | 4m | review APPROVE | tests/test_rod_arc_r3.gd
- **r3-rod-fix** superseded | tomato | attempts 1 | 30m | files data/rod_line.json, game/scripts/area_base.gd, game/scripts/fishing/rod_visual.gd, tests/test_rod_line_v2.gd
  - review: CHANGES by cloud
  ```
  superseded by r3-rod-fix-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r3-rod-fix/tomato-1797550100
- **r3-rod-fix-fix** superseded | tomato | attempts 1 | 38m | files -
  - NEEDS: tests/test_fight_cues.gd: `test_rod_bends_toward_running_fish` asserts the removed rigid side-lean behaviour (drawn tip bends ≥0.10 m camera-left for a fish at fish_x −2 at steer 0). Under the r3 spec the rod base points along the fish's own azimuth at steer 0, so h = 0 ⇒ droop-only by construction — it fails against any conforming implementation (529 passed, 1 failed with only that failure). It needs the same redefinition given to `test_rod_cue_px.gd`'s side-fish test (hold a steer so the fish is genuinely off the butt line, then assert the bend follows it), or be waived by the orchestrator.
  ```
  superseded by r3-rod-fix-fix-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r3-rod-fix-fix/tomato-1797552069
- **r3-rod-fix-fix-fix** superseded | tomato | attempts 1 | 40m | files -
  - NEEDS: game/scripts/autoplay.gd: the campaign bot buys+equips `rod_master_t3` (lines 237, 484 via `Economy.buy_item`, which equips rods) and never restores the previous `active_loadout.rod_id`, so the leak persists into every later test in the full suite and breaks `test_fight_cues.gd::test_rod_bends_toward_running_fish` (drawn rod draws at flex 0.3 where the test needs ≥0.10 m lateral tip offset — impossible at 7:3 action within my owned files). Fix: save `g.active_loadout.rod_id`/`line_id`/`tippet_id` at campaign entry and restore at exit (the bot already forces `rod_bamboo_t1` at start, so a restore matches its existing side-effect policy); alternatively restore in the driving tests `tests/test_autoplay_audit.gd` / `tests/test_b8_playable.gd`.
  ```
  superseded by r3-rod-fix-fix-fix-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fight-cues/r3-rod-fix-fix-fix/tomato-1797554546
- **r3-rod-fix-fix-fix-fix** merged | tomato | attempts 1 | 9m | review APPROVE | tests/test_autoplay_audit.gd, tests/test_b8_playable.gd
- **r3-sleep-fix** merged | tomato | attempts 1 | 2m | review APPROVE | tests/test_playtest_notes.gd

## Needs orchestrator

- notes-frames-fix: blocked
- r3-frames: needs-orchestrator
