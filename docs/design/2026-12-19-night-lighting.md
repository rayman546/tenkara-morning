# Night lighting & dusk spotlight cleanup (playtest 2026-12-18 `143724`)

**Problem:** In playtest screenshot `2026-12-18_143724.png` (`stream2`, `hour 19.93`, taken on `4ce1198`), two things read wrong at dusk/night:
1. Glaring warm spotlight pools sit on the near bank and around the signpost against the dark scene.
2. The angler is crushed to a near-black silhouette.

**Cause (verified on `main` `393751b`):**
- In `data/daylight.json`, `"pool_light"` lingers well past sunset: `18: 1.0`, `20.5: 0.2`, `21.0: 0.0`. At `19:55` (`19.93`), `SceneLook.pool_light_at(19.93) ≈ 0.38`, leaving `stream2`'s three warm `OmniLight3D`s (`energy 3.8 / 2.4 / 1.8`) strongly lit after dark. (`playtest-r3` only checked `22:00`, where `pool_light` had already hit `0.0`.)
- In `data/daylight.json`, night `keyframes` (`0` and `20.5`) scale `sun` energy down to `0.05..0.06` and `ambient` energy down to `0.35`. On `stream2` (base `ambient_energy: 0.22`, vs `0.52` at pond/town), night ambient collapses to **`0.077`** and moonlight to **`0.153`**, turning the `shaded = true` angler sprite nearly pitch black.
- Constraint: `tests/test_sun_path.gd` pins the exact `sun_path` keyframes (`20.75: [15, 110]`, `2.0: [35, 180]`), so **do not edit `sun_path`**.
- Constraint: `tests/test_night_pool_light.gd` requires `pool_light` at `23:00 == 0.0` and `05:30 >= 0.8`; `tests/test_living_world_look.gd` requires midnight `ambient_energy` and `sun_energy` strictly `<` midday.

**Fix (data only — `data/daylight.json`):**
1. **`pool_light`:** turn the warm dusk pools off cleanly by early evening (`19.25`), keeping dawn at `1.0`:
   ```json
   "pool_light": {
     "4.5": 0.0,
     "5.5": 1.0,
     "12": 0.2,
     "17.5": 1.0,
     "18.5": 0.35,
     "19.25": 0.0,
     "21.0": 0.0
   }
   ```
2. **Night `keyframes` (`0`, `20.5`, `20.75`, `21.5`) and dusk transition (`18`):** raise moonlight and cool ambient so the angler and banks stay clearly readable while unmistakably night (still strictly darker than midday), **while keeping `sun.energy <= 0.1` across the `20.5 -> 20.75` direction jump so `tests/test_sun_path.gd` `test_08` (no shadow whip) stays green untouched**:
   - `"0"`: `"sun": {"color": [0.68, 0.76, 0.96], "energy": 0.22}`, `"ambient": {"color": [0.58, 0.68, 0.96], "energy": 0.72}`
   - `"18"`: `"sun": {"color": [1.12, 0.72, 0.48], "energy": 0.45}`, `"ambient": {"color": [0.90, 0.80, 0.85], "energy": 0.72}`
   - `"20.5"`: `"sun": {"color": [0.68, 0.76, 0.96], "energy": 0.06}`, `"ambient": {"color": [0.58, 0.68, 0.96], "energy": 0.72}`
   - `"20.75"`: `"sun": {"color": [0.68, 0.76, 0.96], "energy": 0.06}`, `"ambient": {"color": [0.58, 0.68, 0.96], "energy": 0.72}`
   - `"21.5"`: `"sun": {"color": [0.68, 0.76, 0.96], "energy": 0.22}`, `"ambient": {"color": [0.58, 0.68, 0.96], "energy": 0.72}`
   - Leave `"5.5"` and `"12"` untouched; leave `"sun_path"` and `"window_glow"` untouched.

*(Test/frame hygiene: pin `Weather.set_override("clear")` and `Weather.set("blend", 1.0)` — restoring prior values in tests — so leaked rain/overcast weather from earlier tests cannot distort energy checks or lighting frames.)*

**Round 2 retune (2026-12-19, after opening r1 frames in `tenkara-reference/review/2026-12-19-night-lighting-r1/`):**
- Warm spotlight pools at `19:55` are **100% gone** — keep `pool_light` as set in r1.
- R1 `22:00`/`00:00` (`sun 0.22 / ambient 0.72`) lit the angler almost to late-afternoon brightness and cast a hard diagonal shadow. Retune down to cool, soft moonlight (keeping `20.5`/`20.75` `sun.energy: 0.06` for `test_sun_path.gd`):
  - `"0"`: `"sun": {"color": [0.55, 0.65, 0.96], "energy": 0.12}`, `"ambient": {"color": [0.48, 0.58, 0.95], "energy": 0.55}`
  - `"18"`: `"sun": {"color": [1.12, 0.72, 0.48], "energy": 0.40}`, `"ambient": {"color": [0.90, 0.80, 0.85], "energy": 0.62}`
  - `"20.5"`: `"sun": {"color": [0.55, 0.65, 0.96], "energy": 0.06}`, `"ambient": {"color": [0.48, 0.58, 0.95], "energy": 0.55}`
  - `"20.75"`: `"sun": {"color": [0.55, 0.65, 0.96], "energy": 0.06}`, `"ambient": {"color": [0.48, 0.58, 0.95], "energy": 0.55}`
  - `"21.5"`: `"sun": {"color": [0.55, 0.65, 0.96], "energy": 0.12}`, `"ambient": {"color": [0.48, 0.58, 0.95], "energy": 0.55}`
- Scenario ordering: call `Weather.set_override("clear")`, wait `0.2 s` so `Weather._process` sees the id change and resets `blend`, THEN call `Weather.set("blend", 1.0)` and wait `1.5 s` before shooting `01`/`02` (r1 ran both evals on one frame, so rain leaked into `19:55`).

*(Out of scope here: `water_glitter` brightness at night — note what the frames show so Topher can decide whether water glitter needs its own pass.)*

**Acceptance:**
1. Unit test `tests/test_night_lighting.gd` asserts:
   - `SceneLook.pool_light_at(19.93) == 0.0` (pools off at 19:55 — no dusk spotlight cones on dark ground) and `pool_light_at(19.25) == 0.0`;
   - live `stream2.tscn` at `hour 19.93` has every `PoolLight_*` at `light_energy == 0.0`, `env.ambient_light_energy >= 0.14` (readable shadows, vs old `~0.08`) and strictly `<` midday ambient;
   - live `stream2.tscn` at `hour 0.0` has `sun.light_energy >= 0.45` (vs old `~0.13`) and strictly `<` midday sun.
2. Full suite passes (`0 failed`, no `SCRIPT ERROR`), including `test_night_pool_light.gd`, `test_living_world_look.gd`, and `test_sun_path.gd`.
3. Review scenario `tests/scenarios/night_lighting.json` captures `stream2` (paused) at:
   - `01_stream2_1955`: `hour 19.93`, angler `[5.72, 0.25, 9.78]` (exact `143724` spot/time; adjust Y via terrain snap or spawn `[2.5, 0.25, 5.0]` if needed — better capture BOTH `1955` at spawn AND `1955` at `[5.72, 1.1, 9.78]`),
   - `02_stream2_2200`: `hour 22.0`, spawn,
   - `03_stream2_0000`: `hour 0.0`, spawn,
   - `04_stream2_0530`: `hour 5.5`, spawn (confirm dawn pools unchanged),
   - `05_pond_2200`: `circumference_pond`, `hour 22.0`, spawn.
4. Look change: stays on `crew/night-lighting/integration` until Topher approves the frames.
