# Look notes — house radio G3 review frames (g3-frames)

Scenario `tests/scenarios/house_radio_g3.json`, `player_house.tscn`, Clock paused at hour 9.0, angler at
`Vector3(4.5, 0.36, -2.9)` beside `ph_fly_tying_desk`. Run: `GSHOT_FAST=1 tools/gshot ... .crew-scratch/house-radio/`
(deliverable frames: `01_radio_prompt.png`, `02_radio_broadcast.png`, kept in the scratch dir; not copied
outside the worktree. `dbg.png` is an earlier debug take at 09:00 with the prompt (same state as `01_radio_prompt`);
`dbg2.png`/`dbg3.png` are earlier debug takes at 05:01/05:02. None are deliverables.)
Both deliverable frames opened and read.

## 01_radio_prompt

What the pixels show: interior of the player house; the angler stands centre-frame on the wooden plank floor
beside a sunken stone-rimmed hearth (irori) set into the floorboards, tall pottery shelves behind him, shoji
panel and a work table to the right. HUD clock reads 09:00, so the paused-hour eval took effect. A cream
context-hint bar sits bottom-centre and reads "E Listen to weather report" — fully legible at 720p. On the work/
fly-tying desk at the right (behind the small stool), there is a plain untextured brown cube — the placeholder
box — resting on the back of the desk, clear of the pale papers/runners in front of it. A close crop shows the
box's bottom edge meeting the tabletop with no gap: no visible floating and no clipping through the surface.

## 02_radio_broadcast

What the pixels show: same framing, HUD clock still 09:00; after pressing E the bottom band now carries a dark
subtitle bar with a gold border reading "Morning Weather Report — Weather today: clear this morning, overcast this
afternoon and tonight. Weather tomorrow: overcast tomorrow morning, rain tomorrow afternoon, clear tomorrow night."
The longer text wraps to two lines; it stays legible end-to-end and the bar occupies only the bottom strip of
the frame, below the angler's feet; it does not cover the player. The prompt bar from frame
01 is no longer visible (the subtitle sits in the same bottom band).

## Notes / caveats

- The synthetic `action: "interact"` press did not trigger the broadcast (verified: `Subtitles.visible` stayed
  false); the real `E` key press does trigger it, so the scenario uses `{"key": "E", "hold": 0.1}`.
- Weather text differs per run (live `Weather.forecast`), that is expected.