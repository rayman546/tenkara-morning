# Night lighting review — stream2 dusk/night/dawn (2026-12-19)

Scenario `tests/scenarios/night_lighting.json`, run with `GSHOT_FAST=1 tools/gshot`, output in
`.crew-scratch/night-lighting/` (not copied into the repo). Clock paused, weather forced clear,
`blend 1.0`, 1.5 s settle before each shot. All five frames opened.

## 01_stream2_1955_spot — stream2, hour 19.93, angler at (5.72, 1.1, 9.78)

- Scene is a cool blue-teal night: dark navy near bank, dark teal water, dim treeline.
- **Warm spotlight pools: GONE.** The bank and signpost area are uniformly cool/dark; there is no
  orange pool on the near bank and no warm cone anywhere in frame.
- **Angler at the 143724 spot:** a dark figure centre-frame, but visible — hat, vest and tan
  clothing colours come through as a brown/tan dark-lit figure against the navy bank. Not crushed
  to black; readable at this hour despite the dark scene.
- Water glitter: dense field of tiny pale dots across the water band; at this exposure it reads
  as fine sparkle, moderately busy, not blinding.
- **Thick bright vertical bars dominate this frame** (rain-like streaks over the whole frame,
  including the sky). They appear ONLY in frames 01 and 02, not in 03/04/05. They dominate 01/02
  and are far too strong for a forced-`clear` sky: `Weather.set_override("clear")` still shows
  rain-like streaks at 19:55 in stream2 — worth checking whether the weather override/blend
  actually takes effect there.

## 02_stream2_1955_spawn — stream2, hour 19.93, spawn (2.5, 0.25, 5.0)

- Same cool 19:55 light; still **no warm pools** — the old dusk spotlight look is not here either.
- **Angler NOT readable:** near-black navy silhouette, darker than the angler in 01 — clothing
  colours do not come through, only the hat/head outline separates from the ground. This is the
  darkest angler read of the set. A second NPC sprite stands just left, also dark.
- The same **thick bright vertical bars** as in 01 fill the frame (they are absent from 03/04/05);
  same flag: clear-override streaks at 19:55 in stream2.
- Water glitter: same dense pale speckle as 01; consistent, moderately noticeable at this hour.

## 03_stream2_2200 — stream2, hour 22.0, spawn

- Night reads clearly: dark blue-grey banks, dim conifers against a lighter sky band, no warm
  light sources at all, and no vertical bars (unlike 01/02).
- **Angler clearly readable:** hat, skin, olive vest and tan waders all show real colour; a
  long soft shadow extends left across the bank. Not a silhouette.
- **Water glitter:** the most prominent it gets — bright white specks densely cover the water
  band from edge to edge. At night this is busy; the dots are brighter than the angler's own
  highlights and pull the eye. Candidate for a night-side dampening pass (out of scope here).

## 04_stream2_0000 — stream2, hour 0.0, spawn

- Slightly brighter/clearer than 22:00: the angler and far bank read a touch more clearly here;
  banks dark, sky band dim, no warm light, no vertical bars. Unmistakably night and clearly
  darker than the 05:30 frame.
- **Angler readable:** yes — full colour read (hat, vest, waders, face area), shadow visible on
  the bank. The NPC behind is dim but its shape separates from the water.
- Water glitter: dense bright speckle again, equally distracting as 22:00.

## 05_stream2_0530 — stream2, hour 5.5, spawn

- **Dawn is intact and clearly warm:** near bank is warm tan, tree trunks catch warm light and
  the foliage has a warm-lit green-yellow cast; no vertical bars. The background behind the trees
  is dark blue-grey.
- Water is a lighter morning blue; the glitter speckles are still there but dimmer and less
  glaring than at 22:00/00:00 because the water surface itself is brighter.
- Angler reads in warm light with correct colours; NPC visible to the left.

## Answers to the review questions

- **Warm pools at 19:55:** gone in both spot and spawn shots. ✔
- **Angler readable at 19:55 / 22:00 / 00:00:** at the 19:55 spot (01) the angler is dark but
  shows brown/tan clothing — readable. At the 19:55 spawn (02) the angler is a near-black navy
  silhouette — NOT readable, the darkest of the set. Clearly readable at 22:00 and 00:00
  (00:00 slightly brighter on the angler than 22:00).
- **05:30 dawn:** warm bank light present, dawn unchanged/healthy. ✔
- **Night water glitter:** dense and fairly distracting at 22:00/00:00 — the brightest element in
  the night frames; flagged for Topher (out of scope for this pass).