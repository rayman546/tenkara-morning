# Zone bite sim: measured shares vs the zone-ecology plan

## After the trophy roll

Trophies now get their own roll (`trophy_bite_share: 0.03` in `data/tuning.json`), and Stairstep
Falls carries the Gogi. Re-measured with `tools/bite_sim.gd` (1400 picks per point; the RNG seed is
now derived per point as `hash([base seed, area, season, day, hour])`, so every point draws an
independent sequence and a re-run with the same base seed replays identically; an optional base-seed
override goes after `--`). Sampled at hours 5.5, 13.0 and 20.0: 5.5 and 20.0 sit inside every
trophy window (inclusive ends: Gogi spring 17:00–20:00 is covered by the 20.0 h point) while 13.0
adds midday coverage inside circumference_pond's 05:00–20:00 window, so no part of the open day is
unsampled. The sparsest window gets 4,200 in-window picks
(one hour x 3 days), enough to measure a 3% rate to about half a percentage point.

The first measurement repeated one sample: the tool re-seeded the same `FIXED_SEED` at every point,
so all 150 points replayed the same 1,400-roll sequence and every trophy read exactly 3.50%. New
rates, one run of the per-point-seeded tool (base seed 20261225; closed windows roll nothing):

| Trophy | Water | Season | In-window picks | Rate |
|---|---|---|---:|---:|
| Old Cedar Char | stream2 (Cedar Brook) | autumn | 127 / 4,200 | 3.02% |
| Golden Pond Koi | circumference_pond | spring | 379 / 12,600 | 3.01% |
| Golden Pond Koi | circumference_pond | autumn | 367 / 12,600 | 2.91% |
| Gogi | cascade_steps (Stairstep Falls) | spring | 139 / 4,200 | 3.31% |
| Lake Biwa Giant Catfish | reed_marsh (Heron Reach) | spring | 124 / 4,200 | 2.95% |
| Lake Biwa Giant Catfish | reed_marsh (Heron Reach) | autumn | 133 / 4,200 | 3.17% |
| Kunimasu | terraced_pool (Cloudstep Pool) | spring | 133 / 4,200 | 3.17% |

Closed windows (Old Cedar Char spring, Gogi autumn, Kunimasu autumn) stay at zero picks because the
trophy window is closed in that season, not because the roll changed. The earlier four-run
measurement (218,400 in-window picks, 6,544 trophy picks, 3.00% overall) is kept as the reference
value for the tuned rate.

New stock shares: no species went above 40% or to zero in any area-season (checked across the 5.5,
13.0 and 20.0 h points), so no share table is listed here. The highest single share in the run is
Kajika Sculpin at 25.82% (cascade_steps, spring).

Everything below was measured before the trophy roll change; kept as-is for reference.

Status: measured 2026-12-25 by `tools/bite_sim.gd` (headless, `godot --headless --path . -s tools/bite_sim.gd`). Every number below is the real output of `Fishing._pick_natural_species`, not an estimate. It prints one JSON line per area and season.

## Method

- Waters: `stream2`, `circumference_pond`, `cascade_steps`, `reed_marsh`, `terraced_pool`.
- Seasons spring and autumn; days 3, 8, 13; hours 5.5, 9, 13, 18, 22 (15 points per area-season).
- Clear weather forced via `Weather.set_override("clear")`; starting stock via `Ecology.reset()`; `Game.current_area_data` set to the area under test with `Game.load_area()`.
- 400 picks per point with fixed seed 20261225 (re-seeded per point) = 6,000 picks per area-season, 60,000 total.
- Shares are picks / 6000, rounded to 4 decimals. Trophy rows are marked **(trophy)**; trophies only join picks inside their window, so their share is diluted across all 6,000 picks.

## stream2 (Cedar Brook)

| Species | Spring | Autumn |
|---|---:|---:|
| Aburahaya (Fat Minnow) | 11.60% | 10.12% |
| Kajika Sculpin | 11.18% | 9.75% |
| Tamoroko (Gudgeon) | 9.13% | 8.37% |
| Yoshinobori (Freshwater Goby) | 8.92% | 8.02% |
| Iwana Char | 8.68% | 7.65% |
| Oikawa (Pale Chub) | 8.05% | 7.63% |
| Dojo (Weather Loach) | 7.22% | 7.57% |
| Yamame Trout | 7.58% | 6.70% |
| Amago Trout | 5.93% | 6.20% |
| Ugui (Japanese Dace) | 5.83% | 6.12% |
| Rainbow Trout | 4.70% | 3.88% |
| Ayu Sweetfish | 2.68% | 3.78% |
| Brown Trout | 3.37% | 3.78% |
| Old Cedar Char **(trophy)** | 0.00% | 3.55% |
| Sakuramasu | 3.30% | 3.10% |
| Ito (Japanese Huchen) | 0.80% | 2.12% |
| Namazu (Japanese Catfish) | 1.02% | 1.67% |

## circumference_pond

| Species | Spring | Autumn |
|---|---:|---:|
| Golden Pond Koi **(trophy)** | 17.42% | 17.03% |
| Pond Minnow | 11.72% | 9.85% |
| Medaka (Japanese Rice Fish) | 10.52% | 8.90% |
| Crucian Carp | 10.10% | 9.18% |
| Wakasagi (Japanese Smelt) | 7.13% | 7.03% |
| Bluegill | 6.55% | 6.98% |
| Pumpkinseed | 6.45% | 6.73% |
| Bitterling (Tanago) | 6.05% | 6.15% |
| Pond Shiner | 6.27% | 5.77% |
| Mirror Carp | 4.77% | 5.15% |
| Largemouth Bass | 4.85% | 5.00% |
| Tench | 4.45% | 4.67% |
| Japanese Eel (Unagi) | 0.95% | 2.92% |
| Snakehead (Raigyo) | 1.20% | 1.62% |
| Grass Carp | 0.85% | 1.25% |
| Suzuki (Japanese Sea Bass) | 0.73% | 1.77% |

## cascade_steps (Stairstep Falls)

| Species | Spring | Autumn |
|---|---:|---:|
| Kajika Sculpin | 25.57% | 23.28% |
| Iwana Char | 21.00% | 19.73% |
| Yamame Trout | 20.80% | 18.92% |
| Amago Trout | 16.85% | 18.72% |
| Brown Trout | 8.73% | 9.78% |
| Sakuramasu | 5.93% | 6.23% |
| Ito (Japanese Huchen) | 1.12% | 3.33% |

No trophy row: the area data carries no `trophy` record (Gogi waits for art), so no trophy is a candidate here.

## reed_marsh (Heron Reach)

| Species | Spring | Autumn |
|---|---:|---:|
| Medaka (Japanese Rice Fish) | 21.32% | 18.43% |
| Dojo (Weather Loach) | 16.72% | 16.92% |
| Crucian Carp | 17.63% | 15.95% |
| Gengorobuna | 12.60% | 10.42% |
| Lake Biwa Giant Catfish **(trophy)** | 10.00% | 8.95% |
| Largemouth Bass | 9.20% | 9.92% |
| Tench | 6.87% | 7.87% |
| Snakehead (Raigyo) | 2.92% | 4.28% |
| Namazu (Japanese Catfish) | 1.62% | 3.85% |
| Japanese Eel (Unagi) | 1.13% | 3.42% |

## terraced_pool (Cloudstep Pool)

| Species | Spring | Autumn |
|---|---:|---:|
| Iwana Char | 19.28% | 19.40% |
| Wakasagi (Japanese Smelt) | 19.02% | 22.27% |
| Ugui (Japanese Dace) | 15.48% | 17.70% |
| Brook Trout | 14.38% | 15.68% |
| Himemasu (Kokanee) | 13.80% | 13.43% |
| Rainbow Trout | 10.75% | 11.52% |
| Kunimasu **(trophy)** | 7.28% | 0.00% |

## Findings (measured)

1. **Species never picked:** no stocked species is missing; every `species_stock` species was picked in both seasons. Two trophies read 0% in a season they are closed in: Kunimasu in autumn, Old Cedar Char in spring.
2. **Above 40%:** none. The highest single share in the whole run is Kajika Sculpin at 25.57% (cascade_steps, spring); runner-up Medaka at 21.32% (reed_marsh, spring). No stock species dominates its water.
3. **Fish that do not belong to the water:** none. Every pick in every run was either that area's own `species_stock` or that area's own trophy. No cross-water species leaked in, and the empty-candidate fallback (Iwana Char) never fired spuriously — Iwana Char appears only where it is stocked: stream2, cascade_steps and terraced_pool.
4. **Trophy bite rate inside its window** (trophy picks / in-window picks; trophy candidates carry weight 1.0 at every in-window pick):
   - Old Cedar Char (stream2, autumn 05:00–08:00, so only the 5.5 h point): 213 / 1,200 = **17.75%**.
   - Golden Pond Koi (circumference_pond, spring+autumn 05:00–20:00; points 5.5/9/13/18): spring 1,045 / 4,800 = **21.77%**, autumn 1,022 / 4,800 = **21.29%**.
   - Lake Biwa Giant Catfish (reed_marsh, spring+autumn 20:00–24:00, so only the 22 h point): spring 600 / 1,200 = **50.00%**, autumn 537 / 1,200 = **44.75%**. The catfish is the most bite-prone trophy measured — in its window it takes half of all bites in spring.
   - Kunimasu (terraced_pool, spring 05:00–08:00, so only the 5.5 h point): 437 / 1,200 = **36.42%**; zero picks in autumn, window closed.
   - Gogi (cascade_steps): not measured — no trophy record in the area data yet.
5. Plan comparison (zone-ecology table, spring stock order): measured spring shares generally track the starting-stock order — the biggest-stock species lead in cascade_steps (Kajika 0.60 stock → 25.57% top share) and reed_marsh (Medaka 0.60 → 21.32% top share) — while circumference_pond's trophy koi leads outright at 17.42% because trophy weight (1.0) is independent of stock. One exception: in terraced_pool the top measured spring share is Iwana Char (0.50 stock, 19.28%), edging out highest-stock Wakasagi (0.60 stock, 19.02%) — time-of-day/season weights reorder near-equal stocks (reed_marsh shows the same at the tail: Eel 0.18 stock bites less than Snakehead 0.15, 1.13% vs 2.92%). Nothing in the measured distribution contradicts the plan's starting stock; the only plan item without a measurement is Gogi (no trophy data yet).

## Orchestrator note: trophies bite far too often

A trophy joins the draw with a fixed weight of 1.0 (`fishing.gd`, `_pick_natural_species`), while a normal fish weighs stock x season x time, usually well under 0.6. So a trophy in its window is the most likely single bite: the catfish takes about half of all night bites. The Golden Pond Koi has always had this problem at about 21%. The rule predates the new zones. How rare a trophy should be is Topher's call.
