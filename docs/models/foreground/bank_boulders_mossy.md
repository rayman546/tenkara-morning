# bank_boulders_mossy — final notes

## Final numbers (bk-final, 2 vision reviews on the final script)
- Tris: **224** (budget 150-1200)
- Materials: **3** — `boulder_rock` (boulder_granite, tile 1.0), `moss` (tex_stream_grass_bank, tile 0.8), `base_stone` (flat 0.08, 0.085, 0.09)
- Bounding box: 2.372 x 1.526 x **1.588 m** (height incl. caps; tallest boulder apex ~1.41 m), 9 parts, 0 detached
- Installed: `game/assets/models/bank_boulders_mossy.glb` (+ `.kit.json`)

## Review history and what each review fixed
- **Review 1 (draft sheet):** `moss_cap_tall` and `moss_cap_mid` floated like hats with a visible gap under them.
  Fix: lowered them (z 1.27 -> 1.20 / 0.74 -> 0.67) and widened ~0.05 m. *This was the wrong direction — see review 3.*
- **Review 2 (draft sheet):** noted a washed-out box-projection patch on cap tops and the mid cap rim poking into
  the tall/mid notch, and **accepted both instead of fixing them — rejected on reviewer request**; they were
  carried into the next rounds and fixed or explicitly accepted there.
- **Review 3 (after reviewer's measurements):** base stones did not overlap their boulders (7-10 cm gaps,
  measured); caps were narrower than their boulders (1.15/0.97/0.74 vs 1.25/1.05/0.85) and buried ~47%, so
  moss was only a sliver of the projected silhouette. Fixes: moved each stone 0.10-0.12 m toward its boulder
  (`stone_base_1` x -0.98 -> -0.88, `_2` y 0.52 -> 0.62, `_3` y -0.18 -> -0.06); raised and widened all caps
  past the boulder footprints (tall 1.35 x 1.20 x 0.55 at z 1.16 — 1.30 overshot the 1.6 m height cap, 1.16
  keeps the cap ~0.17 m proud of the apex with its lower half buried; mid 1.08 x 0.98 x 0.42 at z 0.74 shifted
  x +0.05; low 0.95 x 0.85 x 0.32 at z 0.54). A vertex-level probe (`.crew-scratch` throwaway) confirms every
  stone now intersects its boulder (28/23/20 of 48 verts inside each).
- **Review 4 (final script):** moss tile 0.8 -> 0.6 and normal=False were tried for the washed-out cap-top
  patch; it is the texture's own dry-grass region and persists — **knowingly accepted**: the in-game camera
  looks in at ~13 deg and never samples cap tops from above. Mid cap lowered 0.77 -> 0.74 so its left rim
  buries into the tall boulder's shoulder instead of poking into the notch. `bk-status`: READY.

## In-game frame vs the reference (honest comparison)
`tools/model-shot ... --area stream2 --at "-2.0,0.4,180"` (read
`shots/models/bank_boulders_mossy_stream2.png`): the cluster sits on the gravel left of the angler, grounded
with no float, and the moss caps now read as an actual band — the olive rim overhangs the shoulders and shows
on the camera-facing sides of the tall and low boulders at this shallow camera angle. The tall boulder apex is
~0.8x the angler's height (cluster bounding height 1.59 m incl. caps vs the 1.75 m angler; in-frame perspective
makes it read a little lower), the faceted planes read clearly, and the three-step tall-mid-low silhouette with
notches between the boulders matches the reference's massing. The clear gap from the reference is value: the
reference boulders are dark charcoal with warm dawn rim light, while the granite texture under the strong game
sun renders cream/white here, so the cluster reads bright instead of anchoring as a dark framing mass; the moss
also skews yellow-green rather than the reference's olive. M11's placement/tilt-shift and any later texture
darkening can close that gap; the geometry itself is the reference's shape.