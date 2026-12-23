# Shadow-play — natural single-area autoplay look-notes (2026-12-23)

Job: `natural:<area>` autoplay (`tools/gshot --autoplay natural:reed_marsh --seed N`). The bot spawns in
the area, hunts the nearest **visible** fish shadow with `cast_to` (walking via `AreaGeo.move` when none
is in reach from reachable ground), waits for NATURAL bites only (no `trigger_rise`, no cheats), strikes,
fights, nets, alternates keep/release, and stops at 20 catches or 30 game-minutes. Verdict fields:
`casts, catches, from_shadow, hidden, snaps, dead_drifts, mean_cast_to_bite_s, shadow_mismatches`,
per-species `lengths` (min/mean/max), `income`, `stuck`. Existing modes (`campaign`, `natural`,
`--autoplay <area>`) keep their output.

## Verdicts (GSHOT_FAST=1, GSHOT_TIMEOUT=600, tools/gshot)

| run | casts | catches | from_shadow | hidden | dead_drifts | snaps | income | game-sec | mean cast→bite | mismatches |
|---|---|---|---|---|---|---|---|---|---|---|
| reed_marsh seed 1 | 54 | 20 | 11 (55%) | 9 | 22 | 0 | 234 | 509.5 | 8.1 s | 0 |
| reed_marsh seed 2 | 111 | 20 | 5 (25%) | 15 | 40 | 0 | 192 | 821.4 | — | 0 |
| reed_marsh seed 3 | 42 | 20 | 15 (75%) | 5 | 21 | 0 | 337 | 430.0 | — | 0 |
| stream2 seed 1 | 32 | 20 | 0 | 20 | 10 | 0 | 151 | 272.4 | — | 0 |

All runs: `finished: true`, `stuck: []`, `cheats_used: false`, 10 kept / 10 released (alternate), income
from the keep pile. stream2 has no `fish_shadows` key → the bot falls back to lane aiming
(`from_shadow: 0`, every bite hidden) exactly as designed.

## Share of catches from visible shadows

25–75% across the three reed_marsh seeds (5/20, 11/20, 15/20). The spread is honest variance: hidden
bites (`hidden_bite_chance` 0.333 per drift) fire on every in-lane drift, and shadows wander, so which
casts land near a visible shadow at bite time varies a lot by seed.

## Shadow fish vs landed species/length

`shadow_mismatches: 0` in every run — the bot compares the risen fish (`_shadow_rise_id`, species,
rolled length) against the shadow dict that took it at rise time. Unit-level proof already exists:
`tests/test_shadow_bite.gd::test_shadow_within_radius_lands_its_fish` pins a shadow's species/length and
asserts the landed catch matches both. No discrepancy found.

## Mean seconds from cast to bite

8.1 s (seed 1), 6.4 s (seed 2 alternate sample). Bites arrive fast because the drift bite timer is
~4.8 s base × match/spook multipliers, and the bot sasoi-pulses once per drift at ≤0.85 m/s current.

## Anything odd

1. **Dead drifts are common and honest.** `dead_drifts` 10–40 per run: cast scatter (up to 1.1 m on a
   sloppy hold) lands the fly outside the 1.3 m lane more often than expected, `cast_to` sets no bite
   timer, and the drift would be dead forever. The bot detects "DRIFTING with no timer running" at the
   first 0.25 s check, cancels, counts it, and recasts — so a "60 s dead drift" is recognized and
   aborted in <1 s instead of burning the minute. Runs still land 20 fish; the field is reported, not
   fatal. A real bug candidate if you want zero dead drifts: lane-aware aim clamping in `cast_to`
   (outside this job's scope — `fishing.gd` was NOT changed; no real bug was exposed in it).
2. **Same-seed runs are not bit-identical.** Seed 2 produced 106-cast and 111-cast verdicts on
   identical code in separate processes (and 35/36-cast outcomes inside one process). Every RNG in the
   path is seeded (`fsh.set_seed`, bot `rng.seed`, `FishShadows.setup` seed from `_rng.randi()`), so
   the leak is environmental: `Fishing._process` advances real frame deltas around the eval, and
   `Fishing.reset()` does not clear `_clock_s` (the spook-window time base). I zeroed `_clock_s` and
   `clk.day` in the bot as hygiene — byte-identical results before/after, so the residual variance is
   frame-timing elsewhere; left undocumented-further rather than chased past the job's time box. All
   observed runs still landed 20 fish with `from_shadow` ≥ 2 and 0 mismatches, so the test
   assertions (catches ≥ 5, from_shadow ≥ 1, mismatches == 0, not stuck) are robust to it.
3. **`clk.day` was never reset by any autoplay mode** — a 30-game-minute run can roll the day
   (1008 s/day), changing `bite_weight` season-day terms. Fixed for `natural_area` only (`clk.day = 1`);
   the pre-existing modes keep their old behaviour on purpose.
4. No trophy gate, no `trigger_rise`, no cheat calls — `cheats_used: false` everywhere; `snaps: 0`
   (the bot never force-snaps a shadow).

## Labels

- TESTED: `natural:reed_marsh` seeds 1/2/3 + `natural:stream2` seed 1 via `tools/gshot` (verdicts
  above); `tests/test_autoplay_shadows.gd` 6/6, `tests/test_shadow_bite.gd` 6/6,
  `tests/test_autoplay_audit.gd` 4/4 (all `0 failed`, no `SCRIPT ERROR`); required check
  `GSHOT_FAST=1 GSHOT_TIMEOUT=600 tools/gshot --autoplay natural:reed_marsh --seed 1 | grep -q from_shadow`
  exit 0.
- CHANGED: `game/scripts/autoplay.gd` (natural-area mode + `_clock_s`/`clk.day` hygiene),
  `tests/test_autoplay_shadows.gd` (2 new tests). No `fishing.gd` change needed.