# m27: camera zones, interiors, and the asset contract for Claude's player house

How the m27 interior camera works in `test_interior` (data/areas/test_interior.json,
game/scenes/test_interior.tscn, tests/scenarios/m27_interior_camera_walk.json), and what
Claude's real player-house interior must provide to plug into it unchanged.

## Camera-zone hysteresis (0.25 m dead band)

`game/scripts/world/camera_zones.gd` builds a `CameraZones` from the area's `camera_zones`
list. Each zone is a box (`center`/`size` or `min`/`max`, 2D [x,z] or 3D [x,y,z]) with a
`yaw_deg` and a `blend_s` (default 0.45 s). Moving between zones eases the yaw with a
smoothstep (`update()`), so the camera never snaps while the angler walks a doorway.

The hysteresis dead band stops flicker while the angler stands on a zone edge:

- `DEFAULT_HYSTERESIS_M := 0.25` (overridable per area with `camera_zone_hysteresis_m`).
- `_pick_zone()`: first, a *different* zone the position is strictly inside wins; else the
  active zone is kept while the position is still inside the active zone expanded by the
  dead band; else any strictly containing zone; else no zone (default yaw).
- `snap_to_position()` jumps straight to the spawn's zone with no blend (used by
  `_build_camera()`); `AreaBase.get_camera_yaw_deg()` exposes the live yaw.

In `test_interior`, room 1 spawns at yaw 0 (no zone contains x = -2.5); crossing x = 0
into the `room2` zone (min [0.0,-1.0,-2.5], max [5.5,4.0,2.5]) starts a 0.45 s blend to
yaw 90. The scenario shoots mid-blend (~0.22 s after the crossing, yaw ≈ 43 deg, i.e.
between 10 and 80) and again 0.6 s later once the blend has settled at ~90.

## Held-key-through-threshold latch (`Angler.resolve_move_dir`)

Screen-space input is world-space-converted with the camera yaw (`CameraZones.
screen_input_to_world`). If that used the *live* yaw, holding a key through a zone change
would swing the movement direction mid-step (a U-turn at the doorway). So
`game/scripts/angler.gd::resolve_move_dir()` latches: the yaw at the moment the key is
first pressed (`_move_latch_yaw_rad`) is used for the whole hold, and the latch resets
when input goes to zero. Walking `move_right` from room 1 through the 1.2 m threshold
(divider gap z ∈ (-0.6, 0.6)) therefore keeps stepping in world +x while the camera yaw
eases to 90 around the angler. The m27 scenario relies on this; four-direction screen
walks in room 2 re-latch at 90 each time a key is pressed fresh.

## AreaGeo deck reuse (`decks` + `max_step_m: 0.20`)

Raised platforms need no terrain heightmap. `AreaGeo.for_area()` reads `decks` (entries
with `pos`/`size` plus `top_y`, or explicit `min_x`/`max_x`/`min_z`/`max_z`) and the
area's `max_step_m` (0.20 here; engine default is `geo_max_step` 0.12). `ground_y()`
returns the highest deck top under (x, z), overriding floor/terrain; `walk_step()` routes
through `geo.move()` → `AreaGeo._try_step()`, which accepts a step when the ground-height
change over a probe of length `l = max(step_len, geo_probe)` (`geo_probe` 0.25 m) is at
most `_max_step + tan(deg_to_rad(geo_max_slope_deg)) * l` (`geo_max_slope_deg` 30° →
about 0.20 + 0.577 × 0.25 ≈ 0.344 m with this area's `max_step_m: 0.20`). The 0.15 m
NE-corner deck (`corner_deck`, x [2.5,4.7], z [-1.8,-0.2], `top_y` 0.15) sits well inside
that ~0.344 m allowance and is asserted in the scenario via `position.y >= 0.14`.

## Per-area `occlusion_screen_fraction` (0.22)

`AreaBase._wrap_occlusion_material()` sizes the screen-space cut-out bubble from the
area's own `occlusion_screen_fraction` when set, else the `occlusion_screen_fraction`
tuning key (default 0.40). Interiors are small and the camera is close, so
`test_interior` sets 0.22 — a tighter bubble than open areas — keeping the player visible
while walls still occlude properly.

## Asset contract for Claude's real player house interior

Claude's real house replaces the placeholder `test_interior` geometry. To keep the game
code and the m27 scenario valid, deliver the interior as:

1. **Scene/GLB path via `room_scene`.** The interior area JSON's `room_scene` points at
   the interior scene/GLB (`res://game/scenes/<name>.tscn` or a GLB under
   `game/assets/models/`). Model it in Blender in metres, export Godot Y-up, **floor
   surface at y = 0.0**, and align the doorway/threshold exactly where the area JSON's
   `camera_zones` boxes and `decks` say they are (threshold on the zone boundary plane,
   gap width matching the wall layout). Do not move the threshold after the fact: the
   zones, colliders and deck all key off the same coordinates.
2. **Node naming and the occlusion hook.** The `room_scene` loader itself renames the
   instantiated root to `RoomShell`, so the GLB does not need a special root name.
   `AreaBase._apply_occlusion_to_subtree(holder)` then wraps the *whole* RoomShell subtree:
   every mesh material (material_override first, else per-surface materials) gets a
   ShaderMaterial twin using `game/shaders/occlusion_cutout.gdshader` (or
   `occlusion_cutout_double.gdshader` when cull mode is disabled). The wrapper copies
   albedo color, albedo texture, vertex color use, roughness, metallic, specular and alpha
   scissor from `BaseMaterial3D`/`StandardMaterial3D`; materials that are already
   `ShaderMaterial` are skipped as-is (so a pre-wrapped material passes through untouched).
   Requirements for walls, posts and roof beams: opaque `StandardMaterial3D` with
   `metallic = 0`, `roughness ≈ 0.9`. There is no "outside the wrapped subtree" option
   inside `room_scene`: surfaces that must not be cut out by the bubble come either from
   the area JSON's `floors`/`decks` lists (box meshes AreaBase builds itself, not under
   RoomShell) or from a `ShaderMaterial` on the mesh (the wrapper skips those).
3. **Collider convention.** Walkable raised steps must be ≤ 0.20 m: declare them as
   `decks` entries (`pos`, `size`, `top_y`) or bake a heightmap (`tenkara-heightmap-1`,
   wired as `terrain.height`). Anything that blocks: `blocked_boxes` and `walls`
   (`pos`, `size`, optional `rot_y` in degrees) — these become box colliders — plus the
   area `bounds` box, which clamps the walkable region.
4. **Spawn & door sockets.** `spawn` is the angler's entry point inside the interior
   (ground-snapped by `_spawn_angler`, so y may be approximate). Entry from town uses the
   town lot's `interior_spawn` (lot id `HOUSE` in `data/areas/town.json`, currently
   `[-2.5, 0.0, 0.6]`). The interior's `doors` exit must mirror that with the concrete
   shape the travel handler expects: `target_scene` `res://game/scenes/town.tscn` and a
   `target_spawn` at/near the town `HOUSE` exterior door (lot door socket
   `[-35.56, 0.318, -2.04]`; the current fixture uses `[-35.56, 0.32, -1.5]`, just
   outside the door), so leaving the house lands the angler back at the same front door.
   The current fixture entry (`test_interior.json` → `exit_to_town`) has exactly this
   shape and is the template to copy.