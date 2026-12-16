# Fishing feel, tactile mechanics & cozy economy — research digest

Source: "Fishing Game Feel, Tactile Mechanics & Cozy Economy Balance - Deep Research" (2026-12-13) ·
raw: `../../tenkara-reference/research/2026-12-13-fishing-feel.md` ·
https://docs.google.com/document/d/1XTK_tH3RolOigxefa3ubMy907Tgjchpoehc3R5fTP9I/edit
Read `DESIGN.md` first; where this disagrees, DESIGN wins.

## Adopted (→ backlog / spec D-number)

- **Fish-loss trials (D7):** barbless **hook slip** — fish spooks into cover (undercut bank, rootwad,
  boulder seam) and ignores flies for 60–120 s (starting value); fly/line come back undamaged.
  **Rod–line triangle** (Zen Tenkara): control zone 60°–120° between rod and line; > ~135° the rod
  straightens and the tippet takes the load (break/slip risk); < ~45° tension collapses (hook slip).
  **Mistimed strike = weaker hookset** (Dredge: a missed timing check is slower, not a failure).
  **Missed strike leaves the fly drifting** (COTW patch 1.2.7) so a second take is possible.
- **In-world fight cues (Next, with D7):** 3-state rod bend by load — unloaded 0–30 %, sweet spot
  31–75 %, overloaded 76–100 %; line-tension audio pitch ~320–880 Hz; gamepad rumble via
  `Input.start_joy_vibration(device, weak, strong, duration)` — weak motor for drift friction
  (0.05–0.12), nibble taps (0.35 / 60 ms), sasoi pulses (0.20 / 40 ms); strong motor for hookset thump
  (0.85 / 120 ms), overload (> 80 % load: 0.60), head-shakes (0.75–1.0 synced to sprite). All starting
  values. Feeds the "replace debug bars with diegetic cues" workshop.
- **Gear tradeoffs (D8):** keiryu kit (short ~3.3 m light rod, short line: tight cover, pocket water,
  poor in wind) vs honryu kit (long ~4.5–5 m two-handed 8:2 rod, heavy #5 line: wind, big water,
  useless in brush). Tiers still raise stats (Topher); types add tradeoffs on top.
- **Multi-channel strike parity** (Animal Crossing): nibble = light tap + soft splash + small dip;
  take = heavy rumble + deep plunk + big plunge. A blind player should be able to fish by audio.
- **10-habitat watershed set → menu for areas 3–10:** cirque lake, glacial headwater, genryu gorge,
  upper keiryu canyon, mid-keiryu run, Pacific-slope pocket water, karst spring creek, freestone
  honryu, tailwater, satogawa village river — each with its species, temperature band, rod length and
  4-season hatch (table in raw §6.3). Use as inspiration, not as a fixed list.
- **Ecology flavour for stock (D1):** real C&R data (barbless single-hook fly mortality ~0 % at
  ~20 °C; mouth-hooked trout ~97 % survival across repeat captures) supports "release grows stock".

## Already done

- Hi-vis line / sighter, rod tip high/low drag rule, sasoi button (R3).
- Directional fight bar + fish braking (fish-feel, fish-feel-fix).

## Parked (→ backlog)

- **Sasoi variants** (pulse 1.2–1.8 Hz / pause *tometsuri* / slow pull / plunge into plunge pools)
  → R4/R5 fishing rework.
- **Spooking model** → R7: approach from downstream (fish face upstream; ~30–45° rear blind cone),
  shadow over a lie spooks, running/wading noise. "+40 % from blind spot" = starting value.
- **Footwork as drag** (wade downstream with a running fish) → R5; open question whether it fights
  rod steering on a gamepad.
- **Late-game money sinks** (river co-op dues, trail/hut rebuilding, kebari albums) → economy pass;
  the late-night fishmonger (D5) is the first one.
- **Satogawa / atama-hane etiquette** as NPC flavour → NPC prose pass.
- **Species realism** (iwana headwaters, yamame east slope, amago west slope) → later feature (D9).

## Rejected (why)

- **"No idle automation"** — Topher keeps idle fishing (D9); guard is "idle never out-earns active".
- **Per-fish hook-shyness + per-pool pressure** — stock + drift (D1/D2) already cover farming and
  strip-mining.
- **Thermal-stress fines for summer C&R** — punitive; conflicts with "unhurried, never punished".
  Seasonal/time weights can express hot-afternoon slowdowns instead.
- **Snell's-window / sound-speed physics** as gameplay numbers — invisible at our scale.

## Stale — ignore

- References to `FISHING-REWORK.md` and its R4–R8 split (its R5 = sasoi, R8 = stealth) — DESIGN's
  R4–R8 numbering is canon.
- "Rod angle 75–85° zeroes drag / drag cuts strikes 90 %" — R3 already has its own built rule.
- 64 px isometric sprites, Steam Deck 800p claims, 10-habitat as "the game's areas".

## Recipes worth keeping

- Pitfall list from player reviews: Cast n Chill (idle cannibalises active; dead travel time),
  Dredge (money useless by ~60 %), Moonglow Bay (opaque gating), Stardew (beginner bar too small —
  needs early forgiveness), Wanderstop (zero friction = boring). Use as a review checklist.
