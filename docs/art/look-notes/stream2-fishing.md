# stream2 fishing scenario (tests/scenarios/fish_stream2.json) — frames read 2026-12

Rendered with `tools/gshot tests/scenarios/fish_stream2.json shots/m8b/fish`. Angler spawns on the gravel spit at (2.5, 0.25, 5.0), walks upstream (move_up 0.8 s) to (2.5, 0.25, 2.81), casts to the deep pool (5.0, 0.0, -0.5). One line per frame, what I SEE:

- **01_stand.png** — Angler stands on the pale gravel spit in the foreground (feet on gravel, not in water), facing the stream; a dark water band runs behind him with the pale cliff walls beyond; the white reach arc is drawn on the ground; HUD "Idle". OK.
- **02_drift.png** — "Drifting - Deep Pool". The line runs from the bent rod tip down-right to the orange fly, which sits ON the dark water surface at the water/gravel edge — not floating above it, not sunk under the terrain. The drag gauge on the right shows the green tip band. OK for fly/line contact.
- **03_rise.png** — "Rising - Deep Pool", "Rise! Strike!" toast and "SPACE strike!" prompt. The white rise ring with its ripple sits on the water surface right of the angler, exactly where the fly is; the line reaches it. Ring is on the water, not on gravel or in the air. OK.
- **04_fight.png** — "Fighting - Deep Pool". Rod bent, Line Tension (green) and Fish Stamina (red) panel up, the line curves down-right onto the water; the hooked fish itself is not visible in this frame (fight just started, tension low). No visible defect.

Not mine to fix (later look pass, noted only):
- The lower pool water renders almost black here: no blue/teal tint visible at this light angle (the area json water color [0.22, 0.48, 0.62] is not showing on the surface).
- The cliff walls behind read very bright/near-white and slightly blown out against the warm fog.
- Strong tilt-shift blur swallows the far bank; the deep pool surface has almost no texture/sparkle at this camera angle.