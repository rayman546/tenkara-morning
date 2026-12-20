# `tools/part-crafter` — Multi-Part 3D Prop Assembly Crew Tool (2026-12-19)

Status: **BUILT & TESTED on `main` `[Topher 2026-12-19]`** (`tools/part-crafter`, `tools/part_crafter/`, `tools/tests/test_part_crafter.py`).

## Why this exists
- **Colab TRELLIS** generates strong organic/sculpted 3D silhouettes without occupying Tomato's GPU (leaving Qwen4 live on `:8083`), **but** single-mesh generation struggles with thin overhangs (hooks, chains, antennas), crisp painted sub-panels (dials, signboards, grilles), dark back faces, and animated sub-parts (swinging lanterns).
- **`tools/part-crafter`** is a **100% local CPU + headless Blender 5.3** assembly tool that combines separate `.glb` sub-meshes (Colab TRELLIS, blendkit, or external) and simple procedural primitives (`box`, `cyl`, `prism`, `ring`, `sphere`, `plane`) into one clean, verified, Godot-ready `.glb` + `.kit.json` + `.source.json` + 6-view contact sheet.
- **No GPU contention:** runs entirely alongside Qwen4 on `:8083`.

## When to use (and when NOT to use)
| Asset type | Tool to use |
|---|---|
| Complex multi-part props (hanging `trail_lantern`, `signpost`, `display_rack`, carts, stalls, lantern posts, props with moving/swinging pivots or crisp painted panels) | **Colab TRELLIS** (organic/sculpted base) + **`tools/part-crafter`** (assemble sub-parts, crisp panels, hooks, pivots) |
| Simple single-piece props (rocks, boulders, crates, logs, bowls) | **Colab TRELLIS** → `tools/model-install --external` (or blendkit directly) |
| Architectural shells / terrain | **Claude's terrain/building scripts** + `tools/terrain-check` |
| **Angler, NPCs, pets** | **STAY 2D `Sprite3D` via `tools/char-build`** (authentic *Octopath*-style HD-2D + modular outfit layers). Do **NOT** glue separate TRELLIS limb meshes together. If 3D characters are ever explored later, use single-shot part-aware generators (PartCrafter / OmniPart), never independent limb calls. |

## CLI interface (mirrors `tools/char-build` and `tools/model-install`)
Implementation layout:
- Executable wrapper: `tools/part-crafter`
- Python package: `tools/part_crafter/` (`cli.py`, `spec.py`, `blender_assemble.py`)
- Unit tests: `tools/tests/test_part_crafter.py`

Commands (every command prints one machine-readable `PART-CRAFTER {json}` line on stdout and exits `0` on pass, `1` on validation/build/budget failure):
1. `tools/part-crafter validate <assembly.json>`
   - Pure Python (no Blender required, fast): validates schema, unique part IDs, existing input `.glb` paths (resolved relative to `<assembly.json>` dir or repo root), missing/unknown `attach_to` parents, cycle detection, valid `kind`/`primitive`, valid `anchor`, valid `budgets`, non-negative `max_gap_m`.
2. `tools/part-crafter build <assembly.json> [--out DIR] [--no-sheet]`
   - Runs headless Blender 5.3 (`blender --background --python tools/part_crafter/blender_assemble.py -- ...`).
   - Loads `.glb` sub-parts and creates procedural primitives in **Blender axes** (metres, forward `+Y` away from camera, up `+Z`; glTF export maps to Godot `-Z` forward, `+Y` up).
   - Applies optional `ground: true` (lifts part so its lowest vertex rests at `z=0` before offset — crucial for centered TRELLIS/Colab meshes!), uniform/per-axis `scale`, `rot_deg` (`[rx, ry, rz]`).
   - Resolves `attach_to` placements using the parent's **world-space bbox anchor** (`top`, `bottom`, `center`, `front` (`-Y`), `back` (`+Y`), `left` (`-X`), `right` (`+X`)) OR a named socket declared in the parent's sibling `.kit.json` (`sockets`), plus `offset: [dx, dy, dz]`.
   - Computes **seam/contact distances** as the REAL surface-to-surface distance between each child mesh and its parent (`gap_m`, 0.0 when triangles intersect; the old bounding-box number is kept as `aabb_gap_m` and is blind to anything inside the parent's box). Flags warnings in `_report.json` (and fails if `strict_seams: true` and `gap_m > max_gap_m`, default `0.02` m). See **Critic** below.
   - **Pivot / animation support:**
     - Parts with `"merge": false` (or `"pivot": [x, y, z]` / `"pivot_anchor": "top"|"bottom"|"center"`) stay **separate named child objects** under the glTF root (origin set to the pivot so Godot can rotate/swing them directly, e.g. `lantern_body` swinging around its top hook!).
     - All remaining static parts are joined cleanly into `<name>_static` to minimize draw calls (unless `"preserve_hierarchy": true` at root).
   - Optional overall grounding (`"ground_root": true`, default `true`): shifts whole assembly so lowest static/resting point sits at `z=0` and XY center is `[0, 0]` (unless `"origin": "keep"`).
   - Checks budgets (`tris_max`, `mats_max`, optional `width`/`depth`/`height` `[min, max]` ranges).
   - Exports into `<out>` (default `<assembly_dir>/out/`):
     - `<name>.glb` (GLB 2.0)
     - `<name>.blend` (editable source assembly)
     - `<name>.kit.json` (dimensions, tris, mats, parts list, sockets, pivots, seam checks)
     - `<name>.source.json` (merged provenance: every input `.glb`'s path, sha256, and sibling `.source.json` metadata if present, plus date + `tool: "part-crafter"`)
     - `<name>_report.json` (per-part tri counts, world bbox, seam gaps, warnings, budgets pass/fail)
3. `tools/part-crafter sheet <assembly.json> [--out DIR]`
   - Renders `<out>/<name>_sheet.png` — 6-view contact sheet (left, back, top, 3/4, front, bottom) headless in Blender 5.3 with clean neutral background and flat lighting (Workbench or EEVEE/Cycles CPU fallback — must work reliably in headless Linux without a display!).
4. `tools/part-crafter install <assembly.json> [--out DIR] [--replace] [--dry-run]`
   - Verifies valid GLB 2.0, `<= 24 MB`, triangle budget (`prop 60k`, `building 60k`, `terrain 150k`), no failed report checks, copies `<name>.glb`, `<name>.kit.json`, and `<name>.source.json` into `<MODEL_INSTALL_ROOT>/game/assets/models/` (respecting `MODEL_INSTALL_ROOT` env var so unit tests stay isolated!). Existing different file requires `--replace`.
5. `tools/part-crafter all <assembly.json> [--out DIR] [--no-sheet] [--install] [--replace]`
   - Runs `validate` → `build` → `sheet` (unless `--no-sheet`) → `install` (when `--install`).

## `assembly.json` schema
```json
{
  "name": "trail_lantern",
  "kind": "prop",
  "ground_root": true,
  "preserve_hierarchy": false,
  "strict_seams": false,
  "max_gap_m": 0.02,
  "budgets": {
    "tris_max": 12000,
    "mats_max": 8,
    "height": [1.4, 2.4]
  },
  "materials": {
    "iron_dark": {"color": [0.10, 0.10, 0.11], "metallic": 0.7, "roughness": 0.55},
    "wood_cedar": {"color": [0.42, 0.27, 0.15], "metallic": 0.0, "roughness": 0.88}
  },
  "parts": [
    {
      "id": "post",
      "kind": "glb",
      "path": "parts/lantern_post.glb",
      "ground": true,
      "scale": 1.0,
      "rot_deg": [0, 0, 0],
      "pos": [0, 0, 0],
      "merge": true
    },
    {
      "id": "hook_arm",
      "kind": "prim",
      "primitive": "box",
      "size": [0.36, 0.04, 0.04],
      "material": "iron_dark",
      "attach_to": "post",
      "anchor": "top",
      "offset": [0.16, 0, -0.06],
      "merge": true
    },
    {
      "id": "lantern_body",
      "kind": "glb",
      "path": "parts/lantern_cage.glb",
      "attach_to": "hook_arm",
      "anchor": "right",
      "offset": [0.0, 0, -0.18],
      "pivot_anchor": "top",
      "merge": false
    }
  ],
  "sockets": {
    "light_origin": {"attach_to": "lantern_body", "anchor": "center", "offset": [0, 0, 0]}
  }
}
```
Supported primitives (`kind: "prim"`): `box` (`size: [x,y,z]`), `prism` (`size: [x,y,z]`; triangle in XZ with the apex at +Z, extruded along Y; rotate about Y to aim an arrowhead, or use as a gable/wedge), `cyl` (`radius`, `height`, optional `radius_top`, `verts`), `sphere` (`radius`, optional `segments`), `ring` (`radius`, `tube`, optional `segments`), `plane` (`size: [x,y]`, optional `texture` PNG path with Closest filtering for crisp painted signboard/dial panels!).

## Provenance & licensing
Every `part-crafter` build writes `<name>.source.json` listing:
- `tool: "part-crafter"`, `date`, `assembly_spec`
- `parts`: for each input `.glb`, its resolved path, `sha256`, `tris`, and any sibling `.source.json` fields (`source`, `license`, `installed_by`) so Colab/TRELLIS provenance chains straight through into `game/assets/models/`!

## Standard workflow (after build)
1. Author `assets-src/models/<name>/assembly.json` (referencing Colab `.glb` sub-parts + crisp procedural primitives/panels).
2. Run `tools/part-crafter all assets-src/models/<name>/assembly.json`.
3. **Open `<out>/<name>_sheet.png`** and inspect every view + `_report.json` seam distances!
4. Run `tools/part-crafter install assets-src/models/<name>/assembly.json [--replace]`, then `godot --headless --path . --import`.
5. Run `tools/model-shot game/assets/models/<name>.glb --area <area> [--at "..."]` and **OPEN** the in-game frame!

## Critic (2026-12-19): geometry decides, vision only flags
Why: the original seam check compared bounding boxes, so any child inside its parent's box read `gap_m: 0.0` whatever its real distance. Research on agentic 3D work also found that a model's own verdict on its renders is unreliable, so the pass/fail checks are numbers measured on the meshes, and the vision model is advisory.

**Geometric critic** (always on, `critic.py` + `critic_rules.py`; unit-tested incl. seeded failures):
- per attachment: `surface_gap_m` (vertex-to-surface both directions, 0.0 if triangles intersect) and `penetration_max_m` (6-ray majority parity, robust to open meshes). Warnings: `floating` (gap > `max_gap_m`), `embedded` (> `critic.max_penetration_m`, default 0.05).
- per part: `visible_frac` = share of surface points (triangle centroids + vertices) visible from 26 outside directions against ALL parts. **ERROR `buried`** below `critic.min_visible` (0.15); warning `mostly hidden` below 0.5.
- per part: mesh islands (welded by position, because glTF splits vertices). Warning `floaters` for small detached bits; `fragmented` when a part is >= 50 islands (lattices, broken bakes).
- thresholds overridable in `assembly.json` under `"critic": {...}`; results in `_report.json` -> `critic` and `seam_checks[].{gap_m, aabb_gap_m, penetration_max_m}`. Errors fail the build.
- build (not `--no-sheet`) also renders zoomed 3/4 + front + side strips of every attached child into `<out>/<name>_crops/<part>.png`.

**Vision pass** (opt-in `--vision`, `critic_vision.py`; never fails a build, never clears a geometric failure): sends the sheet + crops to an OpenAI-compatible endpoint (`PC_VISION_URL`/`PC_VISION_MODEL`/`PC_VISION_KEY`, default OpenRouter `deepseek/deepseek-v4.1-flash-1214`, key from `~/.hermes/.env`; reasoning is switched OFF, the model otherwise burns thousands of tokens thinking). Findings with `severity: warn` become `[vision] ...` warnings. **Measured 2026-12-19: precision fine, recall poor.** It called a strap that pokes up out of its beam like a tab "flush, wraps over it". Use a stronger model for real review (`PC_VISION_MODEL`).

`tools/part-crafter critic <assembly.json> [--vision]` re-reads an existing build's report (and optionally runs the vision pass on it).

## Generation front end (2026-12-19): OmniPart by default, `part-masks`, `part-prep`
**Default for multi-part props = OmniPart** (Colab L4; recipe in `tenkara-reference/trellis-test/colab/omnipart/`). On the same three 3/4 images PartCrafter failed all three (scattered fragments, slabs; shape only, 112k-749k tris) while OmniPart returned the right parts (about 100k tris, one 1024 px texture per part, peak 16 GB VRAM, 2-3 min). TRELLIS stays the tool for single-piece props. OmniPart needs a part mask (it downsamples it to 37x37, so a part thinner than ~1/37 of the image barely registers):

1. `tools/part-masks SPEC.json` builds `NAME_rgba.png` + `NAME_labels.png` (+ a colour preview to eyeball) from a small spec of rects / polygons / slanted strips / colour rules. No code per prop; the spec is the reviewable record of how a prop was split.
2. Colab: install + run OmniPart, download one zip.
3. `tools/part-prep mesh_textured.glb --name N --height H --cutout SRC.png --tris T --split` turns the raw output into game parts: lift textures (one POOLED gamma over every image so part contrast is kept; OmniPart bakes ~40% dark, TRELLIS ~1/3) -> bake-down (weld, decimate, fresh unwrap, colour transfer from the full mesh) -> `pixelify.py` (palette, matte, texture shrink) -> scale to the real height and set the base on the floor. `--split` writes one GLB per OmniPart part, all in the prop's shared frame (place each at part-crafter `pos [0,0,0]`). `NAME_prep_report.json` flags: dark, near-black texels, height, triangle budget.
4. `tools/part-crafter` assembles/validates as before; the critic checks the result.

**Lessons that cost an afternoon (so they are in the tool, with tests):**
- glTF import splits vertices at UV seams/flat edges, so `smart_project` on an unwelded low mesh makes one UV island per triangle (a lattice of 1-texel dots). The bake-down welds first.
- A Cycles selected-to-active bake missed ~80% of texels on OmniPart's noisy meshes; the bake-down is now a deterministic nearest-surface colour transfer (BVH), which cannot miss.
- Pixelify shrinks atlases 8-16x by averaging, so black padding turns the whole texture dark: the bake bleeds colour 16 px into the padding and fills the rest with the atlas mean.
- `lift` once touched `images[0]` only (an OmniPart rack's rods stayed dark); it now lifts every image. Judge exported GLBs by their texture stats, not by pixelify's preview renders (which hid all of the above).
