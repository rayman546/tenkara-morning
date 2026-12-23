# Zones travel walk test — 2026-12 (crew job `zones-travel`)

Scenario `tests/scenarios/zones_travel.json`, run `GSHOT_TIMEOUT=240 tools/gshot tests/scenarios/zones_travel.json shots/zones-travel`
(exit 0, 16 `SHOT` lines, no `SCRIPT ERROR`, no gshot `WARN`/`TIMEOUT`). Real keys only (W/A/S/D + E);
teleports are evals to ~1.5–3 m from each sign, then walked. Key mapping confirmed empirically:
W = -z, S = +z, A = -x, D = +x (camera yaw 0 in every area). Sign interact radius is 2.0 m
(`area_base.gd _nearest_signpost`), so every approach walk ends 0.8–1.7 m from the post before E.

Arrival checks per arrival area: `Game.state_summary()` area id, then W-hold and S-hold position evals
(both moved ~1.1 m, y re-grounded by terrain each frame = walkable ground), then a shot.

## Trip A — town north exit <-> Cloudstep Pool (terraced_pool)

- **Worked.** Town (0, 0.3, -46.5), walked W 0.6 s to (0, 0.3, -48.5), E → `terraced_pool`, spawn
  (0, 0.55, 6.0). Probes: W → z 4.83, S → z 5.95 (moved both ways). `zt_02`: wooden footbridge over
  dark water, terraced grass/stone banks, pine forest; hint bar reads **"E travel to Cedar Town"**.
- Back: teleported (0, 0.55, 4.5), walked S to the to_town post at (0, 7.5), E → `town` at
  (0, 0.3, -46.5). Probes moved. `zt_04`: north-exit signpost with arrow board over the angler on the
  cobble road (generic hint bar — 3.5 m from post at shot time).
- `zt_01`/`zt_03`: approach views — north exit sign on the road; Cloudstep footbridge/terraces from 3 m.

## Trip B — town west exit -> stream2 west sign <-> Stairstep Falls (cascade_steps) -> back

- **Worked.** Town (-54.5, 0.3, -2.8), walked A to the west-exit post (-57.5), E → `stream2`
  (2.5, 0.25, 5.0). `zt_05`: signpost left of angler on grass, dirt road below, canopy above.
- stream2 (-18.9, 0.25, 7.0), walked D to the west post (-17.5, 1.1, 7.0), E → `cascade_steps`
  (0, 0.55, 6.2). Probes: W → (0, 0.18, 5.08) (downhill step, y re-grounded), S → back to 6.2.
  `zt_07`: three-step waterfall into a round pool, angler at the water line, post at left, stone
  revetments, dark pines. Hint bar generic (post 7.5 m away).
  - Note: this approach walked ~3.1 m in a 0.35 s D hold (~9 m/s vs the ~3.3 m/s seen in town/pond);
  first run overshot to 2.5 m from the post and E did nothing — second run landed 1.7 m and traveled.
- Back: cascade (5.5, 0.55, 6.0), walked D to the to_stream2 post (7.5, 6.0), E → `stream2`
  (-16.0, 1.1, 8.0) (its target_spawn). `zt_08`: post right of angler, falls left, pool, revetment wall.
- stream2 (7.6, 0.25, 7.4), walked D to the to_town post (10.6, 7.4), E → `town` (-35.56, 0.3, -0.9).
  Probes moved. `zt_10`: player-house porch, flower beds, cobble road; hint bar **"E enter Player House"**.
- `zt_06`: stream2 west sign with arrow board, water right, **"E travel to Stairstep Falls"** in the
  hint bar; left half of frame is flat grey (area-edge void/mist at the west bounds). `zt_09`: to_town
  post, stream behind, grey mist upper-left.

## Trip C — town east exit -> circumference_pond east sign <-> Heron Reach (reed_marsh) -> back

- **Worked.** Town (54.5, 0.3, -2.8), walked D to the east-exit post (57.5), E → `circumference_pond`
  (-0.5, 0.3, 4.73). `zt_11`: post right of angler, grass field, road below, grey void top-right corner.
- pond (10.0, 0.3, 3.0), walked D to the to_heron_reach post (13.0, 3.0), E → `reed_marsh`
  (-5.0, 0.55, 5.5). Probes: W → z 4.33, S → z 5.45. `zt_13`: dock into blue marsh pond with reed
  isles, lantern post left, dark pines. `zt_12`: pond approach view — weeping willow, pond + bridge
  left, post right.
- Back: reed_marsh (-9.5, 0.55, 6.0), walked A to the to_circumference_pond post (-12.5, 6.0),
  E → `circumference_pond` at (12.0, 0.34, 0.0) — not the area's default spawn; harmless (grounded,
  walkable) but noted. `zt_14`: post left, lantern, dock right, stone wall.
- pond (-10.0, 0.3, -0.3), walked A to the to_town post (-13.0, -0.3), E → `town` (46.0, 0.3, 0.0)
  (target_spawn). Probes moved. `zt_16`: angler on east cobble road, lamp post right; `zt_15`: pond
  to_town post, reeds, hill, lamp+chair distance.

## Observations (not fixed, per job brief)

1. 25 engine-level `ERROR: Condition "!v.is_finite()" is true.` lines during the reed_marsh →
   circumference_pond return leg (after `zt_14`, before `zt_15`). No SCRIPT ERROR; travel still
   completed. Likely a non-finite vertex/transform in reed_marsh rendering at that camera angle.
2. Grey void/mist fills frame edges where an area bounds meet open sky (`zt_06` left half, `zt_11`
   top-right) — area-edge look, pre-existing.
3. stream2 west-bank walk speed measured ~9 m/s vs ~3.3 m/s elsewhere (slope or tuning); first-run
   approach overshot the 2.0 m interact radius because of it.
4. `circumference_pond` arrival from reed_marsh lands at (12.0, 0.34, 0.0), not the area spawn
   (-0.5, 0.3, 4.73); sign has no `target_spawn`, so the leftover `Game.pending_spawn`-style position
   persisted. Walkable and fine, noted only.

Frames: `shots/zones-travel/zt_01…zt_16` (16 files), all opened.