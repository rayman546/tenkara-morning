# Systems skeletons — what was built, how to reach it, what to edit

All of this is skeleton quality: works once, saves, tested. Every name, line and price is a placeholder for Topher. Feature state lives in `FeatureStore` (`game/scripts/features/feature_store.gd`), saved under `"features"`.

## Reaching the shops

Nine businesses are records in `data/businesses/*.json`, each naming keeper, area, panel and title; most carry a `sells` stock filter (Haru's has none — `pet_panel.gd` builds her stock from `data/pets.json`; museum and fish market carry `sells: []`). Press **B** near a keeper to open it. Eight keepers spawn in Cedar Town from the area's NPC list (`data/areas/town.json`) plus the business records — Dot is in both and the scan dedupes her. Edit `data/npc/<keeper>.json` for names, personalities and dialogue. Exceptions: Rin's shop line is `_KEEPER_LINE` hardcoded in `game/ui/outfit_panel.gd`; shop titles come from `title` in `data/businesses/*.json`, except the Inn, whose title is hardcoded in `game/ui/inn_panel.tscn`. Hana spawns in the separate `fish_market` interior (`data/areas/fish_market.json`), through its door in town.

- **Dot's Tackle Shop** (`shopkeeper.json`, Dot) — sells rod, line, tippet and fly through the shared shop panel.
- **Tetsu's Rod Shop** (`keeper_rod.json`) — rods only.
- **Mio's Line Shop** (`keeper_line.json`) — line and tippet.
- **Genji's Fly Shop** (`keeper_fly.json`) — flies only.
- **Fumi's Inn** (`keeper_inn.json`, Fumi) — sells recipes. Open the recipe list, buy a dish once, then cook it at home.
- **Cedar Town Museum — Dr. Kuroda** (`keeper_museum.json`) — donate fish. First fish of a species is always accepted; after that only a strictly longer one. Donations pay tier coins (`data/museum.json`, `tier_coins`: 12/40/120/300). Milestones (3/6/10/15/20 species) unlock the wild-card pets tanuki, cormorant, snow monkey, giant salamander and river otter; unlocked pets must still be claimed free in Haru's panel ("free (unlocked)").
- **Rin's Outfit Shop** (`keeper_outfit.json`) — buys and equips outfit pieces from `data/outfits.json` (prices 120–1100 coins, placeholder).
- **Haru's Pet Store** (`keeper_pets.json`) — sells pets from `data/pets.json` (corgi 120 up to hokkaido 400, cats 100–180). The active pet trails behind the angler as a coloured marker with its name (`pet_follower.gd`). Pets only accompany; no bonuses yet.
- **Fish Market** (`fishmonger.json`, Hana) — sell-only counter, no stock. Hours (6:00–19:00) are in `data/npc/fishmonger.json`; outside them it shows a closed line.

## Home stations

`data/areas/player_house.json` lists stations you press **E** at:

- **Kitchen** — cook a bought recipe; most dishes need a matching creel fish; `species: []` dishes (onigiri, sansai tempura, nametake miso soup) need none. The meal expires when the day rolls over (`meal_hooks.gd` on `Clock.day_changed` — midnight while awake, or sleeping through), not in the morning itself. One meal at a time.
- **Tying bench** — tie flies from caught insects; recipes and costs in `data/tying.json` (placeholders like 1 caddis + 1 midge). The first tie adds the fly to `Game.owned_items` (owned and equippable); the bench refuses a fly you already own. Only the duplicate `state["flies"]` count is unused — casting uses the loadout's fly slot.
- **Tackle box** — up to four rod/line/tippet/fly presets (`loadouts.gd`).
- **Wardrobe** — the hotspot exists in the data but its panel scene (`game/ui/wardrobe_panel.tscn`) does not, so the station is hidden in play. The outfit shop covers buying/equipping for now.

## Fishing-side systems

These run inside the existing Fishing autoload (no new autoloads or input actions).

- **Bite styles** (`data/bite_styles.json`) — per-species strike windows: slow draw 0.8 s, sharp tap 1.2 s, violent pull 0.5 s, sip 2.0 s. Unmapped species get the default. Edit the species map there.
- **False takes and auto strike** (`false_takes.gd`) — false-take rolls happen on natural rises (open water and hidden-fish), never on a visible shadow's committed take; default chance 0.35 (`data/bite_styles.json` floats; the only source today). No in-game auto-strike toggle: `Game.assists` only defaults `relaxed_cast` and `show_tension_meter`, so `auto_strike` must be set in code or a save. Delay is capped at `win * 0.9` (violent pull 0.5 s → 0.45 s), so short windows never reach the full 0.8–2.5 s range. Topher tunes both in `game/scripts/features/false_takes.gd` until they move to `data/tuning.json`.
- **Spooking** (`data/spook.json`) — running or wading near a lane raises wariness; bite chance eases toward 0.5× and recovers over ~11 s. The HUD always says why (placeholder labels in `data/spook.json`). Wired via `Fishing.spook_from_motion()`. A "shadow" source exists in the data, but no code applies it yet — the unfinished spooking polish.
- **Catch records** — every landed fish is recorded per species (count, biggest cm) in `"records"`; the notebook (Tab) reads them.
- **Bug catching and rock flipping** — only in fishable areas (with lanes) while Fishing is IDLE: press **E** near water when no other action is offered; the angler nets or flips a rock. The preference flips only after a successful find; otherwise the same press tries the other. Net-drift insects come from today's hatches (`data/hatches.json`; optional weights in `data/bug_spawns.json`); crawlers from `data/crawler_spawns.json` (placeholder weights). Finds land in the `"insects"` section and feed fly tying.

## Known missing

- Wardrobe panel at home (hidden until the scene exists).
- Shadow spook source defined in data but not applied.
- Pets give no bonuses; outfits have no angler visual yet.
- Tied flies are owned/equippable but nothing consumes them (only the duplicate `state["flies"]` count is unused).
- False-take and auto-strike numbers live in a script, not `data/tuning.json`; no in-game auto-strike toggle.
- `data_check.gd` verifies the cross-references above (business sells, recipe species, tying costs, pet and museum ids); the suite asserts it is empty — keep it that way.