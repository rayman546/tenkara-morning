# Atmosphere proof frames: cascade_steps / terraced_pool / reed_marsh at 08:00 / 17:00 / 00:00

Job: atmosphere-proof-frames. No game code or data touched. Every frame below was opened with the
image reader; notes are what the frames show, plus measured numbers where stated.

## How the frames were captured

- 08:00 / 17:00 / 21:00: the existing `tests/scenarios/<zone>_0800|_1700|_night.json` gshot scenarios
  (clock paused, `Weather.set_override("clear")`, blend forced to 1.0), run one at a time with
  `GSHOT_FAST=1 tools/gshot`. Outputs in `shots/atmosphere-proof-frames/`
  (`cascade_steps_0800/1700/night.png`, `tp_0800/1700.png`, `tp_night.png`,
  `reed_marsh_0800/1700/night.png`).
- 00:00: `tools/two-view <zone> <spawn x> <spawn z> shots/atmosphere-proof-frames/midnight --hour 0`
  for all three zones (spawn points from `data/areas/<zone>.json`), giving walk/mid/fishing views:
  `midnight/<zone>_walk|mid|fishing.png` (9 frames). All opened.
- **Worktree window resolution: every PNG here is 936×501**, not the 1280×720 the tool docs claim and
  not the 1600×900 `tools/terraced_pool/zone_gates.py` asserts. The gate therefore dies on
  `assert (W, H) == (1600, 900)` with `AssertionError: (936, 501)` in this worktree for all three
  zones; its pre-assert gates still print (below). The 1600×900 assert is a main-checkout assumption;
  do not read the crash as a look failure.

18 frames opened in total: 9 scenario frames (cascade_steps 0800/1700/night, tp_0800/1700/night,
reed_marsh 0800/1700/night — tp_night re-run after it was first missed from the scenario loop)
plus 9 two-view midnight frames. All 18 were opened with the image reader.

## What I saw

### cascade_steps

- **08:00** (`cascade_steps_0800.png`, re-opened for review): stone-walled bowl, three stepped drops
  centre, but the frame carries a large blown-out white/yellow bloom: strong diagonal ray shafts from
  top-left rake across **all three falls and the pool**, and the upper wall behind/above the falls is
  a pale yellow-white blown mass with almost no stone texture in the centre (the side walls do keep
  their texture). Re-read honestly: **the falls are mostly washed out at 08:00** — the curved crests
  are only faint pale arcs through the bloom, the two-sheet parallax does not read, and the plunge
  foam is not separable from the ray wash. Crest/parallax read mainly at 17:00 (partially) and at
  21:00/00:00 (clearest). The low all-channel >=250 share below does NOT undo this: the blowout is a
  visual wash (bright white/yellow, single-channel hot) over the falls, listed as a rough edge.
- **17:00** (`cascade_steps_1700.png`): same geometry in warm low light; god-ray shafts still clearly
  present, now warmer/longer; walls go orange-brown with dark shadows between courses.
- **21:00** (`cascade_steps_night.png`) and **00:00** (midnight walk/mid/fishing): **god rays gone** —
  no shafts anywhere in any of the four night frames. Falls stay legible as dim teal sheets; the left
  lantern post is a small warm point with a soft halo, **no ring/banding around it**; no global wash
  (background stays dark, not milky).
- Honest: at this camera distance the plunge-boil foam reads as a bright patch under the lowest drop
  plus general pool sparkle, not as distinct churn cells; the "curved crest" is a subtle arc, most
  visible against the dark wall at night.
- Plunge mist (item 3): at 08:00 the plunge area is overwhelmed by the ray bloom — no localized
  plunge mist is separable there. At 17:00 and at night the base of the lowest drop shows a dim
  bright foam/mist patch, localized to the pool edge under the falls, with no wash onto the walls
  or pool rim.
- Canopy dapple (item 4): at 08:00 dapple does NOT read over the blown centre; only the left/right
  grass terraces show faint mottling. At 17:00 the upper grass shows some dapple through the shafts.
- Rock highlight toning (measured, `cascade_steps_0800.png`): pixels with ALL channels >=250 are
  0.091% (god-ray cores only); any channel >=250 is 3.02%; p99 luminance 247, max 255. So pure-white
  clipping is rare, but the 08:00 frame still reads blown over the falls (see above) — the metric and
  the eye disagree, and the eye wins for the notes.

### terraced_pool

- **08:00** (`tp_0800.png`): multiple diagonal god-ray shafts from the canopy top-centre; grass
  terraces show mottled dapple (light patches between shade); water band teal with sparkle; stone
  terraces lit. **Rough edge:** a bright orange cross-shaped glow sits bottom-centre at the spawn
  spot in every terraced_pool frame at every hour (08:00, 17:00, 00:00; dimmer at night) — it is not
  a sun artifact (it survives full dark) and reads as an exit/spawn marker glow. Loudest single
  rough edge in the zone.
- **17:00** (`tp_1700.png`): god rays still strong, warmer; dapple on terraces readable; orange cross
  still present.
- **21:00** (`tp_night.png`): god rays gone; lantern post left has a soft warm halo, no banding;
  a faint pale mist band hovers over the water behind the bridge (localized, does not wash the
  canopy or bank); bridge warm-lit, rest dark.
- **00:00** (midnight walk/mid/fishing): god rays gone; lantern halo soft, no banding; mist not
  obvious at this hour; the orange cross remains (dimmed).
- Honest: the midnight terraced_pool views are close to the 21:00 one — the zone reads correctly
  dark-at-night, unlike cascade_steps/reed_marsh below.

### reed_marsh

- **08:00** (`reed_marsh_0800.png`): god-ray shafts from top-right; a pale mist haze sits over the
  right-hand water and reed islets (localized FogVolume mist) while the left bank, lantern post and
  background stonework stay dark and saturated — **no global washout**; dapple reads on the reed
  grass; dock + angler legible.
- **17:00** (`reed_marsh_1700.png`): god rays strong and warm; water bright teal with sparkle; mist
  subtle; reed islets crisp.
- **21:00** (`reed_marsh_night.png`): god rays gone; lantern halo soft with no ring banding; angler a
  dark silhouette on the dock; water dark teal; faint pale sky patches through the canopy, not fog
  wash.
- **00:00** (midnight walk/mid/fishing): god rays gone; lantern halo soft, no banding.
- Honest rough edge: the 00:00 frames are **noticeably brighter** than the 21:00 ones in all three
  zones (grass reads mid-green at 00:00 vs near-black at 21:00; cascade_steps and reed_marsh show it
  most). The night ambient curve is not monotonic between 21:00 and 00:00 in this build. Flagged, not
  fixed (job forbids code/data changes).

## zone_gates.py metrics (run per zone against `shots/atmosphere-proof-frames/`; tp frames copied to
`terraced_pool_0800/1700/night.png` for the gate's naming)

- `0800_look_stats_band`: **FAIL in all three zones** — bright% over the 8% cap: cascade_steps
  12.5%, terraced_pool 9.0%, reed_marsh 9.0%. Looking at the frames, the bright share is the god-ray
  shafts plus sunlit stone/grass, not a white veil (std 62-66, sat 90-111, mean 92-101 all report
  `ok` otherwise). The gate's bright cap predates the god-ray shafts; honest conflict, noted.
- `1700_std>=35`: **PASS** — std 53.1 / 48.3 / 49.0 (bright 4.0/2.0/2.9%, dark 41.7/46.1/46.1%,
  sat 112.3/114.6/99.5, mean 61.6/58.7/58.6).
- Then `AssertionError: (936, 501)` on the 1600×900 assert in every zone (worktree window, see above).
- Clip probe (mine, 08:00 frames): all-channel >=250 share 0.091% / 0.01% / 0.025% for
  cascade_steps / terraced_pool / reed_marsh — highlight toning holds, clipping is ray-core only.

## Labels

- TESTED: god rays present at 08:00/17:00 and gone at 21:00/00:00 in all three zones (frames opened);
  lantern halos without banding at night (frames opened); localized mist without global washout at
  reed_marsh/terraced_pool and at cascade_steps 17:00/night (frames opened); dapple readability at
  terraced_pool/reed_marsh 08:00/17:00 (frames opened); zone_gates numbers above (ran).
- Rough edges left (not fixed, job scope): **cascade_steps 08:00 ray/mist blowout — falls and upper
  wall washed out, crest/parallax/plunge-mist unreadable there**; orange cross glow at terraced_pool
  spawn at all hours; 00:00 brighter than 21:00 (night ambient curve); 08:00 bright-band gate FAIL vs
  god-ray shafts; cascade_steps plunge foam subtle at distance; worktree frame size 936×501 vs
  gate's 1600×900.