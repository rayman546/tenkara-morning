# T3b — Cedar Town barrier GLBs: orientation & flaw check (crew, tomato)

Installed with `tools/model-install --external ... --kind prop --source "SDXL + TRELLIS + pixelify"`,
then `godot --headless --path . --import`. Each shot was rendered with:

```
tools/model-shot game/assets/models/<name>.glb --area town --snap --at "0,0,0,1.5;2.2,0,90,1.5"
```

so every frame shows the prop at scale 1.5 twice: **left instance rot_y=0** next to the angler
(face-on to the camera), **right instance rot_y=90** to its right. The town area frame is 1600x900;
crops in `.crew-scratch/` are inspection-only, not committed.

Coordinate note: TRELLIS GLBs are Y-up, ~1 unit. In the game, +Z faces south (toward the camera),
+Y is away from the camera (north). These are external installs: there is NO `.kit.json` and no
manifest for them (only `.glb`, `.source.json`, `_pixel_tex.png`), so nothing scales or orients the
model for you — the numbers below are measured from the GLBs and the rendered frames.

## Local AABB (unscaled GLB, Y-up) → placement

| model | W(x) | H(y) | D(z) | long axis | rot_y for wide face / board facing south (+Z, camera) | rot_y across a N/S road (blocking) | rot_y across a 45° diagonal road |
|---|---|---|---|---|---|---|---|
| p_road_barricade_fence | 1.004 | 0.388 | 0.148 | X (width) | n/a (thin fence, faces both ways) | **0** (spans E–W) | 45 (or 135) |
| p_road_barricade_sawhorse | 1.001 | 0.736 | 0.407 | X (width) | n/a (A-frame, faces both ways) | **0** | 45 (or 135) |
| p_barrier_cart_crates | 0.528 | 0.772 | 1.006 | Z (length, handle end) | 0 points the handle end at the camera; 90 shows its long side | **90** (long side across the road = blocking pose) | 45 |
| h_notice_a | 0.558 | 0.998 | 0.294 | Y (board height), board width in X, face normal in Z | **0** (board face toward camera; board is double-sided so 180 is identical) | **0** (or 180) — the board must be perpendicular to the road, i.e. spanning E–W; rot 90 would put the board parallel to a N/S road | 45 |

## Measured sizes (no manifest height is applied by the tool)

At scale 1 the raw GLB is ~1 unit; the shot used scale 1.5. Measured W(x) x H(y) x D(z):

| model | scale 1 | scale 1.5 (as shot) |
|---|---|---|
| p_road_barricade_fence | 1.00 x 0.39 x 0.15 m | 1.50 x 0.58 x 0.22 m |
| p_road_barricade_sawhorse | 1.00 x 0.74 x 0.41 m | 1.50 x 1.10 x 0.61 m |
| p_barrier_cart_crates | 0.53 x 0.77 x 1.01 m | 0.79 x 1.16 x 1.51 m |
| h_notice_a | 0.56 x 1.00 x 0.29 m | 0.84 x 1.50 x 0.44 m |

A road-blocking barricade needs an **explicit ~2-3x scale in the area data**: a scale-1 fence is
only 39 cm tall (knee-high at best); even at the shot's 1.5 it is 58 cm. At 3x the fence is ~3.0 m
wide x 1.16 m tall, which matches a ~3 m road gap.

## Placement caveat: origins are at MID-HEIGHT, not the floor

All four GLBs have their origin at mid-height (AABB min y is negative: fence -0.203, sawhorse
-0.371, cart -0.392, sign -0.495). Placing them at ground level with no y offset — what
`model-shot --snap` does — sinks roughly half of each prop into the ground. The frames confirm it:
the fence renders knee-high with its lower rail at/below ground level, and the sign's hanging
sheets reach the ground. **town.json placement must offset each prop by y = +|min_y| x scale**
(or re-center the GLB on a floor origin before installing), or the barriers will be half-buried.

## What I saw in each frame (label: TESTED — frames and crops opened)

### p_road_barricade_fence (`shots/models/p_road_barricade_fence_town.png`)
- rot 0 (left): a low split-rail fence at the angler's feet running left–right across the frame,
  three posts and horizontal tan/brown rails; correct orientation to block a N/S road with rot_y=0.
- rot 90 (right): a clearly readable fence receding into depth (near post plus rails), rendered
  near-black because it sits in shadow/unlit. **Caveat: all four rot-90 copies in this shot read as
  near-black silhouettes** — that is the shot's lighting, not the models' materials.
- Flaws: the **white rail patch is visible** — a wide white band on the lower rail right of centre
  (clearly brighter than the wood). The **grass-tuft artifacts** show as small green/white pixel
  clumps *under* the rail rather than at the post bases. Both are visible at prop scale in town
  light; neither is disqualifying at game camera distance.

### p_road_barricade_sawhorse (`shots/models/p_road_barricade_sawhorse_town.png`)
- rot 0 (left): a chunky pale A-frame structure, two side frames joined by a low rail, nothing thin.
- rot 90 (right): edge-on dark (near-black) silhouette — an A-frame outline in shadow.
- Flaw: the pale/washed look is **the atlas itself, not just the morning light**:
  `p_road_barricade_sawhorse_pixel_tex.png` has large pale planes (greys/tans around RGB
  180,178,179 and 198,155,119 cover ~13% of the texel area, alongside dark browns), and those light
  patches land on the broad A-frame faces, so it renders near-white in engine. A warm grade or a
  texture repaint would address it at the source; grading alone will only partly hide it.

### p_barrier_cart_crates (`shots/models/p_barrier_cart_crates_town.png`)
- rot 0 (left): mostly hidden behind the angler; reads as a small stand/cart with the handle end
  toward the camera.
- rot 90 (right): the crate box is clearly visible with a **visibly EMPTY interior** (dark empty
  bed inside the rim). The curved handle assembly stands **clearly DETACHED from the crate** — a
  wide gap of bare road between the crate and the handle piece (visible floating/detached-part
  flaw). **No wheel is discernible** in the frame; the claim that a wheel reads cannot be supported.
- The pink spot under the handle was NOT visible at this zoom/scale; if it exists it is sub-pixel
  at game distance. NOT A BUG at placement scale — but the detached handle is, and the cart should
  not be placed as one assembled object without re-checking at placement scale.

### h_notice_a (`shots/models/h_notice_a_town.png`)
- rot 0 (left): a wooden board on posts, facing the camera. The angler occludes the middle of the
  copy, so the full board face is unverified: what is visible are white paper patches on the board
  and two white sheets showing at the bottom edge.
- rot 90 (right): edge-on — a thin dark post-and-board silhouette in shadow; confirms the board
  face normal is local Z.
- No other flaws beyond what the manifest says (no text on the board; acceptable for a trail sign).

## Conclusion for area placement (town.json owner)
- Fence and sawhorse: rot_y = 0 to span an E–W line / block a N/S road; rot_y = 45 for a diagonal
  spoke. Do NOT ship at 90 — they go edge-on.
- Cart: park across a N/S road at rot_y = 90 (long side blocking); rot 0/180 points the handle
  end at/away from the camera.
- Notice board: rot_y = 0 (or 180) to face the player/camera; also 0 to stand across a N/S road.
- Scale up (~2-3x for the barricades) AND offset y by +|min_y| x scale — the raw installs are
  sub-metre and half-buried at ground level otherwise.