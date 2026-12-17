# Gear stats, rod action, tackle progression (Gemini Deep Research, 2026-12-17)

Source: Google Doc "Gear Stats, Rod Action Tradeoffs, and Tackle Progression Design - Deep
Research (2026-12-17)" in Topher's Drive (Gemini's overnight research on what we pushed). Digest
by the orchestrator; claims marked VERIFIED in the dossier cite tenkara retailers/blogs (Tenkara.ca,
Tenkara Talk, Tenkara USA, Orvis tippet chart, TenkaraBum). Its MY ESTIMATE items are proposals,
not decisions: gear stats are MASTER planned item #4, a workshop WITH Topher before any build.

## Used now (playtest round 3, `docs/design/2026-12-17-playtest-r3.md` §A)
- **Action ratio = where the rod bends, not power.** The blade is split into 10: 5:5 bends the top
  half, 6:4 the top 40%, 7:3 the top 30%, 8:2 the top 20%. Power/backbone is a separate axis.
- **Our data mislabels it:** `data/rod_line.json` `rod.action = 0.6` is the BENDING fraction, i.e. 4:6,
  though the code comment calls it 6:4. Round 3 adds per-rod `flex` (visual only).
- Length changes feel: the same ratio feels stiffer on a shorter rod (Tom Davis's Rod Flex Index).

## For the gear-stats workshop (#4), not decided
- Real-world roles: 5:5 small-creek, fine-tippet, forgiving; 6:4 all-rounder (~80% of situations);
  7:3 wind, distance, faster hookset, harder on fine tippet; 8:2 big water / carp / koi.
- Experienced anglers keep a soft and a stiff rod; ratios are sideways choices, not a ladder
  ("progressive action myth"). Suggests: tier = vertical capacity, action = sideways tradeoff.
- Lines: level (delicate, low sag, hard in wind) vs furled (easy turnover, visible, cuts wind, more
  sag, splashier) vs floating (stillwater). Tippet 6X-2X nylon ≈ 3.5-11.5 lb breaking strength
  (Orvis); thicker = fewer snaps, fewer takes in clear slow water. Fluoro sinks/stealthy, nylon
  floats/stretches.
- Kebari: reverse hackle resists drag and pulses on sasoi; proposed fly stats depth / sasoi_bonus /
  line_drag.
- Proposed schema (their §10): rods max_fish_tier, length_m, action, sensitivity; lines length_m,
  drag_resistance, delicacy, wind_cut; tippets strength_tier, stealth, stretch_buffer; carry gear one
  effect each (creel cap 12/20/32, net landing forgiveness, flybox slots 3/6/12, nippers re-rig speed).
- Architecture: keep JSON as the source of truth; stack additively with clamps (add a
  `get_stat_clamped` helper to `modifiers.gd`; today it is base × Π mul + Σ add, no clamps).
- Cozy guardrails: 2-3 tradeoff pills per shop tooltip, no hidden-decimal bloat; generous creel cap
  or none (players hate tight inventory); +1 tier fish should stay catchable with skill, warn on +2.
- Wind (weather milestone) is where 7:3 and furled lines pay off; before wind they need another
  payoff (turnover, accuracy, heavy flies).

## Open questions it raises for Topher (workshop)
Creel cap vs unlimited; whether tippet visibility touches bite weight for all species or only wary
ones; whether specialist rods are sold at once or unlocked by journal milestones.
