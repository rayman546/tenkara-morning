# Trophy fish sell one tier up (2026-12-16)

Status: **Topher decision 2026-12-16** ("trophies one tier up"). Found by the live truth-suite rerun:
Hana's fact sheet said the Golden Pond Koi's base price is 320 while the market paid it as Tier 4 (140).

- A species with `trophy: true` in `data/species.json` prices at the base price of **tier + 1**, clamped to
  the top of `economy_tier_base_prices` (`[10, 25, 60, 140, 320]`). Everything else is unchanged:
  size factor, Modifiers, release bounty = 35 % of the sell price.
  - Golden Pond Koi (tier 4) → base 320. Old Cedar Char (tier 3) → base 140.
  - Non-trophy fish (e.g. Ito, tier 4) keep their own tier (140).
- One rule, one place: `Economy.base_price(species_id: String) -> int` returns that base price; `sell_price`
  uses it, and the FactSheet's most-valuable-fish line uses it (it must agree with the market).
- Hana's fact sheet gains one line: "Trophy fish (Golden Pond Koi, Old Cedar Char) sell one tier up."
  (names from data: every species with `trophy: true`).
