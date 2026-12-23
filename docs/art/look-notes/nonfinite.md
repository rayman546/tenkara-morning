# Non-finite transform flood at Heron Reach (reed_marsh) — nonfinite-2

Error: `ERROR: Condition "!v.is_finite()" is true. at: instance_set_transform
(renderer_scene_cull.cpp:1000)`, flooding the log of a real play session: reed_marsh,
autumn 16:00, rain, walking view, fishing state IDLE, two fish in the creel, after the
angler had cast, fought, landed and waded. An earlier 45-minute walk-and-travel-only hunt
could NOT reproduce it (it needs a kept fish + refill + wade-scatter to move a shadow to
the bad spot).

## Reproduced

Yes. `tools/gshot --autoplay natural:reed_marsh` (seeds 1–4) alone does not show it —
the bot runs the fishing model without scene frames. Repro recipe (`.crew-scratch/`
scenarios): autoplay the area, switch to `reed_marsh.tscn`, walk the angler with keys
(D/W/A/S) into the water, wait past the 11 s last-fish refill, scan the tree after each
step. Seed 1 flooded with 1000+ `is_finite` errors; the scan named the node:
`/root/ReedMarsh/FishShadow_14` (lane `pier_drop`, pos `(-5.85, 0.0, 0.286)`).

## The node

`FishShadow_14` — one of the per-shadow `MeshInstance3D` nodes built by
`AreaBase._update_shadow_visuals` (game/scripts/area_base.gd). It was a refilled shadow
(the lane's last fish had been kept; the 11 s refill spawned a new id at the lane edge).

## The cause

The shadow sat at the `pier_drop` lane edge, exactly under the pier bridge deck
(bridge `pier`: pos `(-5.0, 0.499, 1.05)`, width 1.7 → deck covers x ∈ [-5.85, -4.15]).
`AreaGeo.ground_y` returns the walkable deck height there, so
`AreaGeo.water_level(-5.85, 0.286)` reads dry (NAN) — correct for the wade rules, but
`_update_shadow_visuals` consumed it unguarded:

```gdscript
var wy := float(f.call("water_y_at", p.x, p.z))   # NAN under the deck
node.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, wy + 0.01, p.z))
```

→ a NaN global transform, re-set every frame while the shadow stays visible → the
renderer rejected it every frame → flood. The same unguarded consumption existed in the
fight shadow (`_fish_shadow.position` from `water_y_at`, area_base.gd ~line 2783):
`Fishing.clamp_aim_point` can return a dry point (no water within reach → `Vector3(x, 0.0, z)`),
so a fight near a dry bank could NaN the fight shadow too.

Ruled out along the way (finite by construction): `_fish_shadow.scale` (`fight_len` from
a rolled length, `sc_f` from the clamped 1–5 fish tier), zero-length normalisations in
`FishShadows._wander` / `_random_point_in_lane` / the dart step (all guarded),
`character_sprite` (`set_view_pitch` rejects non-finite pitch; tilt basis orthonormalised),
`foreground_props` (built once from RNG at load), line/chain/fly markers (mesh vertices,
not node transforms; `drift.fly_pos` stays finite).

## The fix

Fix where the bad value is written, not a blanket guard:

- `_update_shadow_visuals`: when `water_y_at` is not finite at the shadow position, the
  node is hidden (`visible = false`, skip placement) instead of receiving a NaN transform.
- `_update_fishing_visuals` (FIGHTING): same — non-finite water height hides `_fish_shadow`
  (position + scale only written on a finite height).

## Before / after error counts

- Before (seed 1 repro scenario): 1029 `Condition "!v.is_finite()"` lines; tree scan
  named `FishShadow_14`.
- After: 0 `is_finite` errors on seeds 1, 2, 3 (walk scenarios) and 0 on
  `--autoplay natural:reed_marsh` seeds 1–4; tree scans return `[]`.

## Test

`tests/test_nonfinite.gd::test_dry_pier_shadow_keeps_finite_transform` — parks one visible
shadow at the dry pier-edge spot, asserts `water_level` there is NAN (the precondition),
runs `_update_shadow_visuals` once, then requires every `FishShadow*` node to keep a
finite global transform and the dry shadow to be hidden. Verified RED before the fix
(`non-finite: [&"FishShadow_1"]`), GREEN after.