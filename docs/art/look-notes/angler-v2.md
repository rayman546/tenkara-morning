# Angler v2 look-dev review — rod-in-hand frames (review-frames)

## What was built
- `game/scenes/angler_v2_review.tscn` + `game/scripts/angler_v2_review.gd`: a look-dev stage that copies
  the `angler_preview.gd` HD-2D rig (same sky/fog/filmic env, sun 1.7 W warm, DOF camera fov 28 at
  (0, 3.0, 6.2) looking at (0, 0.95, 0), grass box + stream box + boulders). One `CharacterSprite`
  `setup("angler")` at the origin, body processing disabled; `stage(anim, view[_mirror], frame)` drives an
  exact pose (`view`/`flip_h`/`frame_index` set directly, `_apply()`), `_mirror` = facing right for
  side/front34. A tapered bamboo ribbon rod (ImmediateMesh triangle strip, unshaded, vertex-coloured
  0.16/0.09/0.03 → 0.30/0.19/0.07, 3 cm → 1 cm half-width — the AreaBase ribbon recipe) is redrawn every
  frame from `CharacterSprite.hand_position()`, 1.3 m long, leaning ~45° up, forward (away from camera)
  and to screen-right so the lean reads on screen and the whole ribbon stays inside the frame.
- `verdict()` is honest, not short-circuited: `review_ready` = every `stage()` call succeeded
  (`_staged_ok`/`_staged_count`), `rod_attached` compares the first (grip) segment centre that actually
  landed in the mesh (`_mesh_base`, recorded inside `_draw_ribbon`) against a fresh `hand_position()`.
  Latest check printed `{"frames":17,"review_ready":true,"rod_attached":true,"rod_base_gap_m":0.0}`.
- `tests/scenarios/angler_v2_review.json` stages and shoots the 17 poses below, then evals `verdict()`.

## Sprite facts (read from `game/assets/characters/angler/manifest.json`)
- 5 views `front/front34/side/back34/back`; 8 anims (idle 4, walk 6, run 6, wade 6, cast 12, hookset 4,
  fight 6, net 6); cell 128×128, `ppu: 64` → 2.0 m tall, anchor [64, 127] (feet on the node origin).
- Measured on `idle_front34_0`: opaque content ≈ 107 px tall × 39 px wide (norm target 112 px content),
  22 colours in that single frame (pipeline palette 40). `hand_r` present per `[anim][view][frame]`
  (`[x, y]` metres from the feet anchor, x negated when flipped), e.g. walk/side/f2 = [-0.20, 1.00],
  run/side/f2 = [-0.40, 1.03], cast/side/f0 = [-0.28, 1.49], cast/front/f4 = [-0.15, 1.19],
  fight/side/f2 = [-0.32, 1.51], net/side/f2 = [-0.55, 1.21].
- Cast/hookset/net frames are painted markedly darker than the walk/idle set (measured mean RGB of opaque
  pixels: cast_side ≈ (111, 108, 84) vs idle_front34 ≈ (149, 113, 80)); that dark read is in the source
  art, not the render.

## First-pass defects found by review (fixed in this revision)
- The first rod was near-vertical (up 1.18 + only 0.55 away-from-camera, which reads vertical on screen)
  and its tips ran off the top frame edge in `08/09/10_cast_side`, `12_fight_front34_f0` and
  `15_net_side_f2`; the AreaBase vertex colours washed to a pale cream line through the filmic tone pass.
  Fixed by the 3-axis ~45° lean + darker vertex colours (rod now samples ≈ (195, 170, 120) on screen,
  a yellow-brown diagonal, tip inside the frame in all 17 poses).
- `verdict()` first reported `review_ready` unconditionally and compared `_rod_base` to the hand after
  assigning `_rod_base = hand` (tautological). Replaced as described above.

## Frames (gshot, GSHOT_FAST, all 17 re-opened after the fix — shots/angler_v2_*.png)
- **01 idle_front34**: 3/4 front pose, hat, olive vest, tan trousers, brown boots; rod base on his right
  hand, diagonal yellow-brown ribbon up-right, full length in frame; feet planted, shadow under him.
- **02 idle_side**: side view facing screen-left, landing net on the back; rod base behind the torso at
  the far-side hand (base hidden by the body), ribbon fully visible from behind the shoulder up-right.
- **03 walk_front34 f4 (mirrored)**: faces screen-right (mirrored draw), mid-stride with the near boot
  forward; rod grip on his screen-right hand — reads attached, tip in frame.
- **04 walk_front34 f5 (mirrored)**: mirrored again, opposite stride beat of f4 (legs and arm swing
  swapped); same grip placement. The two mirrored frames differ correctly.
- **05 walk_side**: side walk, deep stride; the rod base sits behind the torso (far-side hand per
  hand_r), the ribbon emerges above the shoulder and stays fully in frame.
- **06 run_side**: forward-leaning run, net swinging on the back; the ribbon base floats at chest height
  just left of the torso — the manifest hand ([-0.40, 1.03]) is higher and further forward than the
  drawn front hand in this frame, so the base reads slightly detached, in front of the runner. Flagged,
  not edited (hand_r lives in the character manifest, outside this job's owns).
- **07 wade_side**: upright wading stance, one boot stepped forward; rod base behind the torso at the
  far-side hand, ribbon fully visible, tip in frame.
- **08 cast_side f0**: full dark-olive pose (source art, see above); arm extended forward at shoulder
  height; the ribbon base now sits on the extended hand and the whole diagonal stays in frame.
- **09 cast_side f4**: mid-cast, arm extended; base on the extended hand, rod crosses above the hat,
  tip inside the frame (was clipped in the first pass).
- **10 cast_side f8**: late cast, arm still forward; same as 09 — base on the hand, tip in frame.
- **11 hookset_side f1**: dark art; raised arm; rod base on the raised hand, ribbon up-right, in frame.
- **12 fight_front34 f0**: bright front34, both elbows in and hands up at chin height — a clear boxing
  guard; rod base at the raised rod hand, diagonal up-right, tip now well inside the frame (first pass
  clipped it). Guard reads well.
- **13 fight_front34 f2**: guard holds, weight shifted, near boot planted; rod unchanged, in frame.
- **14 fight_side f2**: side view of the guard, both arms raised in profile, knees bent; rod base at the
  front hand, legible in profile.
- **15 net_side f2**: dark art; net extended forward/down; the rod base sits at shoulder height left of
  the head while the drawn hands work the net lower and forward — hand_r ([-0.55, 1.21]) does not land on
  a drawn hand, so the base reads detached here. Tip now in frame (first pass clipped it). Flagged, not
  edited.
- **16 idle_back**: back view, landing net hanging between the shoulder blades; rod rises from behind
  the right shoulder (base hidden by the body), diagonal up-right, fully in frame.
- **17 cast_front f4**: front view, dark-olive art, both drawn hands hang at his sides; the rod base
  floats at his left shoulder (hand_r y = 1.19 puts the hand ~0.4 m above the drawn hands) and the
  ribbon crosses up-right behind the head. hand_r does not match the drawn pose — flagged, not edited.

## Rough edges
- Cast/hookset/net frames are painted much darker than the rest of the set (source-art issue for
  tools/npc-sprite / the paint pass, not this stage).
- hand_r does not match the drawn hand in `run_side` f2 (slightly high/forward), `net_side_2` and
  `cast_front_4` (well above the drawn hands); the ribbon base therefore floats in those three poses.
- The procedural rod is review-only scaffolding in this scene; the game's own rod is AreaBase's
  (untouched, as is CharacterSprite/angler.gd).

Labels: check run TESTED (`review_ready:true frames:17 rod_attached:true`, CREW-CHECK PASS); every frame
above opened and described in this revision; the hand/socket claims in 06/15/17 come from the manifest
numbers plus the opened frames.