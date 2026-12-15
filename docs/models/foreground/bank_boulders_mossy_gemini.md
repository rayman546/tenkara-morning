# Tenkara Morning 3D Asset Spec: Mossy Riverbank Boulder Cluster (`bank_boulders_mossy`)

> **Handoff note for Claude Code:** Spec only (no code). Review against `~/Games/blender-assets/README.md` and `~/Games/blender-assets/docs/PI-PROMPT-modeling.md`, then turn into a step-by-step brief for Qwen4.

## 1. Identity and Workflow
- **Asset name:** `bank_boulders_mossy`
- **Role / Summary:** Foreground framing cluster sitting in a bottom corner of the frame, 2–4 m in front of the camera, partly cropped by the screen edge and softened by tilt-shift depth of field. Built as an asymmetric 3-tier rock mass (tall outer anchor stepping down toward the stream) with chunky moss caps on upper faces and base wedge stones, delivering a bold dark silhouette that frames the warm dawn stream.
- **Blendkit category:** `large_prop` (longest side 0.5–3.0 m)
- **Target command:** `bk-start large_prop bank_boulders_mossy <dir>`
- **Required review passes (`bk-status` READY):** `2`
- **Deterministic random seed(s):** `4108` (primary), `4109` (optional mirrored-layout variant if needed)

## 2. Scale, Silhouette and Budgets
- **Dimensions (W x D x H in metres):** `2.40 m (X) x 1.60 m (Y) x 1.40 m (Z)` (reference: angler = `1.75 m`)
- **Orientation and origin:** Forward `+Y` (stream-facing front), up `+Z` (glTF export); origin `(0, 0, 0)` at the ground centre of the cluster (`Z = 0`). All boulders and base stones extend `0.10–0.15 m` below `Z = 0` (sunk into the bank) so they never float on sloped terrain.
- **Triangle budget:** `450–750` tris (hard cap: `4000` tris)
- **Material count:** `3` (hard cap: `4`)
- **HD-2D readability rules:** Chunky, flat-shaded low-poly facets only; no smooth shading, no subdivision. Keep every primitive at **8 segments or fewer** (higher segment counts trigger auto-smoothing). Omit any feature smaller than `~3 cm`.
- **Silhouette notes (what reads when blurred by DoF):**
  - **Stepped triangular massing:** A clear 3-step descent from the tall outer-corner boulder (`1.40 m`) to the mid shoulder (`0.85 m`) to the low stream-side boulder (`0.52 m`) creates a natural diagonal leading line into the river.
  - **Broken, craggy upper contour:** Distinct angular notches between the three boulders and overhanging chunky moss caps (`14–22 cm` thick) prevent the blurred mass from reading as a single smooth lump.
  - **Dark, grounded base:** Deeply overlapping lower facets and tucked base stones keep the bottom edge heavy and anchored against the frame border, with zero light leaks or gaps between rocks.

## 3. Part Breakdown (Metres)
All rotations are in **DEGREES** `(Rx, Ry, Rz)`. Every part overlaps its neighbour by at least `0.10–0.30 m`; nothing floats. All primitives use **≤ 8 segments**.

| Part | Size `W x D x H` (m) | Centre Position `(X, Y, Z)` (m) | Rotation `(Rx, Ry, Rz)` (deg) | Suggested blendkit primitive | Placement / Notes |
|---|---|---|---|---|---|
| `boulder_tall` | `1.25 x 1.15 x 1.55` | `(-0.45, -0.10, +0.62)` | `(8, -6, 18)` | Faceted `sphere` or `prism` (7–8 segs) | Hero anchor; sunk `0.15 m` below `Z = 0` so peak sits at `+1.40 m`. Broad base, slightly narrower canted crown. |
| `boulder_mid` | `1.05 x 0.95 x 1.00` | `(+0.38, +0.08, +0.35)` | `(-5, 10, -25)` | Faceted `sphere` or `prism` (7–8 segs) | Overlaps `boulder_tall` by `~0.30 m` on X; sunk `0.15 m` so peak sits at `+0.85 m`. |
| `boulder_low` | `0.85 x 0.75 x 0.65` | `(+0.78, +0.35, +0.19)` | `(6, 8, 32)` | Faceted `sphere` or `box` (6–8 segs) | Stream-facing step; overlaps `boulder_mid` by `~0.25 m`; sunk `0.13 m` so peak sits at `+0.52 m`. |
| `moss_cap_tall` | `1.05 x 0.95 x 0.22` | `(-0.43, -0.08, +1.30)` | `(8, -6, 18)` | Flattened `sphere` or `cyl` (7–8 segs) | Embedded into upper faces of `boulder_tall` only; chunky beveled rim (`>= 5 cm` thick) with slight overhang. |
| `moss_cap_mid` | `0.88 x 0.80 x 0.18` | `(+0.38, +0.08, +0.78)` | `(-5, 10, -25)` | Flattened `sphere` or `cyl` (7–8 segs) | Embedded into upper faces of `boulder_mid` only; matches boulder tilt. |
| `moss_cap_low` | `0.68 x 0.58 x 0.14` | `(+0.78, +0.35, +0.47)` | `(6, 8, 32)` | Flattened `sphere` or `cyl` (6–7 segs) | Embedded into upper faces of `boulder_low` only; catches warm dawn rim light. |
| `stone_base_1` | `0.36 x 0.30 x 0.24` | `(-0.98, +0.25, +0.08)` | `(4, -12, 40)` | Faceted `sphere` / `box` (6 segs) | Wedged into front-left flank of `boulder_tall`, sunk `0.04 m`. |
| `stone_base_2` | `0.32 x 0.28 x 0.22` | `(-0.02, +0.52, +0.07)` | `(-8, 5, -15)` | Faceted `sphere` / `box` (6 segs) | Bridges the front cleft between `boulder_tall` and `boulder_mid`, sunk `0.04 m`. |
| `stone_base_3` | `0.28 x 0.24 x 0.18` | `(+0.98, -0.18, +0.06)` | `(10, 6, 65)` | Faceted `sphere` / `box` (6 segs) | Anchors outer-right toe of `boulder_low`, sunk `0.03 m`. |

## 4. Surface and Texture Plan
- **Surface route:** Blendkit textures (reusing existing project textures) + 1 flat/tinted material for dark wet base stones.
- **Materials (3 of 4 max):**
  1. `mat_boulder_rock` — **Existing texture:** `tex_stream_cliff_rock` — `tile=1.2` (metres per repeat) — Box-projected UVs; crisp ~32 texels/m rock grain. Add subtle `wear` vertex-color darkening toward `Z = 0` so the lower half stays a deep framing silhouette.
  2. `mat_moss_cap` — **Existing texture:** `tex_stream_grass_bank` — `tile=0.8` (metres per repeat) — Applied strictly to `moss_cap_tall`, `moss_cap_mid`, and `moss_cap_low`. Keeps upper planes warm olive/green to catch dawn backlight against the dark rock.
  3. `mat_base_stone_dark` — **Flat RGB:** `#3A3D3E` (dark damp slate) — Applied to `stone_base_1..3` (or optionally reuse `tex_stream_cliff_rock` with darker vertex-color `wear` if a 2-material build is preferred).

### Pre-Crew AI Texture Batch (Required BEFORE/AFTER Qwen4 Run)
- **None.** Reuses existing `tex_stream_cliff_rock` and `tex_stream_grass_bank`.

## 5. In-Game Placement and Variants
- **Area:** `stream`
- **Rough location:** Foreground bank corners, `2–4 m` in front of the camera, partly cropped by the lower-left or lower-right viewport edge.
- **Bottom-left vs. bottom-right placement (mirrored or not):**
  - **Bottom-left corner (default orientation, `Rz = 0°` to `+15°`):** `boulder_tall` (`X = -0.45 m`) sits at the outer-left frame edge, and the cluster steps down rightward (`boulder_mid` -> `boulder_low`) toward the open stream.
  - **Bottom-right corner (do NOT negative-scale mirror):** Negative scaling (`scale.x = -1`) risks inverted face normals and lighting artifacts in glTF/Godot. Instead, **rotate `Rz = 165° to 195°` around Z** (plus a slight `±10%` uniform scale shift) so `boulder_tall` anchors the outer-right frame edge and slopes downward to the left toward the stream. Because the back faces of `boulder_tall` and `boulder_mid` are fully modeled and capped with moss, the rotated view reads as a fresh, natural silhouette rather than an obvious mirror twin.
- **Copies / variants:** `1` primary asset (`seed 4108`) handles both corners via Z-rotation; optional second variant (`seed 4109`) only if two clusters ever appear simultaneously in the same shot.

## 6. Reference Images
- None yet.

## 7. Acceptance and Verification Gate
- [ ] `plan.json` populated with parts, sizes in metres, and budgets before scripting
- [ ] `bk-run` passes `verify` (`large_prop` size range `0.5–3.0 m`, footprint `~2.4 x 1.6 m`, height `~1.4 m`, `<= 4000` tris, `<= 4` materials, no floating/detached parts, facing `+Y`)
- [ ] `2` `bk-review` passes completed on 6-view sheets with script changes between reviews until `bk-status` reports `READY`
- [ ] `bk-final <dir>` exports `out/final/bank_boulders_mossy.glb`, report, sheet, and `.blend`
- [ ] In-game visual sign-off via `tools/model-shot`:
  `tools/model-shot out/final/bank_boulders_mossy.glb --area stream --material gltf --at "-1.8,4.0,10,1.0"`
  *(Model is not done until Claude/Topher visually inspects this 1600x900 frame next to the angler.)*

### 3-Point Self-Review Checklist (for Qwen4 / Claude Code)
1. **Silhouette & Massing:** From the 3/4 overhead and front (`+Y`) views, do the three boulders form an unmistakable 3-step diagonal silhouette with clean notches between them (not a single blob)?
2. **Flat-Shaded Chunkiness & Grounding:** Are all primitives `<= 8` segments with crisp flat-shaded facets (zero smooth shading), and does every boulder, moss cap, and base stone visibly intersect its neighbour and sink below `Z = 0` with no floating gaps?
3. **Moss Placement & Framing Read:** Are moss caps strictly on the upper faces (`>= 5 cm` thick) with dark rock dominating the vertical sides, and does the rotated `180°` back view still read cleanly for bottom-right corner placement?
