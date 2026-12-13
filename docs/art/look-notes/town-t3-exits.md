# Town T3 exits — visual verification (m18-t3)

Scenario `tests/scenarios/town_t3_exits.json` on `res://game/scenes/town.tscn`, run with
`GSHOT_FAST=1 tools/gshot` into `shots/m18_exits/` (also `tools/crew-check gshot ... --fast
--expect area_id:town` → CREW-CHECK PASS, `area_id:town`, angler ended at 34.5, 0.3, -34.5).

Frames (all four opened and described):

- `01_exit_west_stream2.png` — angler on the west dirt road exit at (-48.6, 0.3, 0.0): grass
  bank above, cobble road band underfoot, wooden signpost post with pale board standing to his
  left. Bottom hint: **"E travel to Cedar Brook (upper)"** (open exit, travel offered).
- `02_exit_east_pond.png` — east exit at (48.6, 0.3, 0.0): same road/grass edge, signpost board
  to the angler's right. Hint: **"E travel to Mirror Pond"** (open exit).
- `03_barrier_north_closed.png` — north road end at (0.0, 0.3, -48.6): cobbled road runs to the
  map edge behind the angler, signpost just behind him, dark tree shadows across the road.
  Hint: **"Alpine Trail — not open yet (road crew clearing the pass)"** — no "E travel", no lock
  wording (Pillar 5).
- `04_barrier_ne_reserved.png` — reserved NE corner at (34.5, 0.3, -34.5): end of the NE dirt
  spur surrounded by grass, signpost post + board visible to the right. Hint:
  **"Northeast Trail — not open yet"**.

No new GLB assets: barriers are collider-only (the parked 3D barrier models stay a needs-asset);
the visible posts/boards are the existing simple `SignPost_<id>` / `SignBoard_<id>` boxes.

Golden regression check: `tools/frame-diff tests/golden/look shots/m18_golden` after fresh
gshot runs of look_golden_stream / look_golden_pond / look_golden_hub — all four frames
**FRAME-DIFF OK, mean 0.000, changed px 0** (stream idle + drift, pond idle, hub idle).

gshot printed `WARN: 1 godot process(es) still running` on each run (leftover helper process
message from the tool; exit code 0, CREW-CHECK PASS).

Known blocker outside this job's files: `tests/test_town_exits.gd` builds its barrier probes as
`Vector3(probe.x, 0.0, probe.y)` while `_inward_point` returns the horizontal offset in `.z`
(`.y` is always 0.0), so every probe lands on the z=0 line and for exit_N/exit_S the 0.9 m and
1.6 m probes collapse onto the same plaza-centre point with opposite requirements. The scene
code was verified against the same geometry directly (probe 0.9 m inward moves 0.200 m, 1.6 m
inward moves 0.000 m for all six closed exits). See the NEEDS line in the job summary.