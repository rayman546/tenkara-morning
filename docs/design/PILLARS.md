# Tenkara Morning: design pillars and non-goals

Status: **DRAFT for Topher to edit.** Written 2026-12-11 by Claude from DESIGN.md, the look target and
Topher's recorded decisions. `[Topher]` = something he already decided; `[proposed]` = Claude's draft, his to
keep, change or cut. Once he signs off, this file outranks every brief: a crew job or idea that breaks a
pillar or hits a non-goal is rejected, however cheap it is to build.

**Why this exists:** with a local model, adding a feature costs one prompt, so effort no longer filters
scope. This page is the filter.

## Open question first

- **Ship or not?** DESIGN.md says "Not shipping to Steam; this is a capability test and a framework."
  Is that still true? If it may ship, AI disclosure on the store page and human-led art direction start to
  matter, and it is cheaper to know now.

## Pillars (every feature must strengthen at least one)

1. **Read the water.** `[Topher: cozy AND skill coexist]` The skill is noticing: current seams, rises, hatches,
   where fish hold. Good play comes from observation, not from upgrades or grinding. A new mechanic earns its
   place if it gives the player something more to read.
2. **Feel it in the rod and line.** `[proposed]` Cast, drift, strike and fight are told through the rod tip,
   the line, the water and sound first, and through numbers last. If a meter or number is needed, it is small,
   optional, and in a travel-journal voice. (The R3 rod-tip work is this pillar.)
3. **A diorama at dawn.** `[Topher: heavy Octopath lean]` Real HD-2D: lit sprites standing in a small 3D world,
   heavy tilt-shift, pools of warm light in cool dark, mist on the water. A screen should be worth stopping to
   look at. The morning is the mood, not a time slot.
4. **The locals tell the truth.** `[Topher: NPCs are a major mechanic]` NPCs can be asked anything, and what
   they say about flies, water and fish is true and useful. A tip from a local actually catches you more fish.
5. **Unhurried, never punished.** `[proposed]` No timers you can fail, no lost progress, no soft-locks. Tension
   lives inside a fight (10-25 s), never across the session. Leaving, idling or releasing a fish is always fine.

## Non-goals (rejected on sight)

From DESIGN.md `[Topher]`:
- No combat, no survival, no multiplayer, no mobile build.
- No hard gates or key items: gear gates softly (a weak tippet snaps on big fish), every area is walkable.
- Idle fishing never out-earns active play.

Proposed additions `[proposed]`:
- No stamina, hunger, thirst or durability meters.
- No timed fail states (rising tides, countdowns, a fish that escapes on a timer outside a fight).
- No crafting trees beyond turning insects into flies (DESIGN.md phase 2), and no shop haggling or market
  simulation.
- No procedural levels: every area is hand-laid (blendkit models from a layout spec).
- No floating damage-style numbers, combo counters or XP popups.
- Player-facing prose (NPC lines, journal, UI text) never ships in "AI voice"; Topher writes or edits final text.

## Anti-goals (technical success that is still failure)

From DESIGN.md `[Topher]`, unchanged: an NPC says something false; art is inconsistent even though every file
loads; a game that "runs" but nobody has seen it in a screenshot; idle beats active, or keep-everything wins.
Plus `[proposed]`: **every test is green and the session is boring.** Only a human playtest can catch that,
so playtests (see `docs/playtests/TEMPLATE.md`) drive tuning, not test counts.

## How it is used

- Claude checks every new milestone plan against this page before queueing it, and says which pillar it serves.
- Crew briefs quote the one or two pillars that matter for the job, not the whole page.
- Changing a pillar or a non-goal is Topher's call only, recorded with a date.
