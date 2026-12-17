# Stock labels: Thriving / Steady / Sparse (2026-12-16)

Status: **Topher 2026-12-16** ("I love the idea of putting thriving, steady, or sparse in the journal next
to fish you've caught … and have NPCs mention it"). From the Gemini daily brief (`research/daily-briefs.md`).

## Rule

- Label per species per water, **relative to that species' starting stock** (`Ecology` keeps it): rare fish
  start low (0.10), so absolute thresholds would call them Sparse forever.
  - **Thriving:** `stock >= start + thriving_gain * (1 - start)` (default gain **0.15**: ~2–3 releases for a
    0.10 fish, ~6 for a 0.70 fish; releases have diminishing returns).
  - **Sparse:** `stock <= start * sparse_ratio` (default **0.80**: ~4 kept).
  - **Steady:** otherwise. Away-from-water drift pulls labels back toward Steady.
  - No label (empty) for species without stock in that water (trophies, other water).
- Tunables in `data/tuning.json`: `stock_label_thriving_gain` 0.15, `stock_label_sparse_ratio` 0.80.
- API: `Ecology.stock_label(area_id: String, species_id: String) -> String` → `"thriving"`, `"steady"`,
  `"sparse"` or `""`; species' own water from `data/species.json` `area_id` (`stream` / `pond`).

## Journal (notebook Catalog tab)

Caught species' caption: `"Pond Minnow (12.0 cm) · Thriving"` (capitalised label; nothing for an empty label;
uncaught stay `???`).

## NPCs (FactSheet)

One fact line per fishing water that has any non-steady species, e.g.
`"Circumference Pond stock: thriving: Pond Minnow, Bluegill; sparse: Tench."` (omit an empty half); a water
with everything steady gets `"Fish in Circumference Pond are holding steady."`. Names exactly as the
species names; area display names as the sheet already uses.
