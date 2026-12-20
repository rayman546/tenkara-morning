# DOF review frames — pond drift (144153 angle) vs idle spawn

Scenario: `tests/scenarios/dof_tune.json`, run `GSHOT_FAST=1 tools/gshot ... .crew-scratch/dof-tune/`.
Clean run (no `WARN`/`TIMEOUT`; exit 0). Both frames opened and described below — only what the pixels show.

## 01_pond_drift_144153 (hour 7.44, drift at marsh_edge, HUD shows "Drifting · Marsh Edge · Sakasa Kebari")

- **Far bank / north hill:** the hill is readable well up the slope — the mottled green patches and
  grass/texture clumps resolve across most of the hillside. Softness is mostly a band at the top
  rim/skyline, not a strong mid-to-top melt. There is no tree mass near the skyline in this frame —
  only a thin dark sliver at the right edge of frame.
- **Cattails (left marsh bank):** the cattail stems and brown heads are individually countable and
  in focus; the mud rim and grass edge around the marsh are sharp.
- **Bridge / chair / island:** the plank footbridge, its posts and the camp chair keep crisp
  outlines; the island tufts read clearly.
- **Angler / fly / line:** the angler is crisp — hat, waders, rod all sharp. The line is a clean,
  continuous arc from rod tip down to the orange fly dot on the water; no ripple ring is visible
  around the fly, just the orange dot. The mid-pond water surface (ripples, glints around the
  angler and island) is sharp, and the near/foreground pond water and bank edges are also sharp.
- **Gentle softness:** mid-distance (bank, bridge, cattails, angler) and foreground stay sharp; a
  soft band sits only at the hill's top rim/skyline. No gameplay-relevant detail is hidden.
- **Weather/light:** clear, warm morning light on the west hill; no rain streaks or weather tint
  leaked into the frame.

## 02_pond_idle_spawn (hour 12.0, spawn, HUD shows "Idle · - · Sakasa Kebari")

- **Whole pond readable:** the pond rim is in frame and sharp — mud edge, grassy spits, the
  island-to-lower-right stepping-stone run, the rock island with its boulders, and the cattail
  patch all resolve cleanly. The state ring around the angler is a fairly crisp, thin pale arc
  crossing water and grass.
- **Far bank / north hill:** the far shore band, the wooden footbridge, and the rock/tree island
  area are readable with edges intact. The hills behind are visibly softer than in the drift frame
  — a blurred green gradient with less resolved texture, while frame 1's hill keeps readable
  grass/texture clumps well up the slope. The two frames differ in hill blur strength, not just
  framing.
- **Willow/tree (right):** the trunk/bark is crisp, and the hanging branches/strands are
  individually readable — only slightly soft, not smeared into indistinct vertical streaks.
- **Angler:** crisp at spawn — hat, vest, waders and rod outline all sharp. A thin white line
  curves across the water surface to the angler's right, and the pale arc at his feet is the crisp
  thin state ring described above.
- **Gentle softness:** mid-distance (bridge, island, rim) sharp; hills and horizon are a soft
  gradient, softer than in frame 1; faint softness on the closest grass edge.
- **Weather/light:** clear midday, flat even light, no rain or fog.

## Verdict (pixels only)

Both frames keep the near and mid pond — rim, cattails, bridge, island, angler, fly and line —
readable and crisp, and the near/foreground water and bank are sharp in both. The two frames differ
in far-hill blur strength: in frame 1 the hill's grass/texture clumps stay readable well up the
slope with softness mostly at the top rim/skyline band, while in frame 2 the hill/horizon is a
visibly softer blurred gradient. Frame 2 also softens the closest grass edge slightly more than
frame 1, but nothing gameplay-relevant is hidden in either shot. Neither frame shows the full-scene
"insane" Gaussian melt reported for the 144153 playtest.