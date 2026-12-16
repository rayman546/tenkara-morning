# Sun path look-notes — 2026-12-16 review run

Scenario `tests/scenarios/sun_path.json`, one gshot run, no WARN/TIMEOUT. Clock paused; Sun
`rotation_degrees` per eval: pond 06h (-14, 70.7), 08h (-22, 32), 10h (-38.5, 16), 12h (-55, 0),
15h (-30.25, -24), 18h (-14, -70.7), 21h (-16, 66.7), 00h (-27.4, 26.7); town 08h (-22, 32),
12h (-55, 0), 18h (-14, -70.7). Frames below: what I SEE only.

- 01_pond_0600: dim foggy blue dawn. Angler's shadow is a short dark patch at his feet pointing
  down-screen (toward viewer) and a touch left — not a long morning shadow despite the low sun.
  Stepping-stone rocks at right show shading on their lower-right faces; the willow at top-right
  has a darker ground band along its left side. No clipping or acne visible; the mist washes
  everything out.
- 02_pond_0800: bright morning. Angler's shadow is short and mostly hidden under his body, a
  slight darker smudge extending a little to screen left of his feet. Rocks keep bright tops with
  shaded right faces. No slivers, no acne, nothing clipped.
- 03_pond_1000: brighter still. Angler's shadow: small dark patch under his feet, slightly to
  screen left; still very short. Water sparkles brighter. No shadow artifacts.
- 04_pond_1200: brightest frame. Angler's shadow is a tiny dark sliver directly under him; I do
  NOT see a shadow extending up-screen behind him as the spec's noon note suggests — the card
  seems to sit on its own shadow at this near-vertical angle. Rock island tops bright. Clean.
- 05_pond_1500: warm afternoon light. Angler's shadow now visible extending down-screen and to
  screen right from his feet — first clearly directional shadow of the day. The right-hand rock
  group shows shadows toward the right in the water. Still modest length.
- 06_pond_1800: dim warm dusk. Angler's shadow is a thin line extending to screen right from his
  feet — visible but thin (card-shadow sliver risk). Rocks show slightly darker lower-right faces.
  Fog darkens everything; no clipping or acne.
- 07_pond_2100: night, blue cast, heavy fog. Angler reads as a silhouette; no cast shadows visible
  anywhere in the scene. No acne, no artifacts.
- 08_pond_0000: night, same as 07 — no visible shadows, moonlit blue wash. Clean.
- 09_town_0800: angler on the plaza in front of the house. His shadow is a soft dark patch at his
  feet extending slightly down-screen-left; short. The porch roof casts a broad dark contact band
  across the plaza edge under it (full porch width) and the porch posts darken the ground below
  them; flower planters show small shadows under themselves. No clipping visible.
- 10_town_1200: brighter. Angler's shadow reduced to a small patch under his feet. The porch contact
  band remains. Planters still shadowed beneath. Clean, no acne.
- 11_town_1800: warm low light. CLEAR long thin shadow from the angler: it leaves his feet and runs
  to screen right (east) as a narrow sliver across the grass toward the right planter — this is the
  "thin slivers" risk from the spec showing up in a frame. Planters show small shadows to their
  right. Porch band still dark. No clipping or acne at the frame edges.

Summary of what I see: shadow direction does rotate over the day (dawn patch down-left → noon
under-feet → afternoon/evening toward screen right) and town 18h gives the clearest long shadow.
Recurring trait: the character card's shadow is short/blobby at dawn and noon and thins to a
sliver at 18h (06_pond, 11_town); low-sun frames never show a full-length angler shadow. No
shadow clipping, acne, or missing-shadow artifacts seen in any frame.
