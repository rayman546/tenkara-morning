# Fish Market Interior Install & Ice Bed (2026-12-18)

Approved by Topher (`MASTER.md`, 2026-12-18 afternoon). Handoff source (outside repo, never commit raw source): `../tenkara-reference/ASSET-REQUESTS/20261218-fish-market-interior.md` and `../tenkara-reference/trellis-test/out/fish_market_room/`.

Install pattern = `player_house` (m28).

## Rules
1. **Assets & install:**
   - Install `fish_market_interior.glb`, `fish_market_walk.glb`, and the 13 furniture GLBs from `../tenkara-reference/trellis-test/out/fish_market_room/` into `game/assets/models/` (with `.source.json` sidecars) using `tools/model-install --external`.
   - Run `godot --headless --path . --import`.
2. **Area & scene:**
   - Add `data/areas/fish_market.json` following `data/areas/player_house.json` and `fish_market_layout.json` / `furniture_layout.json` (Blender `(x, y, z)` -> Godot `(x, z, -y)`):
     - Walkable stone doma + east aisle (`walk_only`), blocked box behind counter (`x 0..6.5, y 3.25..6.5`).
     - Door exit trigger back to Cedar Town lot `L12` (`b_fish_market` door).
     - Hana NPC at `(3.5, 4.55, 0.12)` facing south; sell/talk spot `(3.5, 2.7)` radius 1.2.
     - South cutaway camera yaw 0 only.
     - 13 furniture items with colliders on customer-side items.
   - Add `game/scenes/fish_market.tscn` and wire town lot `L12` (`data/areas/town.json`) to open `fish_market`.
3. **Ice bed: yesterday's sales to Hana:**
   - Track fish species sold to Hana per game day in `Economy` (saved in `save_0.json` via `Save`, defaulting empty for older saves).
   - When the day rolls over (`Clock`), yesterday's sold species list becomes `yesterday_sold` (capped to what fits on the ice bed, e.g. up to 8 sprites).
   - On entering `fish_market` (or on day change), lay flat `Sprite3D` fish cards (`game/assets/fish/<species_id>.png`) on the `ice_bed` rect (`x 1.02..6.08, y 3.43..3.85, z 0.90` in Blender coords -> Godot `(x, z, -y)`). If nothing was sold yesterday, the ice bed stays bare.

## Tests (failing first: `tests/test_fish_market.gd`)
- `data/areas/fish_market.json` loads and town lot `L12` exits into `fish_market` and back to `town`.
- `Economy` records fish sold to Hana for the current day, rotates them into `yesterday_sold` on day advance, and round-trips through `Save` dict serialization.
- Ice bed layout helper returns valid flat positions inside the `ice_bed` rect for 0, 1, and 6 species.
- `tests/test_area_reachability.gd` stays green.
