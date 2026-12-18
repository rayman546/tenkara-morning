# Fish Market Interior Install & Ice Bed (2026-12-18)

Approved by Topher (`MASTER.md`, 2026-12-18 afternoon). Handoff source (outside repo, never commit raw source): `../tenkara-reference/ASSET-REQUESTS/20261218-fish-market-interior.md` and `../tenkara-reference/trellis-test/out/fish_market_room/`.

Install pattern = `player_house` (m28).

## Rules
1. **Assets & install (`game/assets/models/`):**
   - Shell: `fish_market_interior.glb` (`--name fish_market_interior --kind prop`) via `tools/model-install --external`.
   - 13 furniture GLBs from `furniture/<name>.glb` (`--name fm_<name> --kind prop`): `display_tray`, `scale_stand`, `gyotaku_board`, `price_board`, `live_tank`, `barrel_a`, `barrel_b`, `crates`, `fish_bucket_floor`, `fish_bucket_back`, `ice_chest`, `drying_rack`, `chopping_block`. (Real height is already baked into each GLB by `place_furniture.py`; do not pass `target_height_m` in `fish_market.json`.)
   - Run `godot --headless --path . --import` after install.
2. **Area & scene (`data/areas/fish_market.json`, `game/scenes/fish_market.tscn`):**
   - Blender `(x, y, z)` -> Godot `(x, z, -y)`; `yaw` (deg CCW around Blender +Z) -> Godot `rot_y`.
   - `kind: "interior"`, `shop_area: true`, `pixel_textures: true`, `occlusion_screen_fraction: 0.22`, `room_scene: "res://game/assets/models/fish_market_interior.glb"`.
   - `bounds`: `min_x 0.0, max_x 8.0, min_z -6.5, max_z 0.0`; `spawn`: `[1.1, 0.0, -0.6]`.
   - `decks` (`walk_only: true`): customer doma (`x 0..8, z -3.25..0, top_y 0.0`) and east aisle (`x 6.5..8, z -6.5..-3.25, top_y 0.0`).
   - `walls` (`collider_only: true`): `counter_and_hana_side` (`pos [3.25, 0.5, -4.875]`, `size [6.5, 1.0, 3.25]`).
   - `doors`: `exit_to_town` at `[1.1, 0.0, -0.225]`, `target_area: "town"`, `target_scene: "res://game/scenes/town.tscn"`, `target_spawn: [-20.21, 0.324, -1.3]`.
   - `npcs`: `["fishmonger"]` with `npc_overrides`: `{"fishmonger": {"pos": [3.5, 0.12, -4.55], "facing": [0.0, 1.0]}}`. (`AreaBase._spawn_npcs` honours optional `data.get("npc_overrides", {})[npc_id]` for `pos` and `facing` so `data/npc/fishmonger.json` stays untouched.)
   - `ice_bed`: `{"min_x": 1.02, "max_x": 6.08, "min_z": -3.85, "max_z": -3.43, "y": 0.92, "max_cards": 8}`.
   - `lights`: 4 warm `OmniLight3D` entries converted from `fish_market_layout.json` (`lantern_counter_w`, `lantern_counter_e`, `window_w`, `store_room_glow`).
   - `props`: all 13 `fm_*.glb` entries converted from `furniture_layout.json` (`snap_ground: false`, `rot_y` = `yaw`, no `target_height_m`, `solid: true` with small box `size` on customer-side items so the angler walks around them).
   - **Cedar Town wiring (`data/areas/town.json`):**
     - Lot `L12` (`b_fish_market`) gains `"interior": "fish_market"`, `"interior_scene": "res://game/scenes/fish_market.tscn"`, `"interior_spawn": [1.1, 0.0, -0.6]`, `"interior_label": "Fish Market"`.
     - Remove `"fishmonger"` from `town.json` `"npcs"` so Hana lives inside the market behind the counter (no duplicate porch Hana blocked by the door hint; pressing `B` in town opens Dot's tackle shop with catalog + sell).
   - Update affected tests: `tests/test_area_reachability.gd` (`"fish_market"` in `SHELVED`), `tests/test_main_flow_town.gd` (check `Npc_shopkeeper` in town and `Npc_fishmonger` in `fish_market`), and `tests/test_town_fish_market.gd` (check `L12` door hint in town and Hana behind the counter inside `fish_market`).
3. **Ice bed: yesterday's sales to Hana:**
   - `Economy` tracks `sold_today: Array[String]` and `yesterday_sold: Array[String]` (species IDs, preserving order).
   - `Economy._ready()` connects to `Clock.day_changed` (when `Clock` autoload exists) and rotates: `yesterday_sold = sold_today.duplicate(); sold_today.clear()` via `Economy.on_day_changed(day)`.
   - `Economy.sell_all_creel()` appends each sold fish's `species_id` to `sold_today` before clearing the creel.
   - `Economy.to_dict()` / `from_dict(d)` serialize/restore `sold_today` and `yesterday_sold` (defaulting to `[]` if missing). `Game.serialize_state()` writes `state["economy"] = Economy.to_dict()` and `Game.apply_state()` calls `Economy.from_dict(...)` (defaulting to empty on older saves; `Save.CURRENT_VERSION` stays `3`).
   - Static helper `AreaBase.ice_bed_layout(species_ids: Array, rect: Dictionary) -> Array[Dictionary]`: caps at `int(rect.get("max_cards", 8))`, spreads cards evenly along X inside `[min_x, max_x]` with side padding, centers Z at `(min_z + max_z) * 0.5`, sets `y = float(rect.get("y", 0.92))`, and returns `{species_id, pos: Vector3, rotation_deg: Vector3(-90.0, 0.0, 0.0), pixel_size: float}` sized so each 160x80 card fits cleanly inside the bed depth and slot width.
   - When `AreaBase` builds an area with a non-empty `ice_bed` dict, `_build_ice_bed(data)` spawns flat unbillboarded nearest-filter `Sprite3D` children under an `IceBedFish` node using `Game.get_species_texture(species_id)` for each entry returned by `ice_bed_layout(Economy.yesterday_sold, ice_bed)`. Rebuilds on `Clock.day_changed`. Empty `yesterday_sold` leaves the ice bed bare.

## Tests (failing first: `tests/test_fish_market.gd`)
- `data/areas/fish_market.json` loads, `town.json` lot `L12` enters `fish_market`, and `fish_market` exits back to `town`.
- `fish_market.tscn` spawns `Npc_fishmonger` at `[3.5, 0.12, -4.55]` (via `npc_overrides`) within talk range of the sell spot `[3.5, 0.0, -2.7]`.
- `Economy` records sold species on `sell_all_creel()`, rotates them into `yesterday_sold` on day advance (`on_day_changed` / `Clock.day_changed`), clears `sold_today`, and round-trips through `to_dict`/`from_dict` and `Game.serialize_state`/`apply_state`.
- `AreaBase.ice_bed_layout` returns 0 entries for empty input, 1 centered entry for 1 species, 6 non-overlapping entries inside `ice_bed` bounds for 6 species, and caps at `max_cards` (8) for 12 species.
- `fish_market.tscn` spawns `IceBedFish` with `Sprite3D` children matching `Economy.yesterday_sold` (0 when empty, N when populated).
