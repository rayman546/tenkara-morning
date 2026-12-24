# Look notes: water-rework-r2 re-capture verification

Job "water-r2-frames". Fresh captures on the merged `water-rework-r2` branch (pond-kind wiring a688390,
night sun-gate + moon aim + SSR boost 959d861) for the four brief items: (1) calm pond preset vs
directional stream preset on Heron Reach / Circumference Pond vs stream2; (2) 00:00 night water — sun
speckles gone? moon disc/column clean, no milky halo?; (3) SSR off/on contrast in the walking view;
(4) fish-shadow readability overhead at (-9,-1) across 08/17/00. Nothing in `game/`, `data/` or `tools/`
was touched by this job; only this file was written. Frames are 936×501 (this worktree's Hyprland window
rule), same as the water-all-zones job.

Runs (all `GSHOT_FAST=1`, `GSHOT_TIMEOUT=240`; every run exit 0, no `WARN`/`TIMEOUT` lines; the
`ERROR: … leaked at exit` blocks are the harness's usual Godot shutdown noise, present after every run):

- `tools/two-view reed_marsh -9.0 -1.0 shots/water-rework-r2/reed-wade-h{8,17,0} --hour H --pitch 50 --weather clear`
  (wading spot; walk/mid/fishing each).
- `.crew-scratch/water_r2_capture.py` (walk-only gshot scenarios mirroring two-view's step sequence:
  weather override → hour jump → blend 1.0 → clock paused → teleport → settle → rain/snow restart →
  `set_view_override('walk')` → shot) for: reed_marsh spawn (-5.0, 5.5), circumference_pond spawn
  (-0.5, 4.73), stream2 spawn (2.5, 5.0), stream2 mid-riffle (-3.4, 0.0), each at hours 8/17/0; plus the
  reed_marsh 08:00 SSR A/B (`_look.water_mats[0].set_shader_parameter('ssr_enabled', …)`, walk view).
  "stream2 mid" read as the mid-stream riffle body (x -5..-1.8), not the mid-swing camera view.
- Pixel-diff helpers in `.crew-scratch/` (×8 amplified diff + side-by-side crop of the SSR A/B; 4×
  NEAREST zooms of the overhead water at the wade spot) — scratch only, read for evidence.

Every deliverable PNG below was opened with the image reader; one line per frame. Labels: **TESTED** =
run exited 0 and the frame was opened.

## Frames opened — reed_marsh wading at (-9, -1), two-view (walk/mid/fishing)

- `reed-wade-h8/reed_marsh_walk.png` — TESTED. Low walk view from the west bank: angler mid-shallow,
  legs cut flat at the waterline with a ripple collar; bright teal pond water, fine isotropic ripple
  speckle, white lacy foam collar on the rock shore left; dark vertical bleed under the pier right
  (SSR on); blurred foreground foliage (DOF), intentional. No halo.
- `reed-wade-h8/reed_marsh_mid.png` — TESTED. Water fills the top half; fine streak texture plus white
  speckle; foam streaks around pier posts; islets cast dark soft bleeds. Calm isotropic character.
- `reed-wade-h8/reed_marsh_fishing.png` — TESTED. ~50° overhead: bright teal water, fine streak texture
  + dense white speckle; ripple ring at the legs; foam collar + rock shallows; **one small faint dark
  dash right of the angler near the pier** (fish shadow); the second pier_drop shadow is not cleanly
  separated (pier shadow band + speckle mask it). 4× zoom of the water right of the angler confirms the
  single dash.
- `reed-wade-h17/reed_marsh_walk.png` — TESTED. Dusk: darker teal water, fine bright speckle, warm light
  on reeds/bank; ripple collar at the legs; no halo.
- `reed-wade-h17/reed_marsh_mid.png` — TESTED. Dense fine white shimmer streaks over the surface; islet
  dark bleed; calm character retained.
- `reed-wade-h17/reed_marsh_fishing.png` — TESTED. Overhead dusk: darker teal water + speckle; wade
  ripple rings read strongly; the same small dark dash right of the angler reads slightly better against
  the darker water; second shadow still masked by the pier shadow band.
- `reed-wade-h0/reed_marsh_walk.png` — TESTED. Night: dark slate-teal water, **no uniform white speckle
  field** (r1's speckle scatter is gone); ripple rings at the legs; foam collar; warm lantern bleed left;
  **no moon disc or column in frame**; no milky halo.
- `reed-wade-h0/reed_marsh_mid.png` — TESTED. Night mid: same clean dark surface, slightly brighter patch
  near the lantern post; no disc/column; no halo.
- `reed-wade-h0/reed_marsh_fishing.png` — TESTED. Night overhead: near-black water; ripple rings + foam
  collar read; **fish shadows not visible**; no moon patch in frame; no halo. 4× zoom shows no shadow
  shapes.

## Frames opened — reed_marsh spawn walk (-5.0, 5.5)

- `reed-spawn-h8/reed_marsh_walk.png` — TESTED. Bright teal pond, dense fine white speckle, isotropic
  ripple texture; pier, reed islets, treeline, lantern post; calm pond surface; no flat slab.
- `reed-spawn-h17/reed_marsh_walk.png` — TESTED. Dusk: deeper teal water, speckle retained, warm orange
  light on bank/reeds.
- `reed-spawn-h0/reed_marsh_walk.png` — TESTED. Night: dark water, **speckle field gone**; white foam arc
  along the near shore; warm lantern bleed left; no moon disc/column in this view; no halo.

## Frames opened — circumference_pond spawn walk (-0.5, 4.73)

- `circ-spawn-h8/circumference_pond_walk.png` — TESTED. Bright teal round pond, dense fine speckle,
  isotropic ripples; stepping stones, bridge, pier read; calm surface.
- `circ-spawn-h17/circumference_pond_walk.png` — TESTED. Darker teal pond, speckle retained, warm bridge/
  bank light.
- `circ-spawn-h0/circumference_pond_walk.png` — TESTED. Night: dark pond, **no white speckle field**;
  a **faint stippled pale bright patch over the right half of the pond** — reads as the moon shimmer/
  column region aimed across the water, not a crisp disc; warm lantern bleed left; **no milky halo**.

## Frames opened — stream2 spawn walk (2.5, 5.0)

- `stream2-spawn-h8/stream2_walk.png` — TESTED. Pale blue-grey water band with dense white speckle and
  faint diagonal streaking; old_ranger NPC beside the angler; dark cliff wall behind.
- `stream2-spawn-h17/stream2_walk.png` — TESTED. Dusk: same pale speckled band, bank dark.
- `stream2-spawn-h0/stream2_walk.png` — TESTED. Night: dark band, **speckle nearly gone** (very sparse),
  faint diagonal streak lines left; no halo.

## Frames opened — stream2 mid-riffle walk (-3.4, 0.0)

- `stream2-mid-h8/stream2_walk.png` — TESTED. Angler in the riffle shallows; water shows **directional
  diagonal flow streaks** (denser left half) plus speckle — clearly different surface character from the
  pond zones' isotropic ripples.
- `stream2-mid-h17/stream2_walk.png` — TESTED. Dusk: directional streaks + dense speckle; relief clearly
  directional.
- `stream2-mid-h0/stream2_walk.png` — TESTED. Night: dark water, no speckle field; ripple ring at the
  legs; pale foam line along the right bank; no halo.

## Frames opened — SSR A/B (reed_marsh spawn, walk view, 08:00)

- `ssr-ab/reed_marsh_walk_ssr_off.png` — TESTED. Pale teal water, uniform fine speckle; islets, treeline
  and pier **not** mirrored; surface reads flat-ish.
- `ssr-ab/reed_marsh_walk_ssr_on.png` — TESTED. Water deepens slightly to a richer blue; soft dark bleeds
  under the islets, the far treeline and the pier underside; the ×8 amplified pixel diff is confined to
  the water band (mean |Δ| ≈ 1.8/255 over the water rows, p99 ≈ 40) and includes the region under the
  angler (his reflection), so the change is real and water-local, soft-Octopath, not mirror-bright.
  Clearly present but subtle in absolute terms.

## What the frames say, per the four brief items

1. **Calm pond vs directional stream — now genuinely different.** reed_marsh (Heron Reach) and
   circumference_pond read as calm isotropic speckle/ripple surfaces with lacy shore collars at all three
   hours; stream2 reads directional (diagonal downstream-stretched streaks, denser/sparser by body) at
   spawn and mid, all hours. Code fact backing the frames: `_build_waters` now reads `waters[].kind`
   (a688390) and both pond zones carry `kind: "pond"`, so they get the pond preset (flow_speed 0,
   isotropic wave normals, pond roughness/foam) while stream2 keeps the stream preset — the r1 "half-
   wired" gap is closed.
2. **00:00 night water.** The uniform white sun-speckle field is **gone in all three zones** (sun
   sparkle/sun-band gated by `sun_gate = 1 - moon_glow`); night surfaces are clean dark water. The moon
   still does not read as a crisp disc anywhere: circumference_pond's walk view shows a faint stippled
   pale patch (moon shimmer/column region) over the pond's right half; reed_marsh and stream2 walk views
   have no moon patch in frame at all. **No milky halo in any night frame** — the glow cap holds. Net:
   speckles fixed (was the r1 top gap), moon improved-but-not-legible (patch, not disc/column).
3. **SSR off vs on.** Yes, visible: the on frame deepens the water and lays soft dark bleeds under
   islets/treeline/pier plus a reflection under the angler; the ×8 diff confirms the change is water-band
   local. Readable as soft Octopath bleeds rather than crisp mirrors — appropriate to the 5.6 "never
   mirror-bright" rule, and a clear step up from r1's barely-there effect (pond ssr strength now 0.85).
4. **Fish-shadow readability overhead at (-9,-1).** 08:00: one small faint dark dash right of the wading
   angler reads (the pier_drop pair; the second shadow stays masked by the pier shadow band and the day
   speckle); 17:00: the same dash reads slightly better on the darker water; 00:00: shadows not visible
   (near-black water), only ripple rings and foam read. Same ordering as r1, but the daytime pair is
   less cleanly readable here than r1 claimed — the dense day glitter competes with the shadows.

## Remaining gaps (for the next job; none applied here)

- Night moon still reads as a faint stippled patch at best (circumference_pond), never a clean disc/
  column; consider tightening `water_moon_column_*`/damping the stipple, or accept as "moonlit sheen".
- Day glitter density (speckle) competes with fish-shadow readability overhead; consider gating
  `water_glitter_strength` slightly down over shadow lanes or in the fishing view.
- SSR bleeds are soft by design; if Topher wants crisper islet/pier reflections in the walk view, that is
  a data-only nudge (`water_ssr_strength_pond`, `water_ssr_tint`).

Frame inventory (23 deliverable PNGs, all opened): `shots/water-rework-r2/reed-wade-h{8,17,0}/reed_marsh_
{walk,mid,fishing}.png` (9), `reed-spawn-h{8,17,0}/reed_marsh_walk.png` (3), `circ-spawn-h{8,17,0}/
circumference_pond_walk.png` (3), `stream2-spawn-h{8,17,0}/stream2_walk.png` (3), `stream2-mid-h{8,17,0}/
stream2_walk.png` (3), `ssr-ab/reed_marsh_walk_ssr_{off,on}.png` (2). `shots/` is never committed;
scenario/zoom/diff scratch files live in `.crew-scratch/`.