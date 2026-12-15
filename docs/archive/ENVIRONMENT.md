# Environment plan (what we take from Gemini's HD-2D research)

Source: `research/GEMINI-HD2D-ENVIRONMENT.md` (Gemini Deep Research, 2026-12-09, from the Drive doc
"HD-2D Tenkara Environment Pipeline"). Reviewed by Claude 2026-12-09. This file is the DECISION record;
the research doc is background. Where they disagree, this file wins.

## Corrections to the research (it read an older repo state)
- It assumes 48-64 px characters at 32 px/m. We are moving the characters to ~110-122 px tall
  (angler v2, Nano Banana repaint). Its 32 px/m numbers are therefore HALVED everywhere below.
- Installed tools are Godot 4.7.2 (ok) and **Blender 5.3** (not 5.2 LTS).
- Its "[Verified]" tags on tool versions, star counts and PR numbers (godot-ai v4.3.1, PR #119970,
  mcp-for-blender v2.3.1, Material Maker 1.8 dates) were NOT checked by us. Verify before installing anything.
- Sections on local AI 3D (TripoSR etc.) are out of scope: environments are hand-built in Blender.

## Adopted decisions
1. **One pixel density for the whole world: 64 px per metre.** Character art pixel = environment texel =
   1/64 m (Sprite3D pixel_size 0.015625). A 1.8-1.9 m angler is ~115-122 px. Ground/rock tiles 128x128 px
   = 2 m x 2 m; trim sheets 256-512 px. Lossless import, Nearest filter (test nearest-mipmap-anisotropic for
   far ground shimmer, smoke test 4).
2. **Camera: narrow-FOV perspective, pulled back.** Topher played at FOV 28, 7.3 m away (~3.6 m visible
   vertically: "too close"). ART-3 moved it to FOV 32, offset (0, 6.4, 9.2) = 11.2 m, ~35 deg pitch, ~6.4 m
   visible, the most the OLD 64 px sprite can take (each art pixel is still ~5 screen pixels at 1080p). Once
   angler v2 (~120 px) is in, pull back further. Target: FOV ~26, pitch 32-35 deg, distance ~18-20 m, ~8.5-9 m
   visible vertically. Rule of thumb: at 1080p one art pixel should be ~2 screen pixels, the same scale the
   UI uses (catch panel fish at 2x). Tunables in Game.tuning (cam_fov, cam_base_offset_y/z). ART-3 item 4.
3. **Restrained post-processing.** DOF blur amount <= 0.10 (today 0.12) with a Settings toggle; light
   vignette; glow 0.25-0.40; AgX tonemap. Clarity of rises and the fly beats filters.
4. **Wading fix (Topher's R1 complaint).** Sprite3D on alpha-scissor (opaque pass, threshold 0.5) so the
   water draws over submerged legs; a water_y instance uniform darkens/wets the shins; a waterline ripple
   collar quad + footstep rings and splash particles; walking speed tapers 100% -> 60% with depth; deeper
   than ~0.65 m is impassable and LOOKS dark. Alpha-scissor also gives real sprite shadows.
5. **Sprite readability:** 1 px tinted dark outline (dark umber/indigo, not black), mild rim light, a soft
   contact shadow on dry ground that fades out in water. Use BILLBOARD_FIXED_Y, never full billboard.
   If low sun makes the flat-quad shadow razor thin, add a shadows-only cross quad.
6. **One flow field for everything.** Bake the stream into a flow/depth/turbulence map (StreamField:
   sample_world(xz) -> velocity, depth_at, turbulence) used by the water shader, fly drift (R3), fish AI and
   wading. Our existing `sample_current`/`lane_at` become thin wrappers over it. Floating leaves that ride it
   teach seams without UI.
7. **Ripples:** one shader ring buffer (16 slots: x, z, start time, amplitude) for fly landings, rises,
   wading steps. Persistent marks (wet bootprints) later, via DrawableTexture2D.
8. **Morning light:** low raking DirectionalLight3D (15 deg at dawn -> ~35 deg late morning, warm -> cream),
   sky ambient for cool shadows, AgX, low FogVolume mist over the water that thins as it warms, 1-2 fake
   sunbeam meshes. GI: start with sky ambient + SSAO + baked vertex AO; SDFGI optional later. Trading Post
   may use LightmapGI (needs a human click in the editor to bake).
9. **Cedar Brook level layout** (replaces the straight 6 m channel when we build the real stream): ~42 m S-curve,
   downstream to upstream: tailout by Wren's bench (shallow, learn stealth) -> main run with a visible seam ->
   lower pool + undercut bank (too deep to wade, cast across) -> boulder pocket water (3 hero boulders, a
   mid-stream gravel bar) -> shallow riffle (hatch is densest) -> cascade + plunge pool (trophy lie, cast from a
   dry ledge). Spots tie to the real tenkara habit of working ~4.5 m squares and the 80/20 holding rule.
10. **Mirror Pond:** ~25 x 20 m bowl, three stances (short pier, mossy boulder by the lily pocket for sight-
    fishing the koi, reed cove for wading); planar reflection at half resolution.
11. **Trading Post hub:** ~16 x 14 m clearing, clear sight line to Dot's porch; gyotaku catch board that fills
    with caught species (ties to the catalog), hatch chalkboard, fly-tying bench, rod rack.
12. **Agent-friendly structure:** Blender sources in `src_blender/` (gdignored), .glb exports with Godot import
    suffixes (-col, -colonly, -navmesh), small prefab scenes, spot/location data as .tres resources, headless
    `--import` + `--check-only` after every edit.
13. **Budgets (1440p60 on the 6700 XT):** <= 450 draw calls, <= 1,000,000 triangles, 1 shadowed sun + <= 2 local
    shadowed lights, FXAA or 2x MSAA (no TAA), GPU <= 12 ms.

## Order (fits after the fishing rework, not instead of it)
- Now, inside ART-3: camera pull-back (2) and character-scale plumbing at 64 px/m (1).
- With the angler v2 art: wading shader + collar (4), outline/rim/contact shadow (5).
- Fishing R3 (drift): build StreamField (6) and the ripple buffer (7) as part of it.
- Then the environment build (Phase 1.5 "real 3D world look"): smoke tests 1-6 from the research, morning
  light (8), Cedar Brook greybox in Blender with the 6 zones (9), dressing, then Mirror Pond (10), Trading Post (11).
