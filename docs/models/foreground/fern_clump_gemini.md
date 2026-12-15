# Tenkara Morning 3D Asset Spec: Fern and Grass Clump (`fern_clump`)

> **Handoff note for Claude Code:** Spec only (no code). Review against `~/Games/blender-assets/README.md` and `~/Games/blender-assets/docs/PI-PROMPT-modeling.md`, then turn into a step-by-step brief for Qwen4.

## 1. Summary, Identity and Workflow
- **Summary:** A chunky, flat-shaded foreground foliage clump (`fern_clump`) combining 6 arching, stepped fern fronds and 8 taller grass blades rooted inside a low soil-and-moss mound. Built as a **FOREGROUND FILLER** placed in groups of 2–4 copies along the near stream bank and bottom frame corners (2–5 m from the camera, frequently softened by tilt-shift depth of field) to break up the hard frame edge and layer naturally in front of boulders.
- **Asset name:** `fern_clump`
- **Blendkit category:** `foliage` (valid longest side: `0.2–20 m`)
- **Target command:** `bk-start foliage fern_clump assets/fern_clump`
- **Required review passes (`bk-status` READY):** `3`
- **Deterministic random seed(s):** `4217` (base clump); if building optional mesh variants, use `4218` and `4219`

## 2. Scale, Silhouette and Budgets
- **Dimensions (W x D x H in metres):** `0.90 m x 0.90 m x 0.70 m` (reference: angler = `1.75 m`)
- **Orientation and origin:** Forward `+Y`, up `+Z` (glTF export); origin at base centre `(0, 0, 0)` on `Z = 0`
- **Triangle budget:** `350–900` tris (hard ceiling: `2500` tris)
- **Material count:** `3` (hard ceiling: `3` materials)
- **HD-2D readability rules:** Flat-shaded chunky facets only; no smooth shading, no subdivision surfaces. Omit all detail smaller than `0.03 m` (3 cm). Keep every primitive at `8` segments or fewer (camera sits ~11 m from the angler, pitched down `31 deg`, 32 deg vertical FOV, ~32 px/m).
- **Silhouette focus:**
  - **True 360-degree clump volume:** Two staggered tiers of arching fern fronds plus asymmetric grass blades radiating in all directions so the asset never reads as a crossed card or flat billboard from any yaw angle.
  - **Chunky stepped fern outline:** Bold, stepped/serrated notches (`>= 0.04 m` deep) and a slight V-fold down each frond spine so dawn light catches distinct flat facets even under depth-of-field blur.
  - **Layered height contrast:** Low mound (`0.10 m`), mid-height arching ferns (`0.38–0.52 m` apex), and taller grass blades (`0.60–0.70 m`) breaking the upper silhouette.

## 3. Part Breakdown (Metres, Rotations in Degrees)

All fronds and grass blades MUST start embedded inside the mound (`Z = 0.02–0.05 m`) so nothing floats or disconnects at any angle.

| Part | Count | Size (m) | Suggested blendkit primitive | Placement, Arch Angles & Yaw Spread (Degrees) |
|---|---|---|---|---|
| `mound_base` | 1 | `0.52 x 0.50 x 0.10` | `cyl` or squashed `sphere` (`8` radial segments, `2` vertical rings) | Centred at `(0, 0, 0)` with flat underside on `Z = 0.00 m`. Gently irregular radial jitter (`±0.03 m`) so it reads as an organic soil-and-moss hummock, not a perfect disc. |
| `fern_frond_outer` | 3 | Length `0.50–0.56`, max width `0.18`, thickness/V-crease `0.035` | `loft` or stepped `prism` (`4` lengthwise segments, `<= 8` segments total) | Rooted inside mound at `Z = 0.02–0.03 m`, radial offset `0.07–0.10 m`. **Yaw:** `15 deg`, `135 deg`, `260 deg`. **Arch:** launches upward at `42 deg` pitch, arcs through `20 deg` and `-5 deg`, drooping to `-22 deg` at the tip. Slight axial roll `±10 deg` for facet variety. 3 stepped/serrated lobe pairs per frond (`>= 0.05 m` wide, `>= 0.04 m` notch depth). |
| `fern_frond_inner` | 3 | Length `0.40–0.46`, max width `0.15`, thickness/V-crease `0.035` | `loft` or stepped `prism` (`4` lengthwise segments, `<= 8` segments total) | Rooted inside mound at `Z = 0.03–0.04 m`, radial offset `0.03–0.06 m`. **Yaw:** `75 deg`, `195 deg`, `315 deg` (staggered between outer fronds). **Arch:** launches steeper at `62 deg` pitch, arcs through `35 deg` and `10 deg`, settling to `-5 deg` at the tip. Slight axial roll `±8 deg`. 3 stepped lobe pairs per frond. |
| `grass_blade_tall` | 4 | Length `0.62–0.72`, base width `0.05`, tip width `0.03` | `loft` or 3-sided tapered `prism` (`3` lengthwise segments) | Rooted inside mound at `Z = 0.02–0.04 m`, radial offset `0.02–0.08 m`. **Yaw:** `45 deg`, `155 deg`, `248 deg`, `338 deg`. **Arch:** upright launch at `78 deg` pitch, curving smoothly to `45 deg` at the tip (reaching `Z = 0.66–0.70 m`). |
| `grass_blade_mid` | 4 | Length `0.48–0.58`, base width `0.045`, tip width `0.03` | `loft` or 3-sided tapered `prism` (`3` lengthwise segments) | Rooted inside mound at `Z = 0.02–0.04 m`, radial offset `0.06–0.13 m`. **Yaw:** `0 deg`, `98 deg`, `210 deg`, `292 deg`. **Arch:** wider splay launching at `68 deg` pitch and bending out to `24 deg` at the tip to bridge the gaps between fern fronds. |

*(Summary counts: `6` fern fronds total [within 5–7], `8` grass blades total [within 6–10], `1` soil-and-moss mound. Total mesh segments per primitive stay at `3–8`.)*

## 4. Surface and Texture Plan
- **Surface route:** Mixed (existing bank texture on the mound + flat RGB with vertex-color `wear` gradients on foliage).
- **Materials (3 of 3 max):**
  1. `mat_mound_moss` — Existing texture `tex_stream_grass_bank` (`tile=1.0` m) with dark `wear` vertex-color grime around `Z = 0.00–0.04 m` so the base melts seamlessly into the near stream bank.
  2. `mat_fern_frond` — Flat RGB `#1B5E42` (`RGB 27, 94, 66`), cool blue-green-shifted deep emerald with subtle `wear` darkening at the rooted stems. Shifting slightly cool ensures the fronds stay rich green under warm orange dawn light instead of turning muddy olive or khaki.
  3. `mat_grass_blade` — Flat RGB `#73A83B` (`RGB 115, 168, 59`) with darker root `wear` (`#2D5E34`) grading up to brighter yellow-green tips (`#92C94E`) so the upper blades catch warm dawn rim light against darker boulders.

### Pre-Crew AI Texture Batch (Required BEFORE/AFTER Qwen4 Run)
- **Default route:** `None` (uses existing `tex_stream_grass_bank` + flat RGB so Qwen4 can run immediately without pausing for ComfyUI).
- **Optional texture upgrade (if a painterly frond texture is desired later):**
  - Target name: `tex_fern_frond_deep` (`tile=0.5` m)
  - One-line prompt: `Seamless tileable stylized painterly deep emerald pine-green fern foliage texture, chunky low-res pixel-art friendly brushwork, cool blue-green shadows, no olive or brown tones, flat even lighting`

## 5. In-Game Placement and Grouping (3-Copy Anti-Clone Guide)
- **Area:** `stream` (and reusable along `pond` near banks)
- **Rough location:** Groups of 2–4 copies tucked along the near stream bank, bottom-left/bottom-right frame corners, and directly in front of foreground boulders (2–5 m from the camera).
- **How 3 copies at different scales should differ so a group never reads as copy-pasted:**
  1. **Copy A — Anchor (`scale 1.05 x 1.00 x 1.05`, `yaw 0 deg`, `tilt 0 deg`):** Placed closest to the boulder base or frame corner as the primary silhouette anchor; establishes full `~0.73 m` height and widest fern arch.
  2. **Copy B — Mid-Cluster (`scale 0.82 x 0.76 x 0.90`, `yaw 132 deg`, `pitch/roll tilt +4 deg toward water`):** Placed `0.45–0.55 m` away so outer frond tips slightly interlock with Copy A. Non-uniform scaling (narrower footprint, slightly taller ratio) and an off-axis `132 deg` yaw rotate the asymmetric grass spikes into a fresh profile.
  3. **Copy C — Low Edge Filler (`scale 0.65 x 0.62 x 0.55`, `yaw 247 deg`, `pitch/roll tilt -6 deg along bank slope`):** Placed `0.35–0.45 m` toward the camera/bank edge. Squashing `Z` (`0.55`) turns it into a squat, spreading ground fern that softens the bottom frame border without blocking the water line.

## 6. Reference Images
- None yet.

## 7. Self-Review Checklist & Verification Gate

### 3-Point Self-Review Checklist (Qwen4 / Claude Code)
1. **360-Degree Clump Silhouette:** Inspect all 6 views on the render sheet—do the 6 staggered fern fronds and 8 grass blades read as a full, rounded clump from every yaw angle (never flat or billboard-like) with bold `>= 3 cm` stepped notches visible at ~32 px/m?
2. **Grounding & Geometry Limits:** Confirm every frond stem and grass blade starts cleanly inside `mound_base` (zero floating parts), every primitive uses `<= 8` segments, total triangles stay `<= 2500`, and origin sits at base centre `Z = 0`.
3. **Dawn Light Colour Read:** Verify `<= 3` materials are assigned and that `#1B5E42` fronds stay unmistakably deep green (not khaki/olive) next to `#73A83B` yellow-green grass tips under warm orange dawn lighting.

### Acceptance and Verification Gate
- [ ] `plan.json` populated with parts, sizes in metres, and budgets before scripting
- [ ] `bk-run` passes `verify` (`foliage` size range `0.2–20 m`, exact dimensions `~0.90 x 0.90 x 0.70 m`, `<= 2500` tris, `<= 3` materials, no floating/detached parts, facing `+Y`, origin at `Z = 0`)
- [ ] `3` `bk-review` passes completed on 6-view sheets with script changes between reviews until `bk-status` reports `READY`
- [ ] `bk-final assets/fern_clump` exports `out/final/fern_clump.glb`, report, sheet, and `.blend`
- [ ] In-game visual sign-off via `tools/model-shot`:
  `tools/model-shot out/final/fern_clump.glb --area stream --material gltf --at "1.2,0.5,0,1.0"`
  *(Model is not done until visually inspected in the 1600x900 frame next to the angler under warm dawn light.)*
