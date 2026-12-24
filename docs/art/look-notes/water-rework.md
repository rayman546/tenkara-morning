# Look notes: water rework proof frames (water-proof-frames)

Job "water-proof-frames". Proof captures per `docs/design/2026-12-23-water-rework-design.md` §6 on the
two proof zones: **reed_marsh (Heron Reach, calm pond + fish shadows)** and **stream2 (flowing stream)**,
at 08:00 / 17:00 / 00:00, in the low walking view and the ~50° overhead fishing view, plus an
`ssr_enabled` false/true A/B at 08:00 and 00:00. Nothing in `game/`, `data/` or `tools/` was touched by
this job; only this file was written.

Runs (all `GSHOT_FAST=1`, every gshot/two-view exit 0, no `WARN`/`TIMEOUT` lines; the `ERROR: Pages in
use exist at exit …` blocks are the harness's usual Godot shutdown-leak noise, present on every run and
after the screenshots are saved):

- `tools/two-view reed_marsh -5.0 5.5 shots/water-proof-frames/reed-marsh-h{8,17,0} --hour H --pitch 50 --weather clear`
- `tools/two-view stream2 2.5 5.0 shots/water-proof-frames/stream2-h{8,17,0} --hour H --pitch 50 --weather clear`
  (stream2 has no `camera.fishing` in its area data, so `--pitch 50` supplies the ~50° overhead view.)
- `tools/gshot .crew-scratch/water_proof_ssr_{reed,stream}.json shots/water-proof-frames/ssr-ab` —
  walk view, hour 8 then 0, `ssr_enabled` toggled per registered water material via eval
  (`_look.water_mats[i].set_shader_parameter('ssr_enabled', …)`; reed_marsh registers 1 material,
  stream2 registers 3).
- `tools/gshot .crew-scratch/water_proof_shadows.json shots/water-proof-frames/shadows` — reed_marsh,
  angler teleported to (-9, -1) (wading in the shallows beside the `pier_drop`/`marsh_edge` lanes),
  walk frame at 08:00 then fishing frames at 08/17/00. The spawn-point fishing frames never contained
  the shadow lanes, so this run places the angler where the shadows actually are. EVAL of
  `Fishing.shadows.shadows()` at run start listed 13 visible shadows; `pier_drop` holds two at
  (-6.15, -0.07) and (-6.90, -0.04), ~3 m from the wading angler.

Every PNG below was opened with the image reader; one line per frame. Labels: **TESTED** = run exited 0
and the frame was opened.

## Frames opened — reed_marsh (Heron Reach), two-view at (-5, 5.5)

- `reed-marsh-h8/reed_marsh_walk.png` — TESTED. Low walk view: pier centre, reed islets, lantern post
  left. Water is a bright teal band with fine isotropic ripple texture and white lacy foam collars at
  the shore and islet rims; no flat slab. No obvious mirrored objects at this distance.
- `reed-marsh-h8/reed_marsh_mid.png` — TESTED. Mid-swing: water fills the top 60%; ripple streaks plus
  white foam streaks around the pier posts and islets; islets cast dark soft bleeds on the surface.
- `reed-marsh-h8/reed_marsh_fishing.png` — TESTED. ~50° overhead: angler on the south bank, pier above
  him, water only a top band; ripple texture reads, **no fish shadows in frame** (lanes are farther
  north — see the dedicated shadow run below).
- `reed-marsh-h17/reed_marsh_walk.png` — TESTED. Dusk: water darkens to deep teal, fine bright glitter
  streaks across the surface, warm orange light on reeds/bank; lantern post lit; faint darker bleed
  under the pier.
- `reed-marsh-h17/reed_marsh_mid.png` — TESTED. Dusk mid view: dense fine white shimmer streaks over the
  whole surface; no moon yet (moon_glow 0 at 17:00 per data/daylight.json).
- `reed-marsh-h17/reed_marsh_fishing.png` — TESTED. Overhead dusk: water band shows fine white speckle
  glitter; reach arc visible; no shadows in frame at this spot.
- `reed-marsh-h0/reed_marsh_walk.png` — TESTED. Night: water a dark slate-teal with **uniform scattered
  white speckles across the whole surface**; lantern glow left; pier dim; **no readable moon disc or
  column**, and no milky halo either.
- `reed-marsh-h0/reed_marsh_mid.png` — TESTED. Night mid: same uniform speckle field; slightly brighter
  patch near the lantern post; no disc/column.
- `reed-marsh-h0/reed_marsh_fishing.png` — TESTED. Night overhead: top water band dark with speckles;
  no shadows in frame at this spot; no halo.

## Frames opened — stream2, two-view at (2.5, 5.0)

- `stream2-h8/stream2_walk.png` — TESTED. Walk view from the gravel spit (old_ranger NPC beside the
  angler, "E talk" prompt): water a mid band, pale blue-grey with dense white speckle and faint
  diagonal streaking; cliff wall behind dark.
- `stream2-h8/stream2_mid.png` — TESTED. Mid: water fills top half with clear **diagonal downstream-
  stretched flow streaks** and a brighter shimmer patch right; pale foam-ish band at the left step edge.
  Distinctly different surface character from reed_marsh's isotropic ripples.
- `stream2-h8/stream2_fishing.png` — TESTED. Overhead: water band top shows stretched diagonal streaks;
  large pale gravel flat mid-frame. stream2 area data has no `fish_shadows`, so none expected here.
- `stream2-h17/stream2_walk.png` — TESTED. Dusk: pale blue-grey water band, dense speckle; bank dark.
- `stream2-h17/stream2_mid.png` — TESTED. Dusk mid: diagonal flow streaks + dense white shimmer right
  half; surface relief clearly directional.
- `stream2-h17/stream2_fishing.png` — TESTED. Overhead dusk: stretched streak texture reads on the
  water band.
- `stream2-h0/stream2_walk.png` — TESTED. Night: dark water band, sparse uniform speckle; no
  disc/column; no halo.
- `stream2-h0/stream2_mid.png` — TESTED. Night mid: dark slate water, sparse speckles, faint diagonal
  streak lines; no halo.
- `stream2-h0/stream2_fishing.png` — TESTED. Night overhead: top band dark with speckle + faint
  diagonal streaks; no halo.

## Frames opened — SSR A/B (walk view, `ssr_enabled` off vs on)

- `ssr-ab/reed_marsh_walk_ssr_off_08.png` — TESTED. Water pale, uniform ripple speckle; islets and
  treeline **not** mirrored; surface reads flat-ish.
- `ssr-ab/reed_marsh_walk_ssr_on_08.png` — TESTED. Water deepens to a richer blue; islets mirror as
  soft dark teal bleeds below them, treeline darkens the far water, pier gets a dark underside bleed.
  Clear, working rippled SSR at 08:00 on the pond zone.
- `ssr-ab/reed_marsh_walk_ssr_off_00.png` — TESTED. Night, off: flat dark speckled surface.
- `ssr-ab/reed_marsh_walk_ssr_on_00.png` — TESTED. Night, on: subtle but present — darker bleed under
  the pier and islets, marginally deeper water tone; **no milky blown-out halo** under AgX.
- `ssr-ab/stream2_walk_ssr_off_08.png` — TESTED. Pale speckled surface, no NPC/bank mirroring.
- `ssr-ab/stream2_walk_ssr_on_08.png` — TESTED. Slightly deeper teal; faint dark vertical bleed under
  the NPC; bank edge reflects faintly. SSR effect on the stream is present but much subtler than the
  pond's (stream ssr strength is 0.3 vs pond 0.55 in data/look.json).
- `ssr-ab/stream2_walk_ssr_off_00.png` — TESTED. Night, off: flat dark speckle.
- `ssr-ab/stream2_walk_ssr_on_00.png` — TESTED. Night, on: barely-there deepening; no halo.

## Frames opened — fish shadows / wading (reed_marsh at (-9, -1), wading)

- `shadows/reed_marsh_wade_walk_08.png` — TESTED. Low walk view from the west bank: angler stands
  mid-shallow, legs cut flat at the waterline; white lacy foam collar hugs the rock shore left; dark
  vertical bleed under the pier right; blurred foreground foliage (DOF) frames the shot — intentional,
  not an artifact. No doubled sprite, no foreground warp.
- `shadows/reed_marsh_shadow_fishing_08.png` — TESTED. Overhead 08:00: **two dark elongated fish
  shadows readable** right of the wading angler against the bright teal water (pier_drop pair); faint
  ripple ring at his legs; foam collar + rock shallows read well; pier underside bleed. Shadows are
  subtle but unmistakable at this hour.
- `shadows/reed_marsh_shadow_fishing_17.png` — TESTED. Overhead 17:00: water darker teal with shimmer;
  the same two shadows still read as dark shapes right of the angler; concentric wade ripple rings
  clearly visible around the legs; foam collar bright along the shore.
- `shadows/reed_marsh_shadow_fishing_00.png` — TESTED. Overhead 00:00: water near-black; the wade
  ripple rings read strongly, the foam collar reads, but **the fish shadows mostly disappear into the
  dark water** (shadow alpha is `0.7 * night` over an already dark surface). Acceptable-for-night, but
  the weakest of the three hours.

## What the frames say, per the six brief items

1. **Pond vs stream motion/relief.** stream2 reads directional: diagonal downstream-stretched streaks
   in mid/fishing views at all three hours, plus brighter shimmer patches. reed_marsh reads isotropic
   fine ripples with steadier speckle and lacy shore collars. **Caveat (code fact, not frames):**
   `AreaBase._build_waters()` (`game/scripts/area_base.gd:3711`) hard-codes
   `SceneLook.water_material(color, "stream")` for every `waters[]` body, and reed_marsh has no
   `water_shape: "pond"`, so Heron Reach currently never receives the `pond` preset — the calm/flowing
   difference visible in the frames comes from body size/colour and glitter, not from the kind presets.
   The design's "two distinct surface modes" is therefore only half-wired (see §6).
2. **Moon at 00:00.** `data/daylight.json` `moon_glow` is 1.0 at 00:00 and `SceneLook.apply_daylight`
   pushes it (scene_look.gd:753-758), and the night water is **not** a flat dark slab — but what renders
   is a uniform scatter of white shimmer speckles across the whole surface in both zones. **No readable
   moon disc on the pond and no shimmer column on the stream in any captured frame** (walk, mid and
   fishing). The good news the brief asked about: **no blown-out milky halo** under AgX anywhere — the
   glow cap holds. The moon reflection currently reads as noise, not as a moon.
3. **Rippled reflections.** SSR on/off A/B: on reed_marsh at 08:00 the islets, treeline and pier mirror
   as soft dark bleeds and the water deepens — real, Octopath-soft, not mirror-bright. On stream2 the
   effect is much subtler (faint NPC bleed, faint bank darkening). At 00:00 both are subtle; the lantern
   warm bleed is barely readable. The angler's own reflection is not visible in any frame (thin sprite,
   and at the wading spot the ripple ring hides the waterline). Pier and reeds reflect; lanterns only
   faintly.
4. **Fish-shadow readability, overhead, all 3 hours.** 08:00 TESTED-readable, 17:00 TESTED-readable,
   00:00 low (shadows merge into near-black water; ripple rings and foam read better than the shadows).
   Note the spawn-point fishing frames contain no shadows at all because the lanes sit 5-10 m north of
   the spawn; the readable frames come from the (-9, -1) wading run.
5. **Wading / reverse-Z.** Legs cut flat at the waterline with a ripple collar (08/17) and clear
   concentric rings (00:00); no doubled angler, no foreground warp, no depth self-masking, no NaN
   flashes in any of the 30 frames. The opaque water plane still hides the submerged legs (unchanged
   behaviour, noted in m12-wading.md).
6. **Recommended `data/look.json` / data tweaks for the next job** (none applied here):
   - `water_moon_column_strength` 0.3 → ~0.55 and `water_moon_disc_cos_pond` 0.995 → ~0.999 so a disc/
     column actually reads at 00:00; simultaneously damp the whole-surface night speckle (glitter is
     what currently eats the column) — e.g. gate glitter by `moon_glow` or drop
     `water_glitter_strength` 2.6 at night — otherwise the column will stay buried in noise.
   - `water_ssr_strength_stream` 0.3 → ~0.38-0.42 so stream2 reflections (NPC, banks) read at least
     half as clearly as the pond's.
   - Wire the pond preset for Heron Reach: give `waters[]` bodies an optional `"kind"` read in
     `_build_waters` (or `water_shape: "pond"` on reed_marsh) so `reed_marsh` gets `pond_*` tunables;
     until then the design's calm/stream split is data-inert on this zone.
   - No change recommended for foam/caustics/depth: collars read lacy and soft, no razor shoreline,
     no halo, no blowout.

Frame inventory (30 files, all opened): `shots/water-proof-frames/reed-marsh-h{8,17,0}/reed_marsh_{walk,mid,fishing}.png`
(9), `shots/water-proof-frames/stream2-h{8,17,0}/stream2_{walk,mid,fishing}.png` (9),
`shots/water-proof-frames/ssr-ab/{reed_marsh,stream2}_walk_ssr_{off,on}_{08,00}.png` (8),
`shots/water-proof-frames/shadows/reed_marsh_{wade_walk_08,shadow_fishing_08,shadow_fishing_17,shadow_fishing_00}.png` (4).
`shots/` is never committed; scenario JSONs for the two custom runs live in `.crew-scratch/`.