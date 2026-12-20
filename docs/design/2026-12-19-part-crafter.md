# `tools/part-crafter` — Multi-Part 3D Prop Assembly Crew Tool (2026-12-19)

Status: **BUILT & TESTED on `main` `[Topher 2026-12-19]`** (`tools/part-crafter`, `tools/part_crafter/`, `tools/tests/test_part_crafter.py`).

## Why this exists
- **Colab TRELLIS** generates strong organic/sculpted 3D silhouettes without occupying Tomato's GPU (leaving Qwen4 live on `:8083`), **but** single-mesh generation struggles with thin overhangs (hooks, chains, antennas), crisp painted sub-panels (dials, signboards, grilles), dark back faces, and animated sub-parts (swinging lanterns).
- **`tools/part-crafter`** is a **100% local CPU + headless Blender 5.3** assembly tool that combines separate `.glb` sub-meshes (Colab TRELLIS, blendkit, or external) and simple procedural primitives (`box`, `cyl`, `prism`, `ring`, `sphere`) into one clean, verified, Godot-ready `.glb` + `.kit.json` + `.source.json` + 6-view contact sheet.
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
   - Computes **seam/contact distances** (minimum AABB distance in metres between each child part and its parent). Flags warnings in `_report.json` (and fails if `strict_seams: true` and `gap_m > max_gap_m`, default `0.02` m).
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
Supported primitives (`kind: "prim"`): `box` (`size: [x,y,z]`), `cyl` (`radius`, `height`, optional `radius_top`, `verts`), `sphere` (`radius`, optional `segments`), `ring` (`radius`, `tube`, optional `segments`), `plane` (`size: [x,y]`, optional `texture` PNG path with Closest filtering for crisp painted signboard/dial panels!).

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
