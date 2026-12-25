# Zone ecology: separate fishing for the three new zones (DRAFT, awaiting Topher)

Status: **building (crew `zone-ecology`); lists open to Topher's edits.** All six new sprites are installed. **The Gogi sprite is a stand-in** (it is a near copy of the Iwana); Topher will redraw it later under the same file name. Fish picks discussed with Topher 2026-12-24. Every number is a starting value to tune in play. Sizes of the new fish are game values, not museum labels.

## The problem

`cascade_steps`, `reed_marsh` and `terraced_pool` all carry `ecology_id: "pond"`. They share the pond's species, its hatches and its live stock: overfish Heron Reach and Circumference Pond runs dry too. None has a trophy. Sea bass currently live in an alpine pool.

## The rule

Each zone gets its own `ecology_id` (its zone id), `species_stock`, hatches and one trophy. Species may live in several waters; stock is separate in each. Existing bite tables stay as they are.

## Starting stock

| Stairstep Falls (`cascade_steps`) | stock | Heron Reach (`reed_marsh`) | stock | Cloudstep Pool (`terraced_pool`) | stock |
|---|---:|---|---:|---|---:|
| Kajika Sculpin | 0.60 | Medaka | 0.60 | Wakasagi | 0.60 |
| Iwana Char | 0.55 | Crucian Carp | 0.60 | Iwana Char | 0.50 |
| Yamame Trout | 0.50 | Dojo | 0.50 | Ugui | 0.45 |
| Amago Trout | 0.45 | **Gengorobuna (new)** | 0.40 | **Himemasu (new)** | 0.40 |
| Brown Trout | 0.25 | Largemouth Bass | 0.30 | **Brook Trout (new)** | 0.35 |
| Sakuramasu | 0.20 | Tench | 0.25 | Rainbow Trout | 0.25 |
| Ito | 0.08 | Namazu | 0.25 | | |
| | | Eel | 0.18 | | |
| | | Snakehead | 0.15 | | |
| **Trophy: Gogi (new)** | window | **Trophy: Lake Biwa giant catfish (new)** | window | **Trophy: Kunimasu (new)** | window |

Pond and Cedar Brook keep their lists.

## New species

| id | tier | cm | spring e/m/l | autumn e/m/l | dawn/morn/mid/eve/night | weather | flies |
|---|---|---|---|---|---|---|---|
| `fish_gengorobuna_t2` | 2 | 20-45 | 0.6 / 0.9 / 1.0 | 0.9 / 0.8 / 0.5 | 1.0 / 0.9 / 0.6 / 0.9 / 0.3 | overcast 1.2 | nymph, kebari |
| `fish_himemasu_t2` | 2 | 20-35 | 0.9 / 1.0 / 0.8 | 1.0 / 0.9 / 0.7 | 1.0 / 0.8 / 0.4 / 0.9 / 0.3 | overcast 1.2 | kebari, subsurface |
| `fish_brook_trout_t2` | 2 | 18-35 | 0.8 / 1.0 / 0.9 | 1.0 / 1.0 / 0.9 | 0.9 / 1.0 / 0.6 / 1.0 / 0.3 | overcast 1.1, rain 1.1 | dry, kebari, nymph |

## Trophies

The current rule is one season-and-hour window per water. It cannot cross midnight.

| id | tier | cm | window | why |
|---|---|---|---|---|
| `fish_gogi_trophy_t3` | 3 | 16-28 | spring, 17:00-20:00 | small and rare; a trophy you admire, not measure |
| `fish_biwa_catfish_trophy_t4` | 4 | 70-118 | spring + autumn, 20:00-24:00 | the big old thing in the reeds |
| `fish_kunimasu_trophy_t4` | 4 | 24-36 | spring, 05:00-08:00 | thought extinct, found again |

**Bite rate (Topher approved, 2026-12-25):** an active trophy takes about **3% of picks** (`trophy_bite_share` in `data/tuning.json`), the same for every trophy. It is its own roll before the normal weighted draw, so neither the number of species nor the stock level changes it. The old fixed weight of 1.0 gave 18 to 50%, and overfishing a water made its trophy more likely. No pity timer and no cooldown: those are ideas from the 2026-12-25 research doc, not decisions.

Prices need no new rule. A trophy sells one tier up (Gogi 140 base, the other two 320), scaled against its own species' maximum size, so a small Gogi is not cheap.

## Hatches

A zone with its own `ecology_id` and no hatch entries hatches nothing, so these ship in the same change. Existing insects only.

| Zone | spring morning / afternoon | autumn morning / afternoon |
|---|---|---|
| Stairstep Falls | bwo, stonefly / caddis, stonefly | bwo, stonefly / caddis, midge |
| Heron Reach | damselfly, midge / damselfly, caddis | midge, mayfly / caddis, midge |
| Cloudstep Pool | midge, mayfly / caddis, mayfly | midge, bwo / caddis, midge |

## Build order (crew)

1. Red tests: each zone has its own ecology id, stock, hatches and trophy; fishing one zone leaves the others' stock alone; old saves load.
2. Species data and sprites, once the art is cut with `tools/sheet-chop`.
3. Zone data and hatches.
4. NPC facts: Hana, Dot and Wren must not claim the wrong fish for the new waters.
5. Full suite, then a bite simulation per zone and season to compare real shares with the table.

## Topher decides

1. The fish lists above.
2. The trophy windows above.
3. ~~Spot names.~~ Topher handed these to the orchestrator on 2026-12-25; see the table below.
4. Each zone's notebook line for its trophy. Player-facing prose is Topher's.

## Fishing spot names

Display names only. The lane ids stay as they are, because `preferred_lanes` and the tests use them.

| lane id | Heron Reach | Stairstep Falls | Cloudstep Pool |
|---|---|---|---|
| `riffle_run` | Inlet Run | Plunge Line | Snowmelt Run |
| `marsh_edge` | Reed Wall | First Step | West Ledge |
| `island_drop` | Cattail Drop | Top Step | Bridge Drop |
| `willow_deep` | Old Deep | Falls Pool | Cloud Deep |
| `pier_drop` | Pier Shade | Second Step | South Shelf |
| `idle_shallows` | Sunning Flats | Tailout | East Shallows |

Circumference Pond and Cedar Brook keep their names.
