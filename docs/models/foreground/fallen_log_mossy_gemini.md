# Tenkara Morning 3D Asset Spec: Fallen Mossy Cedar Log

> **Handoff note for Claude Code:** Spec only (no code). Review against `~/Games/blender-assets/README.md` and `~/Games/blender-assets/docs/PI-PROMPT-modeling.md`, then turn into a step-by-step brief for Qwen4.

## 1. Summary, Identity and Workflow
- **Asset name:** `fallen_log_mossy`
- **Role:** Foreground framing prop. Placed across one bottom corner of the frame, 2–4 m in front of the camera and angled ~30° into the scene to lead the eye toward the stream. Frequently cropped at one edge and softened by tilt-shift depth of field—bold silhouette and color-block separation take priority over fine detail.
- **Blendkit category:** `large_prop` (longest side 0.5–3.0 m, max 4000 tris, max 4 materials)
- **Target command:** `bk-start large_prop fallen_log_mossy fallen_log_mossy`
- **Required review passes (`bk-status` READY):** `2`
- **Deterministic random seed(s):** `4210` (optional variant B: `4211`)

## 2. Scale, Orientation and Budgets
- **Dimensions (W × D × H in metres):** `2.95 m × 0.59 m × 0.58 m` (trunk ~`2.80 m` long, `0.45 m` diameter; reference: angler = `1.75 m`)
- **Orientation and origin:** Blender `+Z` up, log runs along `X`; origin `(0, 0, 0)` at the ground point (`Z = 0`) directly under the log's middle. Forward `+Y` (camera-facing side is `-Y` in local space before scene rotation).
- **Triangle budget:** `430–750` tris (well below the `4000` `large_prop` cap)
- **Material count:** `4` (max 4)
- **Geometry rules:** Chunky, flat-shaded facets only (no smooth shading, no subdivision). Polygonal trunk uses **8 sides**; branches and mushrooms use **6 sides**; splinters use **5 sides**. Omit all detail smaller than `0.03 m` (3 cm).
- **Grounding & contact:** Underside rests on `Z = 0.00 m` at **3 contact points** (west root-flare end, broad center belly, and east tapered end) plus 2 grounded root buttresses. Every child part is embedded `0.03–0.14 m` into the trunk or moss—zero floating geometry.
- **Transform conventions:** All rotations in **DEGREES** `(Rx, Ry, Rz)`. Cylinders are centered on their listed position along their length; rotating `Ry = 90°` aligns a vertical cylinder along `X`.

## 3. Part Breakdown (Metres & Degrees)

| Part | Size (m) | Position `(X, Y, Z)` (m) | Rotation `(Rx, Ry, Rz)` (deg) | Suggested blendkit primitive | Placement / Contact Notes |
|---|---|---|---|---|---|
| `trunk_west_root` | `Ø 0.47 × L 0.95` (8 sides) | `(-0.88, -0.02, 0.235)` | `(0°, 91°, 3°)` | `cyl` | Spans `X = -1.355` to `-0.405`. Underside touches `Z = 0` at west end (Contact #1). |
| `trunk_mid` | `Ø 0.45 × L 1.00` (8 sides) | `(0.00, 0.00, 0.225)` | `(0°, 90°, 0°)` | `cyl` | Spans `X = -0.50` to `+0.50`, overlapping neighbors by ~`0.095 m`. Underside rests flat on `Z = 0` (Contact #2). |
| `trunk_east_cut` | `Ø 0.43 × L 0.95` (8 sides) | `(0.88, 0.02, 0.215)` | `(0°, 89°, -3°)` | `cyl` | Spans `X = +0.405` to `+1.355`. Slight taper; underside touches `Z = 0` at east end (Contact #3). |
| `root_buttress_front` | `0.36 × 0.16 × 0.26` | `(-1.26, -0.18, 0.13)` | `(14°, -12°, -28°)` | `box` / `prism` | Anchors camera-facing `-Y` root flare into `trunk_west_root` and down to `Z = 0`. |
| `root_buttress_back` | `0.34 × 0.16 × 0.24` | `(-1.24, 0.17, 0.12)` | `(-12°, -10°, 24°)` | `box` / `prism` | Anchors far-side `+Y` root flare into `trunk_west_root` and down to `Z = 0`. |
| `splinter_upper` | `Ø 0.14→0.04 × L 0.34` (5 sides) | `(-1.42, -0.04, 0.34)` | `(8°, 76°, 10°)` | `cyl` (tapered) | Jagged upper break; embedded `0.14 m` into `trunk_west_root`, tip reaches `X ≈ -1.58 m`. |
| `splinter_lower` | `Ø 0.12→0.04 × L 0.28` (5 sides) | `(-1.40, 0.08, 0.18)` | `(-10°, 98°, -12°)` | `cyl` (tapered) | Secondary jagged break; embedded `0.12 m` into `trunk_west_root`. |
| `break_core_west` | `Ø 0.38 × L 0.06` (8 sides) | `(-1.34, -0.02, 0.235)` | `(0°, 91°, 3°)` | `cyl` | Exposed inner wood inside the broken west stub (`mat_inner_wood`). |
| `cut_end_face` | `Ø 0.37 × L 0.06` (8 sides) | `(1.34, 0.02, 0.215)` | `(0°, 89°, -3°)` | `cyl` | Sawn/rotted east end face, flush-proud `0.015 m` inside the bark rim (`mat_inner_wood`). |
| `branch_stub_front` | `Ø 0.13→0.08 × L 0.42` (6 sides) | `(-0.32, -0.18, 0.36)` | `(42°, 62°, -22°)` | `cyl` (tapered) | Embedded `0.14 m` into trunk; juts up and toward `-Y` to break the top silhouette. |
| `branch_stub_back` | `Ø 0.11→0.07 × L 0.36` (6 sides) | `(0.52, 0.16, 0.34)` | `(-38°, 115°, 18°)` | `cyl` (tapered) | Embedded `0.12 m` into trunk; angles up and toward `+X/+Y` for asymmetric balance. |
| `moss_pad_west` | `0.78 × 0.36 × 0.08` | `(-0.62, -0.01, 0.44)` | `(4°, 2°, 3°)` | `box` / `loft` | Chunky moss cap over top third of west/mid trunk; embedded `0.05 m` into bark. |
| `moss_pad_center` | `0.86 × 0.38 × 0.09` | `(0.05, 0.01, 0.435)` | `(-6°, 0°, -2°)` | `box` / `loft` | Main center moss blanket draping slightly toward `-Y` camera side; embedded `0.05 m`. |
| `moss_pad_east` | `0.62 × 0.32 × 0.07` | `(0.74, 0.02, 0.415)` | `(5°, -2°, -4°)` | `box` / `loft` | Tapers off before the east cut end so bark and inner wood stay readable. |
| `fern_sprig_west` | `3 × (0.20 × 0.07 × 0.03)` | `(-0.54, 0.04, 0.47)` | Fronds: `(25°, -20°, 15°)`; `(-20°, -15°, 130°)`; `(18°, 22°, -110°)` | `prism` / `clone` | 3 chunky diamond fronds fanned from a shared stem base embedded `0.03 m` in `moss_pad_west`. |
| `fern_sprig_east` | `3 × (0.20 × 0.07 × 0.03)` | `(0.42, -0.05, 0.46)` | Fronds: `(22°, 18°, -30°)`; `(-24°, 12°, 95°)`; `(15°, -25°, -145°)` | `prism` / `clone` | 3 chunky diamond fronds embedded `0.03 m` between `moss_pad_center` and `moss_pad_east`. |
| `mushroom_cluster` | `Ø 0.12×0.035`, `Ø 0.09×0.03`, `Ø 0.07×0.03` (6 sides) | `(0.14, -0.22, 0.28)`, `(0.21, -0.21, 0.23)`, `(0.07, -0.22, 0.24)` | `(6°, -4°, -12°)`; `(8°, 5°, -20°)`; `(4°, -8°, 5°)` | `cyl` | 3 staggered bracket/shelf caps embedded `0.03–0.04 m` into the camera-facing `-Y` bark shoulder. |

## 4. Surface and Texture Plan
- **Surface route:** Mixed (existing blendkit textures + flat RGBs; box-projected UVs via `mat_tex(..., tile=...)` for ~32 texels/m uniformity).
- **Materials (4 of 4):**
  1. `mat_cedar_bark` — **Existing texture `cedar_bark_hd2d`** — `tile=1.0` m — Applied to `trunk_*`, `root_buttress_*`, `splinter_*`, and `branch_stub_*`. Matches the game's cedar trees; apply subtle `wear` vertex-color darkening along `Z = 0` ground contact.
  2. `mat_moss` — **Existing texture `tex_stream_grass_bank`** — `tile=0.75` m — Applied to `moss_pad_*` and `fern_sprig_*`. Ties the log's moss blanket directly into the riverbank palette.
  3. `mat_inner_wood` — **Flat RGB `#B57C4C` (`(181, 124, 76)` / linear `(0.71, 0.49, 0.30)`)** — No tiling — Applied to `cut_end_face` and `break_core_west`. Warm cedar heartwood catches dawn sunlight and separates the cut end from the dark bark.
  4. `mat_mushroom` — **Flat RGB `#DEC9A4` (`(222, 201, 164)` / linear `(0.87, 0.79, 0.64)`)** — No tiling — Applied to `mushroom_cluster`. High-value warm cream accent that reads cleanly even under foreground depth-of-field blur.

### Pre-Crew AI Texture Batch (Required BEFORE/AFTER Qwen4 Run)
- **None.** All textures reuse existing project assets (`cedar_bark_hd2d`, `tex_stream_grass_bank`) paired with flat RGBs. No `bk-tex make/batch` run is required.

## 5. Silhouette Notes (Foreground Framing & DOF)
- **Asymmetric ends:** The `-X` end reads as a wide, flared, jagged break (`root_buttress_*` + `splinter_*`), while the `+X` end terminates in a clean, warm flat-cut face (`cut_end_face`). Even if one end is cropped by the bottom corner of the viewport, the visible half still reads unmistakably as a fallen cedar trunk.
- **Broken upper profile:** The two opposing branch stubs (`branch_stub_front`, `branch_stub_back`) and the two fanned fern clusters interrupt the long horizontal line so the log never reads as a plain cylinder when blurred by foreground bokeh.
- **Value separation at 31° pitch:** From the elevated 3/4 camera, the green moss blanket owns the top third, dark reddish-brown cedar bark frames the lower two-thirds, and the pale cream shelf mushrooms plus warm heartwood end provide crisp warm-dawn catchlights.

## 6. In-Game Placement and Variants
- **Area:** `stream` (reusable at `pond` foreground edges)
- **Rough location:** Bottom-left or bottom-right foreground bank, 2–4 m in front of the camera, rotated ~`30°` in yaw so the trunk axis points diagonally toward the stream channel.
- **Copies / variants:** 1 primary hero prop (`seed 4210`). Optional flipped/mirrored placement (`180°` yaw + slight scale `0.9–1.05`) covers both screen corners without needing a second mesh.

## 7. Reference Images
- None yet.

## 8. 3-Point Self-Review Checklist
1. **Silhouette & Grounding Check:** Inspect the 6-view sheet from front (`-Y`) and 3/4 overhead—do the 2 branch stubs, jagged west splinters, and root buttresses break up the cylinder profile cleanly, and does the underside meet `Z = 0` at 2+ points with zero floating moss, ferns, or mushrooms?
2. **Scale, Facets & Budget Check:** Confirm total bounds stay within `0.5–3.0 m` (longest side ~`2.95 m`), trunk uses `<= 8` sides with crisp flat shading (no smooth normals, no parts `< 0.03 m`), tri count is well under `4000`, and material count is `<= 4`.
3. **Foreground DOF Readability Check:** Squint at the 3/4 view (simulating tilt-shift blur)—do the moss top third (`tex_stream_grass_bank`), dark bark body (`cedar_bark_hd2d`), warm cut end (`#B57C4C`), and cream mushrooms (`#DEC9A4`) still separate into distinct, readable color blocks?

## 9. Acceptance and Verification Gate
- [ ] `plan.json` populated with parts, sizes in metres, and budgets before scripting
- [ ] `bk-run` passes `verify` (`large_prop` size range `0.5–3.0 m`, tri count `<= 4000`, `<= 4` materials, no floating/detached parts, grounded on `Z = 0`)
- [ ] `2` `bk-review` passes completed on 6-view sheets with script changes between reviews until `bk-status` reports `READY`
- [ ] `bk-final fallen_log_mossy` exports `out/final/fallen_log_mossy.glb`, report, sheet, and `.blend`
- [ ] In-game visual sign-off via `tools/model-shot`:
  `tools/model-shot out/final/fallen_log_mossy.glb --area stream --material gltf --at "-2.5,2.5,30,1.0"`
  *(Model is not done until Claude/Topher visually inspects this 1600×900 frame next to the angler.)*
