# DOF review frames — pond drift (144153 angle) vs idle spawn

Scenario: `tests/scenarios/dof_tune.json`, run `GSHOT_FAST=1 tools/gshot ... .crew-scratch/dof-tune/`.
Clean run (no `WARN`/`TIMEOUT`; exit 0). Both frames opened and described below — only what the pixels show.

## 01_pond_drift_144153 (hour 7.44, drift at marsh_edge, HUD shows "Drifting · Marsh Edge")

- **Far bank / north hill:** the lower hillside is readable — mottled green patches and texture
  clumps resolve, and the far-rim treeline band is a legible shape. However, the upper third of the
  hill and the skyline do not resolve: above roughly the crest of the mid-ground grass slope,
  detail melts into a broad, smooth, light-green smudge with no distinct texture, and the tree mass
  near the skyline is a soft blob. The blur band runs from about the hill's mid-slope upward to the
  top of frame; it is strong there, not a gentle haze.
- **Cattails (left marsh bank):** the cattail stems and brown heads are individually countable and
  in focus; the mud rim and grass edge around the marsh are sharp.
- **Bridge / chair / island:** the plank footbridge, its posts and the camp chair keep crisp
  outlines; the island tufts read clearly.
- **Angler / fly / line:** the angler is crisp — hat, waders, rod all sharp. The line is a clean,
  continuous arc from rod tip down to the fly dot on the water; the orange fly and its ripple ring
  are sharp. The mid-pond water surface (ripples, glints around the angler and island) is sharp;
  toward the near/foreground edges of the pond the water texture softens noticeably.
- **Gentle softness:** the mid-distance (bank, bridge, cattails, angler) stays sharp, but the far
  upper hill/horizon carries a distinct softening band as described above; the closest foreground
  bank edges are also slightly soft. No gameplay-relevant detail is hidden.
- **Weather/light:** clear, warm morning light on the west hill; no rain streaks or weather tint
  leaked into the frame.

## 02_pond_idle_spawn (hour 12.0, spawn, HUD shows "Idle · Sakasa Kebari")

- **Whole pond readable:** the pond rim is in frame and sharp — mud edge, grassy spits, the
  island-to-lower-right stepping-stone run, the rock island with its boulders, and the cattail
  patch all resolve cleanly. The state ring around the angler is a faint, soft, wide pale circle
  on the ground, not a crisp thin arc.
- **Far bank / north hill:** the far shore band, the wooden footbridge, and the rock/tree island
  area are readable with edges intact. The hills behind are a soft green gradient — the blur over
  the hills and horizon is of similar strength to the drift frame; the two frames differ in framing,
  not in hill/horizon blur strength.
- **Willow/tree (right):** the lower trunk and roots are fairly crisp; the upper trunk and the
  hanging branch mass are out of focus and smeared — the strands read as soft vertical streaks,
  not individually resolved branches.
- **Angler:** crisp at spawn — hat, vest, waders and rod outline all sharp. A thin white line
  curves across the water surface to the angler's right, and the pale ring at his feet is the
  soft state ring described above.
- **Gentle softness:** tilt-shift gradient — mid-distance (bridge, island, rim) sharp, hills and
  horizon soft, faint softness on the closest grass edge and on the right-foreground tree's upper
  mass.
- **Weather/light:** clear midday, flat even light, no rain or fog.

## Verdict (pixels only)

Both frames keep the near and mid pond — rim, cattails, bridge, island, angler, fly and line —
readable and crisp. In both frames the upper north hill/horizon falls into a similar-strength soft
smudge band (framing differs, blur strength does not), and in frame 2 the right tree's upper mass
is soft. Neither frame shows the full-scene "insane" Gaussian melt reported for the 144153
playtest, but the far-hill readability is a gradient (sharp below mid-slope, smeared above), not
"clear up to the skyline" in both shots.