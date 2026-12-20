# Night lighting review — stream2 dusk/night/dawn, r2 (2026-12-19)

Scenario `tests/scenarios/night_lighting.json`, run with `GSHOT_FAST=1 tools/gshot`, output in
`.crew-scratch/night-lighting/` (not copied into the repo). Clock paused; weather override set to
`clear` with a 0.25 s wait so `_process` can reset `blend` on the id change, then `blend` forced to
1.0 and a 1.5 s settle before each shot (r1 bug: override and `blend` set in the same frame). All
five frames opened against r2 `data/daylight.json` (the `run.log` in the output dir is stale from
the r1 run; r2 evidence is the five PNGs themselves).

## 01_stream2_1955_spot — hour 19.93, angler at (5.72, 1.1, 9.78)

- Cool blue-teal night: dark navy near bank and a dark navy mass across the background with
  blurred grey sky patches — no treeline is resolvable at this spot; teal water band below.
- **Rain streaks: ZERO.** The thick vertical bars that dominated r1's 01/02 are completely gone;
  the ordering fix worked.
- **Warm spotlight pools: gone.** The bank and signpost area are uniformly cool/dark — no orange
  pool, no warm cone anywhere in frame.
- Angler at the 143724 spot: dark figure centre-frame, hat and vest outline visible, some brown/tan
  clothing read. Not crushed to pure black, but the dimmest of the three readable-hour frames.
  A small NPC sprite stands by the water at left, also dark.
- Water glitter: a darker teal band with sparse, dim pale speckle; the right half of the water
  is darker still. Fine sparkle, the calmest water read of the set.

## 02_stream2_1955_spawn — hour 19.93, spawn (2.5, 0.25, 5.0)

- Same cool 19:55 light, silhouetted conifers, no weather streaks (**rain: zero, confirmed**),
  no warm pools.
- **Angler NOT readable:** near-black silhouette — darker than 01; only the hat/head and vest
  outline separate from the ground, clothing colours do not come through. Darkest angler read of
  the set.
- Water glitter: noticeably brighter than 01 — distinctly brighter teal water carrying roughly 4×
  more and brighter white speckle; distinctly busier and more eye-catching than 01's darker band.

## 03_stream2_2200 — hour 22.0, spawn

- Clearly night: dark blue-grey banks, dim conifers, a lighter grey-blue sky band, no warm light
  sources anywhere.
- **Angler clearly readable:** hat, skin, vest and waders show real colour; a long, soft-edged
  shadow extends left across the bank (soft penumbra, not a hard cut-out).
- **Verdict: reads as cool night, not too bright.** The scene is dark overall with a blue cast;
  it does NOT read as afternoon. The one hot spot is the water: saturated teal with bright white
  glitter that is more eye-catching than the angler — water glitter is now the brightest element
  in the frame.

## 04_stream2_0000 — hour 0.0, spawn

- Essentially the same palette as 22:00, marginally *brighter* overall (banks and sky a touch
  lighter than 03, as in r1); still a blue-cast night read, no afternoon feel.
- Angler read very close to 03, a touch brighter and more saturated (skin, vest colours); colours
  come through, long soft shadow to the left.
- **Water glitter: effectively identical to 22:00** — the same bright white speckle at the same
  density/brightness (measured ~1600 bright water px in both, same p99.9 ≈ 206); neither frame is
  uniquely the brightest of the night pair.

## 05_stream2_0530 — hour 5.5 dawn, spawn

- Warm dawn: sandy tan bank brightly lit, green conifers, brighter blue water, warm sky gradient.
  Angler fully lit — tan waders, vest and hat all clearly coloured.
- Shadow: still leftward like 03/04, but much fainter and low-contrast against the bright tan
  bank, versus the strong dark shadow in 03/04; shadow sharpness is not comparable between dawn
  and night here.
- **Water glitter vs night:** the dawn water is a brighter blue, and the white speckle is still
  dense and bright — in absolute brightness it looks comparable to 03/04, but against the lighter
  dawn water the contrast is lower, so the glitter reads slightly less glaring at 05:30 than
  against the near-black night water. Dawn is not visibly worse than night here; if glitter gets a
  brightness pass, it should scale down at night too, not only at dawn.

## Summary of the r2 questions

1. Rain in 01/02: **fixed** — zero streaks in both frames after the wait/override ordering fix.
2. Warm spotlight pools at 19:55: **gone** in 01 and 02.
3. 22:00 and 00:00 now **read as cool night**, not too bright / not afternoon-like; angler is
   readable with soft long shadows. The only too-bright element at night is the water glitter
   (brightest thing in 03/04), which 19:55 (01/02) shares at somewhat lower intensity.
4. Dawn 05:30 glitter is comparable in absolute brightness to the night frames but less glaring
   against the brighter water.