# **Building HD-2D 3D Environments for Tenkara Morning in Godot 4.7**

To turn the gray-box spaces of *Tenkara Morning* into cohesive, readable HD-2D environments on Omarchy Linux with an AMD Radeon RX 6700 XT (12 GB VRAM) and Godot 4.7.2-stable (Forward+ on Vulkan/RADV), build around a **hand-modeled, low-poly Blender 5.2 LTS environment kit textured at a locked 32–40 pixels-per-meter (PPM) texel density**, viewed through a **25°–28° narrow-FOV perspective camera pitched at 32°–35°**, and anchored by a **custom Reverse-Z depth-aware water and alpha-scissored wading pipeline** that shares a single spline-baked flow map between shaders and fish AI. This architecture directly resolves both of your current blockers—sinking 2D Sprite3D characters cleanly beneath the water surface and turning Cedar Brook into a readable mountain stream with real banks, depth gradients, and current seams—while staying well within a 60 fps 1440p frame budget on your RX 6700 XT.

Throughout this report, every claim is tagged as \[Verified\] (with inline citations), \[Unconfirmed\] (community consensus, unavailable primary data, or untested specifically on Godot 4.7.2 + AMD Linux), or \[Estimate\] (engineering budgets, shader implementations, and design parameters tailored to *Tenkara Morning*). All recommended tools run locally on Linux with AMD hardware, require no CUDA or cloud services, and flag explicit licenses.

## **Executive Summary**

Turning a playable gray-box fishing prototype into an atmospheric HD-2D release requires solving two coupled problems: matching 48–64 px character sprites to dynamically lit 3D sets without visual dissonance, and making water legible enough that players can practice real tenkara streamcraft. The summary below outlines the recommended strategy across all six production pillars.

|  |  |  |
| :-: | :-: | :-: |
| Domain | Recommended Architecture | Rationale & Hardware Fit (RX 6700 XT, Linux) |
| \*\*1. Art Direction & Camera\*\* | Lock world texels to 32 px/m (pixel\\\_size = 0.03125 m) or 40 px/m (0.025 m) \\\[Estimate\\\]; 25°–28° FOV perspective camera at 32°–35° pitch \\\[Estimate\\\]; AgX tonemapping, gentle optional tilt-shift DOF, restrained bloom \\\[Verified\\\]. | Places 48–64 px sprites cleanly in 1.50–1.75 m human scale \\\[Verified\\\] while avoiding the heavy blur and blown-out highlights frequently criticized in commercial HD-2D games \\\[Verified\\\]. |
| \*\*2. Sets & Asset Pipeline\*\* | Hand-sculpted modular Blender 5.2 LTS meshes exported via glTF 2.0 (.glb) \\\[Verified\\\]; pixel-snapped trim sheets + crisp world triplanar + vertex-color blending \\\[Estimate\\\]; MultiMeshInstance3D + SimpleGrassTextured (MIT) \\\[Verified\\\]; Material Maker 1.8 (MIT) + ComfyUI/Qwen-Image (MIT weights) \\\[Verified\\\]. | Heightmap terrain plugins (Terrain3D, HTerrain) cannot model undercut banks or tight plunge pools \\\[Estimate\\\]. Local image-to-3D is limited to TripoSR (MIT, \\\~6 GB VRAM) for rock/prop blockouts because TRELLIS.2 (24 GB) and Hunyuan3D 2.1 (29 GB) exceed 12 GB VRAM \\\[Verified\\\]. |
| \*\*3. Water & Wading\*\* | Single Path3D spline + baked StreamDataMap shared by shaders, Verlet drift, and fish AI \\\[Estimate\\\]; Reverse-Z hint\\\_depth\\\_texture stream water \\\[Verified\\\]; half-res planar reflection (PlanarReflector-CPP or custom SubViewport) for Mirror Pond \\\[Verified\\\]; ALPHA\\\_SCISSOR\\\_THRESHOLD Sprite3D wading + 16-slot shader ripple buffer \\\[Verified\\\]. | Fixes the "walking on top of water" transparency-sorting bug natively via opaque depth writes \\\[Verified\\\] and delivers crisp mirror reflections on the pond despite Godot's transparent-SSR restriction \\\[Verified\\\]. |
| \*\*4. Morning Lighting & GI\*\* | Low raking DirectionalLight3D (14°–35° elevation) + ProceduralSkyMaterial cool fill + AgX + local FogVolume stream mist \\\[Verified\\\]; \*\*Sky + SSAO + optional half-res SDFGI\*\* for outdoor dawn-to-morning shift \\\[Estimate\\\]; \*\*LightmapGI + AreaLight3D\*\* for Cedar Trading Post \\\[Verified\\\]. | LightmapGI cannot shift sun angles dynamically and cannot be baked via MCP \\\[Verified\\\]. Native Wayland HDR output works on Hyprland in Godot 4.7 Forward+ \\\[Verified\\\]. |
| \*\*5. Level Design\*\* | Cedar Brook as 3–4 camera screens (\\\~40–42 m) of linked \\\~4.5 m tenkara squares covering tailout, run, pool, undercut bank, pocket water, riffle, and plunge pool \\\[Verified\\\]; \*A Short Hike\*-style landmark sight lines \\\[Verified\\\]; diegetic depth/foam wading boundaries \\\[Estimate\\\]. | Aligns level geometry directly with the trout 80/20 holding rule so visual water cues teach fishing strategy without HUD clutter \\\[Verified\\\]. |
| \*\*6. Agent Pipeline & Perf\*\* | Compositional .tscn prefabs + .tres Resource spot definitions \\\[Verified\\\]; hi-godot/godot-ai (MIT) + ahujasid/mcp-for-blender (MIT) + headless CLI checks \\\[Verified\\\]; budget ≤450 draw calls and ≤250k triangles for 60 fps @ 1440p \\\[Estimate\\\]. | Plain-text .tscn/.tres files keep diffs clean for Gemini in Antigravity \\\[Verified\\\] while Godot 4.7.2-stable (post AMD VGPR fix) gives strong RADV headroom \\\[Verified\\\]. |

## **1. HD-2D Environment Art Direction and Metric Scale**

### **Lessons from Octopath Traveler, Triangle Strategy, and Live A Live**

Square Enix's HD-2D catalog (*Octopath Traveler I & II*, *Triangle Strategy*, *Live A Live*, and *Octopath Traveler 0*) relies on **diorama-scale, low-to-medium-poly 3D environments wrapped in pixel-art-styled tileables and trim sheets, unified through modern dynamic lighting, depth of field, and color grading** \[Verified\]. In interviews, producer Tomoya Asano has stressed that persuasive HD-2D demands pixel-art craft in both sprites and backgrounds—simply downsampling photorealistic 3D art looks like degraded image quality rather than an intentional aesthetic \[Verified\]. Team Asano has also noted that they maintain no single rigid HD-2D "bible" across partner studios and that the style "costs more than people think" because nuanced lighting, particles, and set dressing must elevate relatively simple geometry \[Verified\].

Primary Square Enix engineering specifications—exact scene triangle budgets, texture sizes, and camera FOV figures—are **not publicly documented** in official postmortems \[Unconfirmed\]. However, technical breakdowns and community analyses point to three dependable design rules and one major pitfall \[Verified\]. First, **model silhouettes and light-catching bevels while painting surface micro-detail**: 3D models need enough geometric structure (stepped boulders, recessed cabin windows, protruding roof eaves, beveled boardwalk planks) to cast convincing directional shadows and hold ambient occlusion, whereas bark grain, mortar lines, and moss flecks belong in low-resolution pixel textures (typically 64×64 to 256×256 px per tile or trim strip) \[Unconfirmed\]. Second, **avoid the post-processing backlash**: player critiques of *Triangle Strategy*, *Octopath Traveler*, and *Star Ocean: The Second Story R* repeatedly criticize aggressive tilt-shift blur that makes small spaces feel fuzzy, overly harsh daytime bloom/exposure that washes out sprites, and sepia color grading that flattens environmental variety \[Verified\]. For a fishing game where spotting subtle rise dimples and drifting flies is central to gameplay, **visual clarity must beat heavy filter stacks** \[Estimate\]. Third, **enforce unified stylization across all materials**: mixing hyper-detailed realistic foliage with pixelated characters produces immediate visual friction \[Verified\], so riverbed cobbles, cedar foliage, and cabin timber should all share a consistent pixel-snapped brushwork language \[Estimate\].

### **Pixels-Per-Meter (PPM), Texel Density, and Camera Framing**

Because your character sprites are rendered from an MPFB2 rig at **48 to 64 px tall**, locking your entire 3D world to one deterministic **Pixels-Per-Meter (PPM)** constant ensures that an environment texel on a boulder matches the physical screen size of a pixel on the angler's jacket \[Estimate\]. Treating an angler's height as 1.60 m (cozy stylized proportions) or 1.75 m (realistic proportions) produces two clean metric standards, plotted below alongside exact narrow-FOV perspective camera geometry \[Verified\].

If your characters occupy roughly 50–56 px of a 64 px sprite canvas, **lock to 32 px/m (Sprite3D.pixel\_size = 0.03125 m)**; if they fill the full 64 px height, use **40 px/m (pixel\_size = 0.025 m)** \[Verified\] \[Estimate\]. The 32 px/m target is particularly clean for environment authoring because it aligns 1:1 with power-of-two textures: a 64×64 px texture covers 2 m × 2 m, a 128×128 px tile covers 4 m × 4 m, and a 256×256 px trim sheet spans an 8 m architectural run \[Verified\]. For your environment texture budget, keep seamless ground/rock tiles at 128×128 px (or 256×256 px when you want reduced repetition across wide banks) and architectural trim sheets at 256×256 to 512×512 px \[Estimate\]. Import every pixel-art sprite and environment texture with **Compression Mode: Lossless** and **Texture Filter: Nearest** to prevent block compression artifacts from smearing crisp edges \[Verified\].

### **Camera Architecture: Narrow-FOV Perspective vs. Orthographic**

While classic 2.5D RPGs (*Final Fantasy Tactics*, *Xenogears*) relied on orthographic cameras to eliminate perspective distortion \[Verified\], **narrow-FOV perspective is the superior choice for** ***Tenkara Morning*** \[Estimate\]. Pure orthographic projection flattens water grazing angles, breaks natural Fresnel reflection falloff across a pond, and removes the subtle diorama parallax between foreground cedar boughs and background ridges \[Estimate\]. Positioning a **25°–28° FOV perspective camera pitched at 32°–35°**, roughly 18.0–20.3 m from the player (Closer Diorama framing, exposing \~16 m × 17 m of stream bed), yields near-orthographic sprite stability while preserving believable depth and water reflections \[Verified\] \[Estimate\].

To soften low-poly geometry without inducing the eye fatigue players report in heavy-DOF titles, drive subtle far-field and near-field depth of field via Godot's CameraAttributesPractical dynamically locked to the player's distance (dof\_blur\_far\_distance = player\_dist + 8 m, dof\_blur\_near\_distance = player\_dist - 6 m, restrained dof\_blur\_amount = 0.06–0.10), paired with a gentle screen-edge vignette (10–15%) and restrained bloom (glow\_intensity = 0.25–0.40, glow\_hdr\_threshold = 1.15) \[Estimate\]. Expose a **"Tilt-Shift Blur" toggle or slider in Settings**, since a vocal segment of HD-2D players prefers turning blur off \[Verified\]. Avoid purely screen-space Y-band tilt-shift shaders, because they blur the tops of tall vertical trees and upright characters standing squarely on the focal plane \[Verified\].

At a 32° camera pitch, a strictly vertical Sprite3D foreshortens vertically by cos(32°) ≈ 0.85 (about 15%) \[Verified\]. Either tilt character sprites slightly backward (15°–20°, stopping short of clipping into banks behind them) or bake the compensation directly into your Blender MPFB2 render camera pitch (25°–32°) \[Estimate\]. Avoid full spherical billboarding (BILLBOARD\_ENABLED), which causes quads to slice into nearby slopes and rocks \[Verified\]; use BILLBOARD\_FIXED\_Y or a fixed yaw-aligned quad instead \[Estimate\]. Although Godot 4.7 adds nearest-neighbor 3D viewport scaling for retro low-res 3D \[Verified\], *Tenkara Morning* benefits more from rendering 3D at **native 1080p/1440p** (canvas\_items stretch mode) so your procedural Bezier rod, Verlet fishing line, water reflections, and morning mist stay crisp alongside nearest-filtered pixel sprites \[Verified\] \[Estimate\].

### **Keeping Pixel Sprites Readable Against Detailed 3D Backgrounds**

Pixel sprites easily get lost against dappled foliage and sparkling ripples unless separated across four deliberate visual channels \[Estimate\]. First, enforce a **value and saturation hierarchy**: hold 3D environment albedos inside a calm, slightly desaturated mid-tone range (value 0.20–0.70 for mossy stone, damp earth, and cedar bark) while giving the angler, Wren, and Dot cleaner internal silhouettes, higher local contrast, and a warm focal accent (such as a straw hat, terracotta vest, or red fly pouch) \[Estimate\]. Second, bake a **1-pixel tinted dark outline** (deep cedar indigo or dark umber rather than stark pure black) during your Blender MPFB2 sprite pass—or apply a thin pixel-snapped spatial outline shader on Sprite3D—so silhouettes separate cleanly against both bright whitewater foam and shaded tree trunks \[Verified\] \[Estimate\]. Third, enable **controlled lighting on sprites** (shaded = true or a custom spatial shader) so characters naturally darken beneath cedar canopies and warm up in sunbeams \[Verified\]; to keep flat quads from turning muddy under low oblique morning light, add a subtle wrap/rim light term (RIM = 0.22, RIM\_TINT = 0.45) or export tangent-space normal maps directly from your MPFB2 Blender rig \[Verified\] \[Estimate\]. Fourth, **ground the feet**: pair real directional alpha-scissored shadows with a soft contact-shadow decal beneath the character's boots on dry land, fading it smoothly to zero once the angler wades into water \[Verified\] \[Estimate\].

## **2. Building Modular Environment Sets in Blender 5.2 LTS and Godot 4.7**

### **Terrain Choice: Hand-Modeled Blender Meshes vs. Terrain3D and HTerrain**

For compact, handcrafted fishing locations (25–45 m across) and a small trading-post clearing, **hand-modeled, sculpted terrain meshes built in Blender 5.2 LTS and exported via glTF 2.0 decisively outperform heightmap terrain addons** \[Estimate\].

|  |  |  |  |
| :-: | :-: | :-: | :-: |
| Terrain Option | Strengths | Key Limitation for \*Tenkara Morning\* | License & Godot 4.7 Status |
| \*\*Hand-Modeled Blender Meshes (Recommended)\*\* | Exact riverbed bathymetry (deep plunge pools beside shallow gravel bars), \*\*true undercut banks and overhanging roots\*\*, clean vertex-color wetness/material masks, agent-friendly modular .glb chunks \\\[Estimate\\\]. | Edits happen in Blender rather than via in-Godot sculpting brushes \\\[Estimate\\\]. | Native Godot 4.7 + Blender 5.2 LTS (MIT / GPL-3.0-or-later \\\[Unconfirmed in retrieved sources\\\]) \\\[Verified\\\]. |
| \*\*Terrain3D\*\* (TokisanGames/Terrain3D) | C++ GDExtension, GPU clipmap LODs, up to 32 textures, wetness painting, foliage instancing \\\[Verified\\\]. | Minimum region size is 64 × 64 m \\\[Verified\\\]; heightfields \*\*cannot represent undercut banks or rock overhangs\*\*; heavy for 3 small dioramas \\\[Estimate\\\]. | \*\*MIT\*\*; v1.1.0-stable supports Godot 4.3–4.8+ on Linux \\\[Verified\\\]. |
| \*\*HTerrain\*\* (Zylann/godot\\\_heightmap\\\_plugin) | Pure GDScript heightmap sculpting, splatmap painting, slope brushes \\\[Verified\\\]. | Same heightfield undercut limitation; \*\*no longer in active feature development\*\* (bug fixes only, with script-load issues reported on 4.4/4.5) \\\[Verified\\\]. | \*\*MIT\*\*; maintenance-only \\\[Verified\\\]. |

Sculpt Cedar Brook's terrain in Blender as **3 to 4 interlocking modular riverbed-and-bank chunks** (12–15 m long each) complemented by separate sculpted undercut bank caps and mossy boulders \[Estimate\]. This gives you crisp 1.2–1.6 m holding pools directly adjacent to 0.20 m wadeable gravel bars without fighting heightfield texel quantization.

### **Modular Kit and Blender-to-Godot glTF 2.0 Workflow**

Blender **5.2 LTS** (supported through July 2028) is the current stable Linux foundation \[Verified\]. Organize your assets into five focused .blend source libraries—env\_rocks.blend, env\_banks\_terrain.blend, env\_foliage\_cedar.blend, env\_props\_fishing.blend, and env\_trading\_post.blend—kept outside res:// (or hidden behind .gdignore) and exported as clean **glTF 2.0 (.glb)** files into Godot \[Verified\] \[Estimate\]. Prefer explicit .glb exports (or .gltf with external textures for readable Git history) over raw .blend auto-import so headless Godot CI runs never stall invoking Blender \[Verified\].

Before exporting any modular piece, apply scale (Ctrl+A → Scale), keep +Y up and metric units (1 m), align object pivots consistently (base center for trees/rocks, corner snap points for boardwalks and cabin logs), and **enable Backface Culling in Blender's material settings**—otherwise Godot imports Blender materials double-sided, wasting fragment fill rate \[Verified\]. Use Godot's built-in node-name import suffixes so collision and navigation generate automatically with zero paid pipeline plugins: -col for static trimesh terrain/banks, -convcol for convex rock/log colliders, -colonly for invisible smooth wading boundaries, and -navmesh for pre-authored navigation surfaces \[Verified\]. (While Michael Jared's *Blender-Godot Pipeline* v2.5.5b supports Blender 5.0+, its Blender-side addon is distributed via Superhive rather than purely free/MIT \[Verified\], and Godot's native suffixes already cover your modular kit cleanly.) Inside Godot 4.7, take advantage of **3D vertex snapping (B)** to join modular boardwalks and logs tightly, the **per-axis 3D Ruler (Shift)** to verify 4.5 m tenkara reaches, and **Path3D collider snapping** to trace the stream centerline directly onto the imported riverbed \[Verified\].

### **Texturing Strategy: Pixel-Snapped Trim Sheets vs. Triplanar vs. Vertex Color**

No single texturing method suits every surface in an HD-2D diorama; combining all three plays to each technique's strengths \[Estimate\].

|  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: |
| Technique | Ideal Assets in \*Tenkara Morning\* | Pros | Cons | Godot 4.7 Support |
| \*\*Pixel-Snapped Trim Sheets & Atlases (Nearest)\*\* | Cabin logs, cedar shingles, boardwalks, signs, benches, bridges, crates \\\[Estimate\\\]. | Authentic HD-2D crispness; exact 32 px/m texel lock; shared materials slash draw calls \\\[Verified\\\]. | Requires disciplined UV layout and texel-density scaling in Blender \\\[Verified\\\]. | Native (StandardMaterial3D, Nearest filter, Lossless import) \\\[Verified\\\]. |
| \*\*World-Space Triplanar Shader (Crisp / High Sharpness)\*\* | Sculpted stream banks, cliff ledges, mossy boulders \\\[Estimate\\\]. | Eliminates UV stretching on steep slopes; lets you rotate/scale rocks while locking exact 32 px/m pixel size \\\[Verified\\\]. | 3× texture fetches per layer (trivial on RX 6700 XT); use high blend\\\_sharpness (8.0–16.0) or dominant-axis selection so pixel edges don't blur at seams \\\[Verified\\\]. | Native (StandardMaterial3D uv1\\\_world\\\_triplanar or custom spatial shader) \\\[Verified\\\]. |
| \*\*Vertex Color Blending (RGBA Splat + AO/Wetness)\*\* | Riverbed cobbles → gravel → dark pool silt → mossy bank transitions \\\[Estimate\\\]. | Minimal runtime overhead \\\[Verified\\\]; direct artistic control painted in Blender; R/G/B blend 4 terrain textures while Alpha stores \*\*baked crevice AO\*\* \\\[Verified\\\] \\\[Estimate\\\]. | Transition sharpness tracks mesh density (0.3–0.5 m quads on riverbeds work smoothly) \\\[Estimate\\\]. | Native (COLOR varying in spatial shaders; glTF 2.0 exports Blender Color Attributes) \\\[Verified\\\]. |

For terrain and banks, write one **hybrid world-space triplanar + vertex-color shader** using nearest-neighbor sampling locked to 0.25 tiling per meter (128×128 px tile = 4 m × 4 m at 32 px/m), blending river cobble, dry gravel, mossy loam, and cedar duff via height-weighted vertex colors while automatically darkening albedo and lowering roughness (0.85 → 0.15) within 0.15 m above the waterline for realistic damp stream banks \[Verified\] \[Estimate\].

### **Foliage, Scattering, and Wind Sway**

Mix sculptural 3D foliage with instanced grass tufts rather than relying solely on flat billboards \[Estimate\]. Model hero **cedar trees** with grooved low-poly trunks, faceted foliage clumps, and loose pixel-art leaf cards, then transfer normals from a smooth proxy sphere/cone in Blender (Data Transfer → Custom Normals) so each canopy shades as one soft, readable volume rather than noisy intersecting triangles \[Verified\] \[Estimate\]. Render bank grasses, sedges, ferns, and clover as crossed-quad or 3-blade mesh tufts using ALPHA\_SCISSOR\_THRESHOLD, instanced via **MultiMeshInstance3D** so thousands of blades collapse into single draw calls \[Verified\] \[Estimate\].

For placement on Linux/Godot 4.7, use **SimpleGrassTextured (v2.1.1, MIT)** to brush river-edge sedges and ferns onto your StaticBody3D banks; it supports custom meshes, pixel textures, player parting via SimpleGrass.set\_player\_position(global\_position), and baked heightmaps—just avoid pairing it with TAA, which causes MultiMesh grass flicker on some Godot 4 setups \[Verified\]. Pair it with **ProtonScatter (v4.1, MIT)** for procedural, non-destructive placement of background cedars, riverside cobbles, and fallen twigs along exclusion paths that keep trails and casting lanes open \[Verified\]. Drive unified GPU wind sway by painting vertex color Red = 0.0 at roots/trunks and 1.0 at blade tips/outer boughs in Blender, displaced in the vertex shader by shared global uniform wind direction and traveling gust waves \[Verified\].

### **Local AI Tooling on AMD RX 6700 XT (12 GB VRAM, Linux): Reality Check**

Your RX 6700 XT (gfx1031, RDNA2, 12 GB VRAM) sits outside AMD's official enterprise ROCm list, yet runs ComfyUI locally on Linux via ROCm PyTorch (6 GB+ VRAM recommended for images) \[Verified\]. However, **12 GB VRAM strictly caps local image-to-3D choices**, and restrictive licenses rule out Tencent's models for broad commercial distribution.

Local AI delivers its highest payoff on **2D tileable textures and decals**, not full 3D assets \[Estimate\]. Combine **Material Maker 1.8** (MIT, native Linux/Vulkan, featuring a new Trimsheet node and automatic Godot material export as of October 2026 \[Verified\]) with **ComfyUI + Qwen-Image** (an AI model index lists Qwen-Image code and weights as MIT-licensed \[Verified\]—confirm the exact checkpoint LICENSE on Hugging Face before shipping) and seamless tiling nodes (ComfyUI\_MiraSubPack) to generate painted base albedos for pebbles, moss, bark, and shingles \[Verified\]. Downsample outputs to 128×128 or 256×256 px with palette quantization and generate matching normal/roughness maps in Material Maker \[Estimate\].

For **organic 3D prop blockouts**, **TripoSR** (flowtyone/ComfyUI-Flowty-TripoSR, **MIT license**, \~6 GB VRAM, reported running smoothly on AMD ROCm Linux \[Verified\]) can turn quick sketches into starting shapes for boulders, driftwood stumps, woven creels, or clay pots—always followed by Blender Decimate cleanup (150–600 triangles), clean UV unwrapping, and scale application \[Verified\] \[Estimate\]. Skip **TRELLIS.2** (MIT, requires 24 GB VRAM \[Verified\]) and **Hunyuan3D 2.0/2.1** (texture passes require 16–29 GB, with RX 6700 XT Linux/ROCm users reporting HIP out of memory errors \[Verified\], and Tencent's Community License excluding the EU, UK, and South Korea alongside a 1M MAU cap \[Verified\]). Hand-model all architectural kits, boardwalks, bridges, sculpted riverbeds, undercut banks, and hero cedar trees directly in Blender—AI topology breaks modular snapping, clean bevel shadows, and smooth walkable colliders \[Verified\] \[Estimate\].

## **3. Water, Flow, and Wading Systems**

### **Single Source of Truth: Shared Flow and Depth Field**

Water is simultaneously the centerpiece visual and the core gameplay board of *Tenkara Morning*. Following the unified-query pattern proven by Godot river systems like *Tributary* (where Water.flow\_at() returns the exact current vector scrolling the surface ripples \[Verified\]), drive shaders, fly drift, fish AI, and player wading from **one shared StreamDataMap** \[Estimate\].

First, snap a Path3D centerline onto Cedar Brook's imported riverbed collider using Godot 4.7's collider snapping \[Verified\], tagging width and turbulence profiles along the curve \[Estimate\]. Next, run a lightweight editor @tool baker that outputs a 256×256 RGBA16F texture (StreamDataMap, covering 48 m × 48 m at \~0.19 m per texel): **R and G** encode normalized 2D flow velocity (vx, vz) centered at 0.5 (fast chutes, slow bank margins, zero-velocity boulder pockets, reversed eddies); **B** stores vertical water depth (water\_surface\_y - riverbed\_y) sampled via PhysicsRayQueryParameters3D downward raycasts; and **A** stores surface turbulence (0.0 glassy pool to 1.0 choppy riffle/cascade) \[Estimate\]. At runtime, the **stream water shader** samples StreamDataMap in world XZ to advect normals, generate seam foam, and scale choppiness; **fish AI, Verlet fly drift, and floating leaves** query StreamField.sample\_world(pos\_xz) from the same CPU-side Image; and the **wading controller** queries StreamField.depth\_at(player\_pos) to slow footsteps, raise ripple collars, and block entry into deep pools (\>0.65 m) \[Estimate\].

### **Stream Water Architecture (Cedar Brook)**

In Godot 4.7 Forward+ (Vulkan), the depth buffer uses **Reverse-Z** (0.0 far, 1.0 near), so hint\_depth\_texture reconstructs view-space positions directly via vec4(SCREEN\_UV \* 2.0 - 1.0, raw\_depth, 1.0) without the legacy Godot 4.0–4.2 Z-remapping \[Verified\]. Computing **vertical depth** (world\_water\_y - world\_bed\_y) rather than view-ray length keeps shoreline foam collars and shallow-to-deep color transitions consistent across camera angles \[Verified\]. Because Godot 4's built-in Screen-Space Reflections only execute on **opaque** surfaces and ignore transparent water shaders \[Verified\], skip SSR on Cedar Brook entirely \[Estimate\]; instead, pair a static baked **ReflectionProbe** (UPDATE\_ONCE, box\_projection = true) capturing the cedar canopy with crisp Fresnel sky speculars (ROUGHNESS = 0.07–0.12) \[Verified\].

**Cedar Brook Node Setup (\[Estimate\]):**

1.  StreamWater (MeshInstance3D): Sculpted ribbon mesh conforming to the brook's downstream slope (0.25–0.35 m vertex spacing \[Verified\], cast\_shadow = OFF, gi\_mode = DISABLED).
2.  StreamCanopyProbe (ReflectionProbe): Bounds the brook corridor, update\_mode = UPDATE\_ONCE, box\_projection = true.

**Concrete Stream Water Shader (Godot 4.7 Forward+ Spatial Pseudocode, \[Estimate\] using verified Reverse-Z depth reconstruction):**

shader\_type spatial;  
render\_mode blend\_mix, depth\_draw\_never, cull\_back, diffuse\_burley, specular\_schlick\_ggx;  
  
uniform sampler2D depth\_tex  : hint\_depth\_texture, repeat\_disable, filter\_nearest;  
uniform sampler2D screen\_tex : hint\_screen\_texture, repeat\_disable, filter\_linear\_mipmap;  
  
uniform sampler2D flow\_data\_map : filter\_linear, repeat\_disable; // RG=flow, B=depth, A=turbulence  
uniform vec2 world\_min\_xz = vec2(-24.0, -24.0);  
uniform vec2 world\_size\_xz = vec2(48.0, 48.0);  
  
uniform sampler2D normal\_tex : hint\_normal, repeat\_enable, filter\_nearest;  
uniform sampler2D foam\_noise : repeat\_enable, filter\_nearest;  
uniform sampler2D caustic\_tex : repeat\_enable, filter\_nearest;  
  
uniform vec3 shallow\_color : source\_color = vec3(0.42, 0.56, 0.44);  
uniform vec3 deep\_color    : source\_color = vec3(0.08, 0.19, 0.22);  
uniform vec3 foam\_color    : source\_color = vec3(0.92, 0.96, 0.97);  
uniform float absorption\_depth = 1.4;  
uniform float foam\_depth\_max   = 0.22;  
uniform float refract\_strength = 0.018;  
  
// Interactive ripple ring buffer: xy = world XZ, z = start\_time, w = amplitude  
uniform vec4 ripples\[16\];  
  
varying vec3 v\_world\_pos;  
  
void vertex() {  
    v\_world\_pos = (MODEL\_MATRIX \* vec4(VERTEX, 1.0)).xyz;  
}  
  
vec3 sample\_flow\_normal(vec2 uv, vec2 flow\_dir, float speed, float t) {  
    float p0 = fract(t \* speed);  
    float p1 = fract(t \* speed + 0.5);  
    float blend = abs(2.0 \* p0 - 1.0);  
    vec3 n0 = texture(normal\_tex, uv - flow\_dir \* p0).rgb \* 2.0 - 1.0;  
    vec3 n1 = texture(normal\_tex, uv - flow\_dir \* p1).rgb \* 2.0 - 1.0;  
    return normalize(mix(n0, n1, blend));  
}  
  
void fragment() {  
    vec2 map\_uv = clamp((v\_world\_pos.xz - world\_min\_xz) / world\_size\_xz, 0.0, 1.0);  
    vec4 data = texture(flow\_data\_map, map\_uv);  
    vec2 flow\_vel = (data.rg \* 2.0 - 1.0) \* 1.8;  
    float turbulence = data.a;  
  
    // 1. Dual-phase flow normals + 16-slot interactive ripple rings  
    vec2 surf\_uv = v\_world\_pos.xz \* 0.35;  
    vec3 flow\_n = sample\_flow\_normal(surf\_uv, flow\_vel, 0.45, TIME);  
    vec2 ripple\_grad = vec2(0.0);  
    float ripple\_foam = 0.0;  
    for (int i = 0; i \< 16; i++) {  
        float amp = ripples\[i\].w;  
        if (amp \<= 0.001) continue;  
        float age = TIME - ripples\[i\].z;  
        if (age \< 0.0 || age \> 2.5) continue;  
        vec2 d = v\_world\_pos.xz - ripples\[i\].xy;  
        float dist = length(d);  
        float radius = age \* 1.6;  
        float ring = exp(-pow((dist - radius) \* 5.5, 2.0)) \* exp(-age \* 1.4) \* amp;  
        float wave = sin((dist - radius) \* 24.0) \* ring;  
        ripple\_grad += (d / max(dist, 0.001)) \* wave \* 0.45;  
        ripple\_foam += max(0.0, wave) \* 0.25;  
    }  
    vec3 combined\_n = normalize(vec3(  
        flow\_n.x \* (0.35 + turbulence \* 0.65) + ripple\_grad.x,  
        1.0,  
        flow\_n.y \* (0.35 + turbulence \* 0.65) + ripple\_grad.y  
    ));  
  
    // 2. Reconstruct submerged riverbed world position (Godot 4.3+ / 4.7 Reverse-Z)  
    float raw\_depth = textureLod(depth\_tex, SCREEN\_UV, 0.0).r;  
    vec4 view\_bed = INV\_PROJECTION\_MATRIX \* vec4(SCREEN\_UV \* 2.0 - 1.0, raw\_depth, 1.0);  
    view\_bed.xyz /= view\_bed.w;  
    vec3 world\_bed = (INV\_VIEW\_MATRIX \* vec4(view\_bed.xyz, 1.0)).xyz;  
    float vert\_depth = max(0.0, v\_world\_pos.y - world\_bed.y);  
  
    // 3. Depth-safe refraction (blocks refracting above-water wading legs or branches)  
    vec2 refr\_uv = SCREEN\_UV + combined\_n.xz \* refract\_strength \* clamp(vert\_depth \* 2.0, 0.0, 1.0);  
    float refr\_raw = textureLod(depth\_tex, refr\_uv, 0.0).r;  
    vec4 refr\_view = INV\_PROJECTION\_MATRIX \* vec4(refr\_uv \* 2.0 - 1.0, refr\_raw, 1.0);  
    refr\_view.xyz /= refr\_view.w;  
    if (refr\_view.z \> VERTEX.z) { refr\_uv = SCREEN\_UV; }  
    vec3 bed\_col = textureLod(screen\_tex, refr\_uv, clamp(vert\_depth \* 0.8, 0.0, 2.0)).rgb;  
  
    // 4. World-space projected caustics crawling across submerged cobbles  
    vec2 caust\_uv = world\_bed.xz \* 0.45 - flow\_vel \* TIME \* 0.12;  
    float caust = texture(caustic\_tex, caust\_uv).r \* (1.0 - smoothstep(0.1, 1.3, vert\_depth));  
    bed\_col += vec3(0.32, 0.36, 0.28) \* caust \* 0.55;  
  
    // 5. Beer-Lambert depth absorption  
    float depth\_t = 1.0 - exp(-vert\_depth / max(absorption\_depth, 0.05));  
    vec3 water\_col = mix(bed\_col \* mix(vec3(1.0), shallow\_color \* 1.6, 0.35), deep\_color, depth\_t);  
  
    // 6. Rock/bank edge foam + riffle whitewater + ripple crests  
    float f\_noise = texture(foam\_noise, v\_world\_pos.xz \* 0.6 - flow\_vel \* TIME \* 0.25).r;  
    float edge\_foam = step(f\_noise \* 0.85, 1.0 - smoothstep(0.0, foam\_depth\_max, vert\_depth));  
    float riffle\_foam = step(0.68, f\_noise + turbulence \* 0.45) \* turbulence;  
    float total\_foam = clamp(max(edge\_foam, riffle\_foam) + ripple\_foam, 0.0, 1.0);  
  
    float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);  
    ALBEDO = mix(water\_col, foam\_color, total\_foam);  
    ROUGHNESS = mix(0.07 + turbulence \* 0.12, 0.85, total\_foam);  
    SPECULAR = mix(0.65 + fresnel \* 0.35, 0.1, total\_foam);  
    NORMAL\_MAP = vec3(combined\_n.x \* 0.5 + 0.5, combined\_n.z \* 0.5 + 0.5, 1.0);  
    ALPHA = clamp(smoothstep(0.0, 0.04, vert\_depth) + total\_foam, 0.0, 1.0);  
}  
  

This single shader delivers three vital tenkara visual cues automatically: deep holding pools darken to opaque slate-teal via vert\_depth, emergent boulders acquire crisp foam collars without painted masks \[Verified\], and caustics project onto world\_bed.xz so light patterns crawl naturally across submerged rocks while the refr\_view.z \> VERTEX.z guard stops above-water wading legs from bleeding into the refraction buffer \[Verified\] \[Estimate\].

### **Still Pond Water Architecture (Mirror Pond)**

Mirror Pond's defining visual is a glassy morning forest reflection broken by expanding koi rise rings. Comparing Godot 4.7's reflection techniques clarifies why planar reflection is worth its modest budget here:

|  |  |  |  |
| :-: | :-: | :-: | :-: |
| Reflection Technique | Visual Accuracy on Mirror Pond | Cost on RX 6700 XT | Godot 4.7 Caveats |
| \*\*Planar Reflection (Recommended)\*\* (PlanarReflector-CPP v1.0.3 MIT or custom half-res SubViewport) | \*\*Exact mirror reflections\*\* of tall cedars, distant hills, sky, and angler sprites from any pitch \\\[Verified\\\]. | Renders a second camera pass, but at \*\*half resolution\*\* with a stripped cull\\\_mask (omitting small grass/particles), cost stays \\\~1.5–2.5 ms \\\[Verified\\\] \\\[Estimate\\\]. | Must exclude underwater geometry via visibility layers or PlanarReflector-CPP's clip compositor \\\[Verified\\\]. |
| \*\*Godot 4.6/4.7 Half-Res SSR\*\* | Reflects on-screen surfaces only; \*\*clips tall cedar crowns and off-screen sky\*\* \\\[Verified\\\]. | Very fast (\\\~0.3× legacy 4.5 SSR per StraySpark benchmarks) \\\[Verified\\\]. | \*\*Does not apply to transparent water shaders\*\* without opaque-pass workarounds \\\[Verified\\\]. |
| \*\*Static ReflectionProbe\*\* | Blurry cubemap parallax mismatch across flat mirror water \\\[Verified\\\]. | Nearly free (UPDATE\\\_ONCE) \\\[Verified\\\]. | Fine for dappled Cedar Brook; underwhelming for a hero "Mirror Pond" \\\[Estimate\\\]. |

**Mirror Pond Node & Shader Setup (\[Estimate\]):**

1.  PondWater (MeshInstance3D): Flat PlaneMesh (26 m × 22 m, cast\_shadow = OFF) at Y = pond\_y.
2.  PlanarMirror (PlanarReflectorCPP node \[Verified\], or a fallback SubViewport at 50% viewport size holding a Camera3D mirrored across Y = pond\_y whose cull\_mask disables Layer 2 = submerged pond bed/koi and Layer 3 = tiny grass).
3.  LilyPads (MultiMeshInstance3D): Low-poly flat-disc meshes positioned at pond\_y + 0.015 m using ALPHA\_SCISSOR\_THRESHOLD, casting soft shadows down onto the submerged koi bed and bobbing subtly via vertex sine waves. Because they draw in the opaque pass, they cleanly occlude reflections beneath them.

**Concrete Pond Water Shader (Godot 4.7 Forward+ Spatial Pseudocode, \[Estimate\]):**

shader\_type spatial;  
render\_mode blend\_mix, depth\_draw\_never, cull\_back, diffuse\_burley, specular\_schlick\_ggx;  
  
uniform sampler2D depth\_tex   : hint\_depth\_texture, repeat\_disable, filter\_nearest;  
uniform sampler2D screen\_tex  : hint\_screen\_texture, repeat\_disable, filter\_linear\_mipmap;  
uniform sampler2D planar\_refl : source\_color, repeat\_disable, filter\_linear; // from half-res SubViewport  
uniform sampler2D breeze\_norm : hint\_normal, repeat\_enable, filter\_nearest;  
  
uniform vec3 shallow\_tint : source\_color = vec3(0.32, 0.44, 0.36);  
uniform vec3 deep\_tint    : source\_color = vec3(0.06, 0.13, 0.16);  
uniform float absorption\_depth = 1.8;  
uniform float refl\_distort = 0.025;  
uniform vec4 ripples\[16\]; // fly landings, koi rises, wading rings  
  
varying vec3 v\_world\_pos;  
  
void vertex() {  
    v\_world\_pos = (MODEL\_MATRIX \* vec4(VERTEX, 1.0)).xyz;  
}  
  
void fragment() {  
    // 1. Subtle morning breeze micro-ripples + crisp concentric rise/fly rings  
    vec3 b1 = texture(breeze\_norm, v\_world\_pos.xz \* 0.20 + vec2(TIME \* 0.02, 0.0)).rgb \* 2.0 - 1.0;  
    vec3 b2 = texture(breeze\_norm, v\_world\_pos.xz \* 0.28 - vec2(0.0, TIME \* 0.015)).rgb \* 2.0 - 1.0;  
    vec2 slope = (b1.xy + b2.xy) \* 0.08;  
    float ring\_highlight = 0.0;  
    for (int i = 0; i \< 16; i++) {  
        float amp = ripples\[i\].w;  
        if (amp \<= 0.001) continue;  
        float age = TIME - ripples\[i\].z;  
        if (age \< 0.0 || age \> 3.5) continue;  
        vec2 d = v\_world\_pos.xz - ripples\[i\].xy;  
        float dist = length(d);  
        float radius = age \* 1.3;  
        float env = exp(-pow((dist - radius) \* 4.5, 2.0)) \* exp(-age \* 0.9) \* amp;  
        float wave = sin((dist - radius) \* 28.0) \* env;  
        slope += (d / max(dist, 0.001)) \* wave \* 0.55;  
        ring\_highlight += max(0.0, wave) \* 0.35;  
    }  
  
    // 2. Reverse-Z vertical pond depth (lets players spot the Golden Pond Koi below)  
    float raw\_d = textureLod(depth\_tex, SCREEN\_UV, 0.0).r;  
    vec4 v\_bed = INV\_PROJECTION\_MATRIX \* vec4(SCREEN\_UV \* 2.0 - 1.0, raw\_d, 1.0);  
    v\_bed.xyz /= v\_bed.w;  
    vec3 w\_bed = (INV\_VIEW\_MATRIX \* vec4(v\_bed.xyz, 1.0)).xyz;  
    float vert\_depth = max(0.0, v\_world\_pos.y - w\_bed.y);  
  
    vec3 bed\_col = textureLod(screen\_tex, SCREEN\_UV + slope \* 0.012, clamp(vert\_depth \* 0.5, 0.0, 1.5)).rgb;  
    float absorb = 1.0 - exp(-vert\_depth / max(absorption\_depth, 0.05));  
    vec3 under\_col = mix(bed\_col \* mix(vec3(1.0), shallow\_tint \* 1.4, 0.3), deep\_tint, absorb);  
  
    // 3. Planar mirror reflection blended via Fresnel grazing angle  
    vec2 refl\_uv = clamp(vec2(1.0 - SCREEN\_UV.x, SCREEN\_UV.y) + slope \* refl\_distort, 0.002, 0.998);  
    vec3 refl\_col = texture(planar\_refl, refl\_uv).rgb;  
    float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);  
    float refl\_weight = clamp(0.20 + 0.72 \* fresnel, 0.0, 0.92);  
  
    vec3 final\_col = mix(under\_col, refl\_col, refl\_weight) + vec3(0.85, 0.90, 0.88) \* ring\_highlight;  
    ALBEDO = final\_col;  
    ROUGHNESS = 0.05;  
    SPECULAR = 0.8;  
    NORMAL\_MAP = vec3(slope.x \* 0.5 + 0.5, slope.y \* 0.5 + 0.5, 1.0);  
    ALPHA = clamp(smoothstep(0.0, 0.05, vert\_depth) + ring\_highlight, 0.0, 1.0);  
}  
  

### **Solving the Wading Problem: Sinking Sprite3D into Water**

Your current wading bug—looking as though the angler walks on top of the water—occurs because a default Sprite3D (ALPHA\_CUT\_DISABLED) renders in Godot's **transparent pass**. Transparent surfaces sort strictly back-to-front by object origin, causing the entire sprite to pop either completely in front of or completely behind the water plane \[Verified\]. Even after fixing depth sorting, a sprite standing knee-deep needs underwater attenuation, a wet-hem band, and a waterline ripple collar to feel genuinely submerged \[Estimate\].

Implementing convincing wading takes four coordinated steps (\[Estimate\] built on verified Godot 4 alpha-scissor rules):

1.  **Move Sprite3D to the opaque pass (ALPHA\_SCISSOR\_THRESHOLD = 0.5):** Setting alpha\_cut = ALPHA\_CUT\_DISCARD or assigning ALPHA\_SCISSOR\_THRESHOLD = 0.5; in a custom spatial shader forces the sprite to write exact per-pixel depth before transparent water renders \[Verified\]. Because pixel art has binary edges, alpha-scissoring introduces zero visual artifacts while immediately letting the water plane draw *over* the submerged legs and enabling directional shadow casting \[Verified\].
2.  **Apply a custom Sprite3D wading shader:** Update instance uniform float water\_y from your wading controller whenever the character stands in water (setting -100.0 on dry ground) to drive subtle underwater leg refraction, underwater color attenuation, and a glossy darkened wet hem 0.14 m above the waterline:

shader\_type spatial;  
render\_mode cull\_disabled, diffuse\_burley, specular\_schlick\_ggx;  
  
uniform sampler2D sprite\_tex : source\_color, filter\_nearest, repeat\_disable;  
uniform float wet\_band\_height = 0.14;  
uniform vec3 underwater\_tint : source\_color = vec3(0.45, 0.68, 0.66);  
instance uniform float water\_y = -100.0;  
  
varying vec3 v\_world\_pos;  
  
void vertex() {  
    v\_world\_pos = (MODEL\_MATRIX \* vec4(VERTEX, 1.0)).xyz;  
}  
  
void fragment() {  
    float submerge = water\_y - v\_world\_pos.y; // \> 0 means submerged  
  
    vec2 uv = UV;  
    if (submerge \> 0.0) {  
        uv.x += sin(v\_world\_pos.y \* 45.0 + TIME \* 4.5) \* 0.004 \* clamp(submerge \* 3.0, 0.0, 1.0);  
    }  
  
    vec4 tex = texture(sprite\_tex, uv);  
    ALPHA = tex.a;  
    ALPHA\_SCISSOR\_THRESHOLD = 0.5; // Opaque depth write + crisp shadows  
  
    vec3 col = tex.rgb;  
    float rough = 0.85;  
  
    // Capillary wet hem darkening right above the water surface  
    float wet\_mask = 1.0 - smoothstep(0.0, wet\_band\_height, -submerge);  
    col \*= mix(1.0, 0.62, wet\_mask);  
    rough = mix(rough, 0.25, wet\_mask);  
  
    if (submerge \> 0.0) {  
        col = mix(col, col \* underwater\_tint, clamp(submerge \* 1.4, 0.0, 0.65));  
    }  
  
    ALBEDO = col;  
    ROUGHNESS = rough;  
    RIM = 0.22;  
    RIM\_TINT = 0.45;  
}  
  

1.  **Add a waterline ripple collar:** Attach a 0.9 m × 0.9 m horizontal quad (MeshInstance3D, depth\_draw\_never, render\_priority = 1) as a child of the angler, locked at global\_position.y = water\_y + 0.015. Fade it in whenever water\_depth \> 0.03 m, animating pixel-art concentric foam rings slightly elongated downstream along StreamField.flow\_at(player\_pos) so current visibly parts around the character's shins \[Estimate\].
2.  **Emit footstep wake rings and splashes:** On each wading step (depth \> 0.05 m), write a ring event into the water shader's ripples\[16\] buffer and emit 6–10 pixel-art water droplets via a GPUParticles3D burst at (player.x, water\_y, player.z) \[Estimate\].

### **Interactive Ripples: Shader Arrays vs. Render-Target Sims vs. DrawableTexture2D**

No independent millisecond benchmarks comparing interactive water ripple techniques specifically on an RX 6700 XT in Godot 4.7 were found \[Unconfirmed\]; GPU timings below are engineering estimates grounded in Godot 4 rendering constraints \[Verified\].

|  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: |
| Method | Mechanism | Best Fit | Trade-Offs | Estimated RX 6700 XT Cost |
| \*\*Shader Uniform Ring Buffer (Recommended)\*\* | GDScript writes the latest 16–24 (x, z, start\\\_time, amp) events into uniform vec4 ripples\\\[16\\\] \\\[Estimate\\\]. | Fly landings, trout/koi rises, line daps, and wading steps on both brook and pond \\\[Estimate\\\]. | Framerate-independent, deterministic, zero extra render passes, works on sloped winding streams; does not physically bounce waves off boulders \\\[Estimate\\\]. | \*\*\\\< 0.1 ms\*\* @ 1440p \\\[Estimate\\\]. |
| \*\*Nested SubViewport Ping-Pong Wave Sim\*\* | Two mutually referencing SubViewports solve the 2D wave PDE per frame \\\[Verified\\\]. | Dense wave interference reflecting off walls in flat ponds \\\[Estimate\\\]. | Framerate- and resolution-dependent, fragile to configure (ViewportTexture cannot self-reference \\\[Verified\\\]), awkward on sloped streams. | \*\*0.4–1.0 ms\*\* (256×256 sim grid) \\\[Estimate\\\]. |
| \*\*Godot 4.7 DrawableTexture2D\*\* | New 4.7 texture resource supporting direct blit\\\_rect() stamps without a SubViewport \\\[Verified\\\]. | \*\*Persistent history marks\*\*: wet bootprints on boardwalks/rocks, silt clouds, discovered-spot maps \\\[Verified\\\] \\\[Estimate\\\]. | Clean API built for historical accumulation rather than continuous wave PDEs ("if it's a function of time and position, shade it; if it depends on history, draw it" \\\[Verified\\\]). | \*\*\\\< 0.1 ms\*\* per stamp \\\[Estimate\\\]. |

Use the **16-slot shader ring buffer** for all water ripples and leverage Godot 4.7's **DrawableTexture2D** for **persistent wet footprints** when the angler steps from the brook onto dry rocks or the Trading Post boardwalk \[Estimate\].

## **4. Lighting and Atmosphere for a "Morning" Feel**

### **Crafting Dawn to Late Morning in Godot 4.7**

Default Godot 3D scenes look flat because the preview sun sits at a 60° midday angle, the sky is a plain gray-blue gradient, and the Linear tonemapper hard-clips highlights \[Verified\]. Drive *Tenkara Morning*'s atmosphere with a lightweight MorningCycleController that smoothly interpolates a MorningPreset resource from **Dawn (06:00)** through **Golden Morning (08:30)** to **Late Morning (10:30)** \[Estimate\].

Start the DirectionalLight3D low and cross-lighting the stream (14°–18° elevation at dawn rising to 32°–38° by late morning, angled 35°–55° obliquely off the camera axis so trees cast long diagonal shadows without plunging sprites into backlit silhouettes) \[Verified\] \[Estimate\]. Shift key sunlight from warm peach-amber (\#FFD4A3, energy 1.4) to crisp morning cream (\#FFF1D6, energy 2.1) \[Estimate\]. For shadows, resist placing artificial fill lights \[Verified\]: configure a ProceduralSkyMaterial and set Environment → Ambient Light → Source = Sky (sky\_contribution = 0.75, energy = 0.55–0.70) so shaded hollows naturally inherit cool periwinkle-blue skylight against warm sunlit banks \[Verified\]. Switch Tonemap → Mode to **AgX** (exposure \~1.10, agx\_contrast \~1.25–1.30) so bright morning water sparkles roll off softly rather than clipping flat \[Verified\]. Because Godot 4.7 supports native **HDR output on Linux/Wayland** (Hyprland + Forward+), you can enable HDR on an HDR display while keeping SDR calibrated first, since bloom and shimmer read differently across dynamic ranges \[Verified\].

For **morning water mist and god rays**, enable WorldEnvironment → Volumetric Fog with subtle global density (0.004–0.008, cool mist albedo, anisotropy = 0.65, temporal\_reprojection = true to suppress froxel flicker) \[Verified\] \[Estimate\]. Place local **FogVolume** nodes with animated 3D noise FogMaterial shaders hugging the water surface (0.0–1.5 m high) and thin them out as morning warms \[Verified\] \[Estimate\]. Raising the sun's light\_volumetric\_fog\_energy (2.5–4.0) carves soft volumetric shafts through cedar canopies \[Verified\]; because Godot's volumetric froxel grid softens fine edges \[Verified\], reinforce 2–3 hero sunbeams (such as over Cedar Brook's plunge pool or Mirror Pond's center) with faint additive depth-faded beam meshes (alpha 0.06–0.10) so rays survive even if players disable volumetric fog \[Estimate\]. Finally, add **morning dew sparkle** inside your grass and fern shaders via a tight view-dependent specular peak (pow(max(dot(reflect(-LIGHT, NORMAL), VIEW), 0.0), 48.0)) masked by high-frequency nearest-neighbor pixel noise and attenuated by time-of-day \[Estimate\].

### **Global Illumination Decision on RX 6700 XT**

Choosing between Godot 4.7's GI methods hinges on whether the scene's sun moves and whether AI agents need to iterate without manual bakes \[Verified\].

|  |  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: | :-: |
| GI Option | Supports Moving Morning Sun? | Visual Quality & Caveats | Estimated Cost (RX 6700 XT) | Agent & Workflow Fit | Best Use in \*Tenkara Morning\* |
| \*\*LightmapGI (Baked)\*\* | \*\*No\*\* (baked bounce is static) \\\[Verified\\\]. | Highest bounce fidelity, accurate sky capture (improved in 4.6+), minimal leaks; built-in \*\*JNLM GPU compute denoiser\*\* runs natively on AMD Vulkan \\\[Verified\\\]. | \*\*\\\~0.1–0.3 ms\*\* (texture lookup) \\\[Verified\\\] \\\[Estimate\\\]. | \*\*Cannot be baked headlessly or over MCP\*\* (hi-godot/godot-ai\\\#1177); requires manual editor click \\\[Verified\\\]. | \*\*Cedar Trading Post\*\* (fixed cozy morning sun + rich warm cabin bounce) \\\[Estimate\\\]. |
| \*\*SDFGI (Half-Res)\*\* | \*\*Yes\*\* (real-time bounce follows sun) \\\[Verified\\\]. | Good broad outdoor bounce; leaks through thin single-sided walls \\\[Verified\\\]. | \*\*\\\~1.5–3.0 ms\*\* at half-res (StraySpark reports 2–4 ms on lower-end GPUs) \\\[Verified\\\] \\\[Estimate\\\]. | Zero bake step; instant agent look-dev (use\\\_half\\\_resolution = true) \\\[Verified\\\]. | \*\*Cedar Brook & Mirror Pond\*\* High-tier bounce pass when sun moves \\\[Estimate\\\]. |
| \*\*VoxelGI (Half-Res)\*\* | \*\*Yes\*\* (dynamic light bounce inside baked voxel grid) \\\[Verified\\\]. | Localized color bleed in small bounds; needs Interior = ON indoors to prevent ambient wash \\\[Verified\\\]. | \*\*\\\~2.0–4.0 ms\*\* at half-res \\\[Verified\\\] \\\[Estimate\\\]. | Must re-bake voxels whenever static geometry shifts \\\[Verified\\\]. | Optional alternative inside Trading Post if flickering stove/lantern bounce is desired \\\[Estimate\\\]. |
| \*\*Sky Ambient + SSAO + Baked Vertex AO\*\* | \*\*Yes\*\* (instantaneous) \\\[Verified\\\]. | Crisp, clean stylized look with zero light leaks; supplement key bounces with 1–2 unshadowed warm OmniLight3Ds if needed \\\[Verified\\\]. | \*\*\\\~0.5–1.0 ms\*\* (half-res SSAO) \\\[Estimate\\\]. | Zero bake step; 100% deterministic across all hardware \\\[Estimate\\\]. | \*\*Default look-dev baseline & Steam Deck preset\*\* across all 3 scenes \\\[Estimate\\\]. |

Keep SDFGI and VoxelGI **disabled** during initial lighting calibration. Nail DirectionalLight3D + ProceduralSkyMaterial fill + AgX + SSAO + Blender-baked vertex AO crevices first \[Verified\], then layer **half-res SDFGI** onto the outdoor brook and pond (for dynamic dawn-to-late-morning bounce) and **LightmapGI + Godot 4.7's AreaLight3D** (sized precisely to cabin windows and porch overhangs \[Verified\]) onto Cedar Trading Post \[Estimate\].

### **Shadows from 2D Sprites and Functional Ambient Life**

With ALPHA\_SCISSOR\_THRESHOLD = 0.5 active on your Sprite3D shader, directional shadows render crisp pixel silhouettes across banks, boardwalks, and submerged gravel beds \[Verified\]. Because a flat vertical quad casts a razor-thin shadow whenever low sunlight strikes it nearly edge-on \[Verified\], either constrain the sun azimuth within ±50° of front-quarter lighting or attach an invisible crossed-quad/capsule child mesh (cast\_shadow = SHADOW\_CASTING\_SETTING\_SHADOWS\_ONLY) while turning shadow casting off on the main front quad \[Estimate\]. Pull the directional shadow frustum tightly to shadow\_max\_distance = 35–40 m (2048 atlas \[Verified\]) so every shadow texel concentrates inside your \~20 m diorama view \[Estimate\].

Tie **ambient life directly to fishing readability** \[Estimate\]. Spawn hatch-synced GPUParticles3D clouds of mayflies, caddis, or midges over riffle tails and bank sedges—using Godot 4.7's expanded 3D particle scale and rotation controls for organic hover flutter \[Verified\]—so players visually identify the active morning hatch \[Estimate\]. Float 15–30 cedar needles and yellow leaves down Cedar Brook by integrating StreamField.sample\_world(pos.xz) each frame \[Verified\] \[Estimate\]: watching a single leaf accelerate through a chute, stall in a boulder pocket, and spin back in an eddy teaches current seams better than any tutorial tooltip. Pair surface fish rises with expanding ripples\[16\] rings and a 4-frame splash sprite \[Verified\], and perch a wary kingfisher on an overhanging snag that flushes if the angler stomps noisily into the shallows \[Estimate\].

## **5. Level Design for Fishing Spots and the Hub**

### **Lessons from Cozy and Fishing Games**

Detailed level-design postmortems for *Stardew Valley* and Krillbite's *Sunlight* were not available in the verified sources \[Unconfirmed\], so the spatial principles below draw from *A Short Hike*, *Moonglow Bay*, *Webfishing*, *Cast n Chill*, and *Dredge*. In *A Short Hike*, solo creator Adam Robinson-Yu anchored a tiny island with unmistakable **sight-line landmarks** (fire tower, dirt trails, natural cliff walls) that pull players forward through curiosity rather than HUD arrows, using distance fog to keep visual attention grounded \[Verified\]. Cozy fishing hits (*Cast n Chill*, *Dredge*, *Moonglow Bay*, and solo Godot-built *Webfishing*) reinforce this by eliminating stressful timers, framing tight diorama-scale spaces with crisp low-res charm, surfacing readable water clues directly in the environment, and giving players a calm progression loop of cataloging catches and returning to a welcoming hub \[Verified\].

### **Real Tenkara Stream Structure as Level Design (Cedar Brook)**

Because a tenkara rod uses a fixed line with no reel, real anglers divide mountain streams into sequential **\~4.5 m × 4.5 m reachable squares** (adapted from the classic 15-foot tenkara square rule), working near cushions first, then current seams, then far pockets before wading upstream \[Verified\]. Trout follow the **80/20 rule**: roughly **20% of the stream holds 80% of the fish**, specifically where **oxygen (moving riffles), food delivery (current seams), and cover (depth, boulders, undercut banks)** intersect \[Verified\].

Design **Cedar Brook** as a compact **\~42 m S-curved mountain brook** (3–4 camera screens along a gentle ascending gradient from bottom-left entry to top-right cascade) containing all seven classic tenkara stream features arranged in escalating skill order \[Verified\] \[Estimate\]:

|  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: |
| Zone (Downstream → Upstream) | Stream Span | Depth & Current Profile | Landmark / Sight Line | Tenkara Gameplay & Wading Access |
| \*\*1. Wren's Bench & Tailout\*\* | 0–8 m | Shallow 0.15–0.45 m, wide calm smooth exit flow \\\[Verified\\\]. | Weathered cedar bench, hanging lantern, wide pale gravel bar \\\[Estimate\\\]. | Dry-bank entry and safe first wading stance; teaches stealthy near-first casts without spooking tailout trout \\\[Verified\\\]. |
| \*\*2. Main Run & Current Seam\*\* | 8–15 m | Moderate 0.45–0.85 m; one swift central chute beside slow bank slack \\\[Verified\\\]. | Leaning mossy cedar stump + drifting foam/leaf seam line \\\[Estimate\\\]. | Player wades ankle-deep along the inner gravel edge to dead-drift a kebari cleanly down the visible fast/slow seam \\\[Verified\\\]. |
| \*\*3. Lower Pool & Undercut Bank\*\* | 15–22 m | Deep 0.90–1.30 m dark-teal outer bend tucked under 0.6 m overhanging roots \\\[Verified\\\]. | Overhanging cedar root arch framing dark shaded water \\\[Estimate\\\]. | Too deep to wade on the outer curve; player casts across from the inner gravel spit, tucking the fly tight against the shaded undercut shadow \\\[Verified\\\]. |
| \*\*4. Boulder Pocket Water\*\* | 22–30 m | Broken 0.35–0.90 m flow split around 3 hero boulders (0.8–1.4 m wide) \\\[Verified\\\]. | Sun-struck granite boulders with bright whitewater foam collars \\\[Estimate\\\]. | Classic tenkara showcase: wade onto a mid-stream gravel bar to work two 4.5 m squares, probing small front boulder cushions before larger back eddies \\\[Verified\\\]. |
| \*\*5. Shallow Gravel Riffle\*\* | 30–36 m | Steepened 0.15–0.40 m pebble bed; choppy animated normals \\\[Verified\\\]. | Bright sunlit pebble crossing with dense hovering mayfly/caddis particles \\\[Estimate\\\]. | Highest morning hatch density as water warms; fish hold along softer riffle margins rather than the chaotic center \\\[Verified\\\]. |
| \*\*6. Upper Cascade & Plunge Pool\*\* | 36–42 m | 1.8 m mossy rock waterfall scouring a dark 1.6 m deep plunge pool \\\[Verified\\\]. | Foaming white cascade pierced by a warm morning sunbeam god ray \\\[Estimate\\\]. | Visual climax and trophy trout lie; player casts from a dry streamside ledge into the oxygenated head of the pool \\\[Verified\\\]. |

### **Mirror Pond Composition & Cedar Trading Post Hub Design**

Frame **Mirror Pond** (\~25 m × 20 m) inside a sheltered cedar bowl with one higher pine ridge on the far side so the upside-down forest reflection dominates the water surface \[Estimate\]. Offer **three distinct stances**: a short weathered wooden pier (clean open casts), a mossy shoreline boulder right beside a lily-pad pocket (ideal for sight-fishing the patrolling Golden Pond Koi), and a shallow reed cove for stealthy wading \[Estimate\].

Design **Cedar Trading Post** (with Dot) as a compact \~16 m × 14 m sunlit clearing that feels warm and progressively lived-in—drawing on how *Moonglow Bay* and *Octopath Traveler 0* reward players with evolving hub charm \[Verified\] \[Estimate\]. Place a clear dirt-and-boardwalk sight line from the trailhead straight to Dot's open porch counter, lit by a single warm Godot 4.7 **AreaLight3D** (2.0 m × 1.2 m, amber \#FFBE76) inside the cabin window that casts a soft rectangular highlight across damp cedar planks \[Verified\]. Ground the hub with tactile fishing storytelling props: a **gyotaku catch board** that fills with silhouettes of species you have caught, a **fly-tying workbench** beside a steaming tea kettle (GPUParticles3D), hanging bamboo tenkara rods on the porch rack, and a morning **chalkboard reporting water temperature and today's hatch**—directly tying hub visits to Cedar Brook's riffle feeding windows \[Verified\] \[Estimate\].

### **Diegetic Navigation: Walkable vs. Wadeable vs. Impassable**

Show wading boundaries through water physics and visual depth rather than HUD outlines \[Estimate\]. Separate Godot's NavigationRegion3D layers into Bit 1 = Dry Walkable and Bit 2 = Wadeable Shallows (depth ≤ 0.65 m), reinforced by smooth invisible -colonly blocker ramps along the 0.65 m depth contour so the player glides naturally along deep drop-offs \[Verified\] \[Estimate\]. Communicate the three zones visually and kinesthetically: **dry paths** show pale cobbles, packed earth, and boardwalk planks; **wadeable water (0.05–0.65 m)** stays clear enough to see riverbed gravel while progressively tapering movement speed from 100% to 60%, raising ripple collars, and shifting footstep audio to water swishes \[Verified\] \[Estimate\]; and **impassable water (\>0.65 m)** darkens sharply via depth absorption to opaque slate-teal or foams heavily beneath undercut roots, triggering a gentle boot-slip animation if the player presses into the drop-off \[Estimate\].

## **6. Agent-Friendly Pipeline, MCP Tooling, and RX 6700 XT Performance Budgets**

### **Project Structure and Data-Driven Composition for Gemini in Antigravity**

Godot stores scenes (.tscn), resources (.tres), and scripts (.gd) as **plain text with zero binary serialization**, making it uniquely well-suited to LLM reading, patching, and clean Git diffs \[Verified\]. To keep AI coding agents from corrupting hierarchies or bloating scene files, enforce four structural conventions \[Verified\] \[Estimate\]:

1.  **Externalize all meshes, materials, and shaders:** Save reusable materials as .tres files and meshes as .glb imports rather than inline SubResources inside level .tscn files \[Verified\] \[Estimate\].
2.  **Compose levels from small prefab .tscn scenes:** Give each prop/tree/spot prefab (boulder\_mossy\_a.tscn, cedar\_tall\_a.tscn) a root script with @export knobs and reference internal children via %UniqueNames instead of brittle ../../Node paths \[Verified\].
3.  **Separate level geometry from gameplay data via custom Resource (.tres) files:** Store FishingSpotData (spot\_id, zone\_type, world\_pos, radius, species\_pool, preferred\_hatch) and LocationConfig (stream\_flow\_map, morning\_preset, water\_y) as standalone .tres files so Gemini can tune fish tables and lighting without touching 3D scene trees \[Verified\] \[Estimate\]. 4. **Canonical folder hierarchy (\[Estimate\]):** Keep work-in-progress .blend files in a top-level src\_blender/ directory outside res:// (or ignored via .gdignore \[Verified\]). Inside res://, separate art/textures/ (Lossless PNGs + committed .import files \[Verified\]), art/models/ (clean .glb exports), shaders/, prefabs/ (environment/, characters/, vfx/, fishing/), data/ (spots/, locations/, lighting\_presets/, hatches/), and levels/ (cedar\_brook/, mirror\_pond/, cedar\_trading\_post/, each split cleanly into level.tscn, lighting.tscn, gameplay\_markers.tscn, and baked flow\_data.exr).

### **Linux MCP Servers and Headless CLI Workflows (Godot 4.7 + Blender 5.2)**

Both Godot 4.7 and Blender 5.2 LTS support local, open-source Linux MCP workflows without cloud middleware:

  - **Godot 4.7 MCP — hi-godot/godot-ai (MIT, recommended primary):** Explicitly targets **Godot 4.7+**, ships **46–47 tools (120+ operations)** spanning scene creation, node transforms, materials, cameras, lighting environments, particles, and script validation, and is **qualified on Linux** via uv with signed releases, authenticated loopback WebSocket/HTTP, and project confinement protecting project.godot and .godot/ \[Verified\]. Skip Coding-Solo/godot-mcp, which offers fewer tools and saw no commits after April 2026 \[Verified\]. If you also want offline headless fallback when the Godot editor is closed, mcintalmo/godot-engine-mcp pairs a 4.7+ live bridge with godot --headless CLI execution (license \[Unconfirmed\] in retrieved sources) \[Verified\].
  - **Mandatory human step for LightmapGI:** As documented in hi-godot/godot-ai issue \#1177 (tested on Godot 4.7.2-stable), **LightmapGI exposes no scriptable bake API and cannot be baked headlessly or via MCP**—a human must click "Bake Lightmaps" in the 3D editor toolbar \[Verified\]. Let agents assemble Cedar Trading Post, then perform the final lightmap bake interactively.
  - **Headless Godot CLI verification:** Have Gemini run godot --headless --path . --import (rebuilding .godot/ after asset drops) and godot --headless --path . --check-only --script res://path/to/changed.gd after every edit, treating any error line as a failed check \[Verified\].
  - **Blender 5.2 MCP & headless batch export:** **ahujasid/mcp-for-blender (MIT, v2.3.1 as of Nov 2026, 35k+ stars)** lists direct Antigravity support via uvx mcp-for-blender, provides live multi-angle viewport screenshots so agents visually verify proportions, and includes live bpy\_api\_lookup \[Verified\]. Uncheck its default telemetry consent box in Blender Add-on Preferences, commit .blend files first, and bind strictly to localhost \[Verified\]. The **Official Blender Lab MCP Server** (GPL-3.0-or-later, v1.0.3, Blender 5.1+) is also available for scene inspection and batch scripting, though its docs warn it executes model-written Python without guards \[Verified\]. For deterministic production exports, pair MCP with a small tools/export\_kits.py script invoked via blender --background src\_blender/env\_rocks.blend --python tools/export\_kits.py to auto-apply scale, enforce backface culling, and write clean .glb files into res://art/models/ \[Verified\] \[Estimate\].

### **Performance Budgets on AMD RX 6700 XT (1080p & 1440p @ 60 fps)**

Two 2026 Linux/AMD facts directly govern your performance floor. First, AMD officially discontinued AMDVLK and consolidated Linux Vulkan support behind **Mesa RADV** \[Verified\]—Arch/Omarchy's default driver and the right match for Godot 4.7 Forward+. Second, during Godot 4.7 beta 4, introducing AreaLight3D caused a severe AMD Forward+ regression where standard material fragment shaders jumped from 84 to 256 VGPRs, collapsing occupancy from 3 to 1 (dropping Bistro demo FPS by \>60% on an RX 570 and -15% on an RX 7600M XT) \[Verified\]. That regression was **closed as fixed on June 2, 2026 in PR \#119970** for the 4.7 milestone (16 days before 4.7.0 shipped on June 18, 2026) by gating area-light loops behind a specialization constant \[Verified\]. Run **Godot 4.7.2-stable (August 2026) or newer** \[Verified\] and verify AreaLight3D timing in Smoke Test 2.

No independent Godot 4.7 Forward+ FPS benchmarks specifically on an RX 6700 XT were found \[Unconfirmed\]. However, Godot 4.6+ Forward+ benchmarks published by **StraySpark Studio** on the **AMD Radeon RX 7600** (a slightly lower-VRAM 8 GB RDNA3 peer to your 12 GB RX 6700 XT \[Estimate\]) and **Steam Deck**—inherited by Godot 4.7—provide a grounded empirical baseline alongside the rewritten half-res SSR cost curve \[Verified\].

Keep every location inside the per-scene budgets below (\[Estimate\], targeting locked 60 fps at 1440p on your RX 6700 XT with generous headroom for 1080p midrange and handheld targets):

|  |  |  |
| :-: | :-: | :-: |
| Metric | Target Budget (Per Scene) | Key Godot 4.7 Optimization Lever |
| \*\*Draw Calls\*\* | \*\*≤ 350–450\*\* (Steam Deck safe \\\< 600) | Godot 4 does not auto-batch arbitrary 3D meshes; collapse grass, sedges, lily pads, pebbles, and distant trees into \*\*MultiMeshInstance3D\*\* and share trim-sheet materials \\\[Verified\\\]. |
| \*\*Rendered Triangles\*\* | \*\*120k–250k\*\* (peak ≤ 350k incl. planar pass) | Modern GPUs are draw-call and shader-bound rather than vertex-bound \\\[Verified\\\], yet low-poly models (200–800 tris/tree, 80–250 tris/boulder) match HD-2D and accelerate shadow/mirror passes \\\[Estimate\\\]. |
| \*\*Shadow-Casting Lights\*\* | \*\*1 Directional (Sun)\*\* + max \*\*1–2\*\* local (AreaLight3D / lantern) | Unshadowed Forward+ lights are cheap, whereas shadow casters multiply draw calls \\\[Verified\\\]. Keep directional shadow distance tight (35–40 m, 2\\\[span\\\_227\\\](start\\\_span)\\\[span\\\_227\\\](end\\\_span)048 atlas) \\\[Verified\\\]. |
| \*\*Transparent Overdraw\*\* | \*\*≤ 2 overlapping full-screen layers\*\* | Keep water as one surface; put all sprites, foliage, and lily pads on opaque \*\*ALPHA\\\_SCISSOR\\\_THRESHOLD\*\* so they bypass expensive back-to-front transparent sorting \\\[Verified\\\]. |
| \*\*Anti-Aliasing\*\* | \*\*FXAA\*\* or \*\*2× MSAA\*\* (skip TAA) | FXAA is nearly free and preserves crisp pixel edges without TAA ghosting on moving Verlet lines or SimpleGrassTextured flicker \\\[Verified\\\]. |
| \*\*GPU Frame Budget\*\* | \*\*≤ 12 ms\*\* @ 1440p (4.6 ms headroom for 60 fps) | Profile every milestone via Debugger → \*\*Monitors\*\* and \*\*Visual Profiler\*\* \\\[Verified\\\]. |

## **7. Step-by-Step Production Build Order**

Start with **Cedar Brook** because it retires your hardest rendering and gameplay risks—flowing water, readable current seams, submerged Sprite3D wading, and character legibility against sunlit foliage—before you spend time decorating a static cabin.

1.  **Phase 0 — Smoke Tests & Metric Lock (Days 1–3):** Lock PPM = 32 px/m (Sprite3D.pixel\_size = 0.03125 m), configure the 26° FOV / 33° pitch perspective follow camera, set WorldEnvironment to AgX + ProceduralSkyMaterial, configure your src\_blender/ headless .glb batch exporter, connect hi-godot/godot-ai, and run all **6 smoke tests** in Section 9.
2.  **Phase 1 — Cedar Brook Vertical Slice: Geometry, Flow & Wading (Weeks 1–2):** Sculpt the 42 m S-curved riverbed and banks in Blender 5.2 LTS with all six stream zones (tailout, main run, lower pool + undercut bank, boulder pocket water, riffle, plunge pool), painting vertex colors for cobble/gravel/moss/AO and exporting .glb with -col and -colonly wading contours. Snap a Path3D onto the riverbed in Godot 4.7, bake the 256×256 StreamDataMap, and wire StreamField.sample\_world() into fish AI, Verlet fly drift, and wading speed. Apply the Reverse-Z stream shader with ripples\[16\], swap angler and Wren Sprite3Ds to the alpha-scissored wading shader, and add the waterline ripple collar plus footstep splash particles. **Gate:** Playtest gray/vertex-colored Cedar Brook end-to-end until wading feels physically grounded and every current seam and pocket reads clearly without UI hints.
3.  **Phase 2 — Cedar Brook Art Dressing & Morning Atmosphere (Weeks 3–4):** Author five 128×128 px seamless ground/bark/cobble textures in Material Maker 1.8 + ComfyUI/Qwen-Image (Lossless import). Build the reusable Blender kit: 4 mossy boulders, 3 normal-transferred cedar trees, 2 fallen logs, Wren's bench, and sedge/fern tufts. Brush bank sedges with SimpleGrassTextured, scatter cobbles and background cedars with ProtonScatter, and hook up global wind sway. Dial in Dawn → Late Morning presets (DirectionalLight3D, cool sky fill, local FogVolume stream mist, subtle sunbeam cones, hatch-synced insect particles, current-drifting leaves) and verify ≤ 12 ms GPU time at 1440p.
4.  **Phase 3 — Mirror Pond (Week 5):** Reuse your Cedar Brook boulder, bank, cedar, and grass kits; sculpt the 25 m × 20 m pond bowl, mossy casting rock, and weathered pier. Add half-res planar reflections (PlanarReflector-CPP or custom SubViewport mirror excluding submerged layers) blended via Fresnel with Reverse-Z depth absorption and ripples\[16\]. Populate MultiMeshInstance3D lily pads, the patrolling Golden Pond Koi beneath the surface, rise-ring VFX, and a morning mist FogVolume lifting off the mirror plane.
5.  **Phase 4 — Cedar Trading Post Hub (Weeks 6–7):** Build one 512×512 px architectural trim sheet in Material Maker 1.8 (cabin logs, cedar shingles, weathered boardwalk planks, window frames, signs) locked to 32 px/m. Model the modular log Trading Post, porch boardwalk, rod rack, fly-tying workbench, hatch chalkboard, and gyotaku catch board in Blender with clean UV2 unwraps and -col colliders. Light with one raking morning DirectionalLight3D, one warm porch/window **AreaLight3D** (profiled in Visual Profiler), and 1–2 accent lanterns; bake **LightmapGI** interactively using the JNLM GPU compute denoiser. Finish with chimney/kettle steam particles, Dot's idle animations, and DrawableTexture2D wet bootprints tracking onto the boardwalk.

## **8. Tool and Add-On Reference Table (Linux / AMD / Godot 4.7, as of December 2026)**

All entries below run **locally on Arch/Omarchy Linux with AMD RDNA2** (no Windows-only binaries, no NVIDIA/CUDA dependencies, no cloud APIs).

|  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: |
| Tool / Add-On | Role in Pipeline | Godot 4.7 & Linux/AMD Support | License | Maintenance Status (Dec 2026) |
| \*\*Godot 4.7.2-stable (Forward+)\*\* | Core engine (AreaLight3D, Wayland HDR, DrawableTexture2D, Path3D collider snap, AMD VGPR fix). | Native Linux Vulkan (Mesa RADV); Wayland HDR supported on Hyprland \\\[Verified\\\]. | \*\*MIT\*\* \\\[Verified\\\] | Active stable (4.7.2 Aug 2026; 4.8 RC1 Nov 2026) \\\[Verified\\\]. |
| \*\*Blender 5.2 LTS\*\* | Low-poly modular modeling, normal transfer, vertex colors, headless glTF 2.0 export. | Native Linux (RADV) \\\[Verified\\\]. | \*\*GPL-3.0-or-later\*\* \\\[Unconfirmed in retrieved sources\\\] | Active LTS (supported through July 2028) \\\[Verified\\\]. |
| \*\*Material Maker 1.8\*\* | Procedural seamless PBR textures, Trimsheet node, pixel filters, direct Godot export. | Native Linux x86\\\_64 Vulkan (built on Godot) \\\[Verified\\\]. | \*\*MIT\*\* (code) / \*\*CC0\*\* (library assets) \\\[Verified\\\] | Very active (v1.8 released Oct 25, 2026) \\\[Verified\\\]. |
| \*\*ComfyUI + Qwen-Image\*\* | Local seamless painted albedo generation & repainting (ComfyUI\\\_MiraSubPack). | Native Linux AMD ROCm (6 GB+ VRAM fits RX 6700 XT) \\\[Verified\\\]. | ComfyUI: \*\*GPL-3.0\*\* \\\[Unconfirmed in retrieved sources\\\] / Qwen-Image: \*\*MIT\*\* per index \\\[Verified\\\] | Very active (continuous 2026 updates) \\\[Verified\\\]. |
| \*\*TripoSR (ComfyUI-Flowty-TripoSR)\*\* | Single-image-to-3D organic prop blockouts (boulders, stumps, rustic props). | Linux AMD ROCm; \\\~6 GB VRAM \\\[Verified\\\]. | \*\*MIT\*\* (unrestricted commercial) \\\[Verified\\\] | Stable / mature (offline checkpoint) \\\[Verified\\\]. |
| \*\*SimpleGrassTextured\*\* (IcterusGames) | MultiMesh foliage brushing on StaticBody3D meshes with custom meshes, wind, and player bend. | Pure GDScript/shaders; Godot 4.x Linux \\\[Verified\\\]. | \*\*MIT\*\* \\\[Verified\\\] | Active (v2.1.1 released \\\~Nov 2026) \\\[Verified\\\]. |
| \*\*ProtonScatter\*\* (HungryProton) | Procedural non-destructive MultiMesh prop scattering (cobbles, cedars, twigs). | Pure GDScript; Godot 4.x AssetLib \\\[Verified\\\]; \*\*verify 4.7 API\*\* \\\[Unconfirmed\\\]. | \*\*MIT\*\* \\\[Verified\\\] | Active (v4.1 updated Jan 2026) \\\[Verified\\\]. |
| \*\*PlanarReflector-CPP\*\* (DanTrz) | C++ GDExtension planar reflection with SubViewport downscaling & underwater clip compositor. | Godot 4.4+ Linux binaries \\\[Verified\\\]; \*\*smoke-test ABI on 4.7.2\*\* \\\[Unconfirmed\\\]. | \*\*MIT\*\* \\\[Verified\\\] | Maintained (v1.0.3 late 2025; MIT fallback: Smart Planar Reflector v1.1, Jan 2026). |
| \*\*Transparent SSR Water Shader\*\* (collisionsh\\\[span\\\_129\\\](start\\\_span)\\\[span\\\_129\\\](end\\\_span)aped) | Reference shader combining transparency + SSR if ever needed on flat water. | Pure Godot 4.x spatial shader \\\[Verified\\\]. | \*\*MIT\*\* \\\[Verified\\\] | Community release on Godot Asset Store \\\[Verified\\\]. |
| \*\*hi-godot/godot-ai\*\* | Live Godot 4.7+ MCP server (46–47 tools) for scene, node, material, & script edits. | Targets Godot 4.7+, qualified on Linux via uv \\\[Verified\\\]. | \*\*MIT\*\* \\\[Verified\\\] | Very active (v4.3.1 Oct/Nov 2026) \\\[Verified\\\]. |
| \*\*ahujasid/mcp-for-blender\*\* | Live Blender MCP server (viewport screenshots, bpy\\\_api\\\_lookup, Antigravity support). | Native Linux via uv\\\[span\\\_189\\\](start\\\_span)\\\[span\\\_189\\\](end\\\_span)\\\[span\\\_191\\\](start\\\_span)\\\[span\\\_191\\\](end\\\_span)\\\[span\\\_193\\\](start\\\_span)\\\[span\\\_193\\\](end\\\_span)x mcp-for-blender \\\[Verified\\\]. | \*\*MIT\*\* \\\[Verified\\\] | Very active (v2.3.1 Nov 18, 2026; 35k+ stars) \\\[Verified\\\]. |
| \*\*Official Blender Lab MCP Server\*\* | Official Blender Foundation experimental MCP bridge for inspection & batch Python. | Linux, requires Blender 5.1+ \\\[Verified\\\]. | \*\*GPL-3.0-or-later\*\* \\\[Verified\\\] | Active experimental (v1.0.3 Sep 2026) \\\[Verified\\\]. |
| \*Terrain3D\* \*(Not Recommended here)\* | Large-scale heightmap terrain (64×64 m min); noted only if you later add a large valley. | Godot 4.3–4.8+ Linux GDExtension \\\[Verified\\\]. | \*\*MIT\*\* \\\[Verified\\\]\\\[span\\\_232\\\](start\\\_span)\\\[span\\\_232\\\](end\\\_span) | Very active (v1.1.0-stable 2026) \\\[Verified\\\]. |

*Rejected Tools (Constraint Compliance):* **TRELLIS.2** (24 GB VRAM min), **Hunyuan3D 2.0/2.1** (16–29 GB texture VRAM + EU/UK/SK territory exclusion), **Meshy / Cloud Generators** (cloud service), **GDAI MCP & Ziva** (paid/closed source), **NVIDIA Godot RTX Fork** (NVIDIA-only), and **Material Creator** (commercial online license check).

## **9. Known Risks and Smoke Tests to Run First**

Before producing full art kits, spend one afternoon (4–6 hours) running these six focused smoke tests in a throwaway res://tests/smoke/ folder to retire every major technical risk up front:

1.  **Wading Depth Clipping & Low-Sun Sprite Shadows (45 min):** Place a sloped -col ramp, a horizontal Reverse-Z water plane, and your 64 px angler Sprite3D running ALPHA\_SCISSOR\_THRESHOLD = 0.5 under a 20° oblique sun. Walk from dry bank to 0.60 m depth and verify that submerged shins render strictly behind the water with no transparency pop \[Verified\], that the depth-safe refraction guard stops the dry torso from smearing into the water, and whether an auxiliary SHADOWS\_ONLY cross-quad is needed to thicken edge-on shadows \[Verified\].
2.  **Godot 4.7.2 AMD RADV AreaLight3D & Volumetric Fog Frame Cost (30 min):** Build a 200-mesh gray-box room at 2560×1440 with Volumetric Fog, two FogVolumes, SSAO, one DirectionalLight3D, and one AreaLight3D. Measure GPU stage timings in **Debugger → Visual Profiler** with AreaLight3D toggled off vs. on to confirm PR \#119970's AMD VGPR fix is active in your installed Arch binary \[Verified\]. Target \< 6 ms GPU time here; if toggling AreaLight3D spikes opaque pass time by \>30%, update immediately to the newest 4.7.x build or replace it with baked emissive lightmap windows.
3.  **PlanarReflector-CPP vs. Custom SubViewport on Godot 4.7.2 Linux (45 min):** Test PlanarReflector-CPP v1.0.3 (and fallback Smart Planar Reflector v1.1 \[Verified\]) on an empty flat pond with four trees above water and three submerged rocks. Verify clean Linux GDExtension loading on 4.7.2 \[Unconfirmed\], zero underwater rock bleed into the mirror reflection, and \< 2.5 ms GPU cost; if the GDExtension fails ABI checks, switch immediately to a 50-line GDScript half-res SubViewport mirror with visibility-layer separation (Layer 2 excluded).
4.  **Nearest-Neighbor Ground Shimmer Under Smooth Camera Panning (30 min):** Apply a 128×128 px cobble tile (32 px/m) to a sloped bank and pan your 26° FOV camera smoothly at 1440p. Compare filter\_nearest against filter\_nearest\_mipmap\_anisotropic (often ideal for HD-2D: preserves blocky pixels up close while taming far-distance moiré \[Estimate\]) paired with FXAA vs. 2× MSAA, and lock the winner as your project material standard.
5.  **LightmapGI JNLM Denoiser on RX 6700 XT + hi-godot/godot-ai Round-Trip (45 min):** Bake a simple 4-wall log cabin box with one DirectionalLight3D and one AreaLight3D (bounces = 3, use\_denoiser = true, JNLM compute denoiser \[Verified\]) to verify clean Vulkan compute execution on Mesa RADV with no timeouts or corner leaks. Then connect Gemini in Antigravity via hi-godot/godot-ai \[Verified\] and confirm end-to-end scene inspection and prop placement.
6.  **SimpleGrassTextured & ProtonScatter Godot 4.7.2 Script Check (30 min):** Enable both addons in a clean test scene, brush 2,000 grass tufts onto a -col mesh, scatter 100 cobbles with ProtonScatter, and run godot --headless --path . --check-only to catch any Godot 4.7 GDScript strict-typing changes (such as explicit returns on typed method overrides \[Verified\]) before integrating either addon into Cedar Brook.

#### **Works cited**

1\. The Official SQUARE ENIX Website - Tagged, https://www.square-enix-games.com/en\_GB/tagged/platforms:PC 2. Integrating 2D and 3D Game Art: Techniques for a Cohesive Visual, https://www.ixiegaming.com/blog/integrating-2d-and-3d-art/ 3. Best Unity Asset for achieving Octopath Traveler/Paper Mario-esque, https://www.reddit.com/r/Unity3D/comments/181zdx2/best\_unity\_asset\_for\_achieving\_octopath/ 4. Workflow for 2.5D pixel art texturing - Blender Stack Exchange, https://blender.stackexchange.com/questions/238853/workflow-for-2-5d-pixel-art-texturing 5. Playing the Adventures of Elliot demo, I kinda started yearning for, https://www.reddit.com/r/NintendoSwitch/comments/1mfn2cs/playing\_the\_adventures\_of\_elliot\_demo\_i\_kinda/ 6. The early concept art of the settlement on the Wall from our game, https://www.reddit.com/r/conceptart/comments/14ecjh6/the\_early\_concept\_art\_of\_the\_settlement\_on\_the/ 7. Square Enix says their HD-2D solution costs more than people think, https://mynintendonews.com/2022/05/31/square-enix-says-their-hd-2d-solution-costs-more-than-people-think/ 8. What do you think about the HD 2D artstyle, now that it's been nearly, https://www.reddit.com/r/SquareEnix/comments/1xhm5km/what\_do\_you\_think\_about\_the\_hd\_2d\_artstyle\_now/ 9. Tactics Ogre Reborn Producer Explains Why the Latest Remake Isn't, https://www.reddit.com/r/JRPG/comments/xoi07d/tactics\_ogre\_reborn\_producer\_explains\_why\_the/ 10. Review: Triangle Strategy Showcases Sharp Writing, Fuzzy Pixels, https://www.siliconera.com/review-triangle-strategy-showcases-sharp-writing-fuzzy-pixels/ 11. Why does lighting in HD-2D RPGs (mostly known from Octopath, https://www.reddit.com/r/gamedev/comments/1dp4pkb/why\_does\_lighting\_in\_hd2d\_rpgs\_mostly\_known\_from/ 12. Workflow for pixel art texturing 3D models : r/blenderhelp - Reddit, https://www.reddit.com/r/blenderhelp/comments/ptus3l/workflow\_for\_pixel\_art\_texturing\_3d\_models/ 13. Setting up pixel art graphics in Godot 4 | GDQuest Library, https://www.gdquest.com/library/pixel\_art\_setup\_godot4/ 14. Pixel art in Sprite3D Godot 4, https://godotforums.org/d/37595-pixel-art-in-sprite3d-godot-4 15. r/godot on Reddit: Pixel-Perfect 'Fake 2D' in 3D — My Journey And A, https://www.reddit.com/r/godot/comments/1k7id1b/pixelperfect\_fake\_2d\_in\_3d\_my\_journey\_and\_a/ 16. I'm trying out HD-2D style focus blur, does it add depth or too smudgy?, https://www.reddit.com/r/godot/comments/1x0zytx/im\_trying\_out\_hd2d\_style\_focus\_blur\_does\_it\_add/ 17. HD-2D Look Kit for Godot 4 — Tilt-Shift Blur, Bloom & Storybook, https://lkailin72-web.itch.io/hd2d-look-kit 18. What's New in Godot 4.7: AreaLight3D, HDR and More, https://godotlearning.com/blog/godot-4-7-whats-new 19. Godot 4.7: the changes worth knowing - LoreOwl, https://loreowl.com/blogs/godot-4-7 20. Outline and Glow Shader Sprite 3D, https://godotshaders.com/shader/outline-and-glow-shader-sprite-3d/ 21. SpriteBase3D — Godot Engine (4.4) documentation in English, https://docs.godotengine.org/en/4.4/classes/class\_spritebase3d.html 22. \[Godot\] Mastering 2D Lighting - Medium, https://medium.com/@merxon22/godot-mastering-2d-lighting-a949320e1f68 23. Applying a light to both sides of a Sprite3d? : r/godot - Reddit, https://www.reddit.com/r/godot/comments/jk2r4l/applying\_a\_light\_to\_both\_sides\_of\_a\_sprite3d/ 24. Is my game's art style appealing? Want to know before continuing, https://www.reddit.com/r/IndieDev/comments/1fhiymb/is\_my\_games\_art\_style\_appealing\_want\_to\_know/ 25. Blender Release Notes - September 2026 Latest Updates, https://releasebot.io/updates/blender 26. Import AI 3D Models into Godot 4: Meshy, Blender, Poly Haven, https://godotawesome.com/ai-3d-models-to-godot/ 27. Import process — Godot Engine (stable) documentation in English, https://docs.godotengine.org/en/stable/tutorials/assets\_pipeline/import\_process.html 28. Importing 3D scenes - gltf - Godot Docs, https://docs.godotengine.org/en/4.0/getting\_started/workflow/assets/importing\_scenes.html 29. Importing 3D scenes — Godot Engine (3.5) documentation in English, https://docs.godotengine.org/en/3.5/tutorials/assets\_pipeline/importing\_scenes.html 30. Import configuration — Godot Engine (4.7) documentation in English, https://docs.godotengine.org/en/4.7/tutorials/assets\_pipeline/importing\_3d\_scenes/import\_configuration.html 31. Blender-Godot Pipeline - Godot Asset Store, https://store.godotengine.org/asset/michael-jared/blender-godot-pipeline/ 32. Godot 4.7, Lights, Camera, Action\!, https://godotengine.org/releases/4.7/ 33. Godot 4.7 turns up HDR | DIGITAL PRODUCTION, https://digitalproduction.com/2026/06/23/godot-4-7-turns-up-hdr/ 34. How to Make a Triplanar Shader in Godot \[Visual + Code\] - Blog, https://blog.febucci.com/2025/10/how-to-make-a-triplanar-shader-in-godot/ 35. Triplanar shader that also supports using vertex color for additional, https://www.reddit.com/r/Unity3D/comments/1kvra9v/triplanar\_shader\_that\_also\_supports\_using\_vertex/ 36. How to Make Godot 3D Look Better: 12 Changes, Same Models, https://codingquests.io/blog/how-to-make-godot-3d-look-better 37. HD-2D Pixel Art Kit for Godot by artjosh - itch.io, https://artjo.itch.io/hd-2d-pixel-art-kit-for-godot 38. Godot 3D Optimization Guide (2026): Making Godot 4.x 3D Games, https://www.strayspark.studio/blog/godot-3d-optimization-guide-2026 39. IcterusGames/SimpleGrassTextured: Plugin to make grass on Godot 4, https://github.com/IcterusGames/SimpleGrassTextured 40. Simple Grass Textured by IcterusGames - itch.io, https://icterusgames.itch.io/simple-grass-textured 41. GitHub - devanshutak25/3d-resources: Curated, CC0 reference hub, https://github.com/devanshutak25/3d-resources 42. Asset Library - Godot Engine, https://godotengine.org/asset-library/asset?page=4\&category=2D\&sort=downloads 43. Making trees — Godot Engine (latest) documentation in English, https://docs.godotengine.org/en/latest/tutorials/shaders/making\_trees.html 44. Patch Notes & Changelog — Bribe The Brave | Brewing Turtle Games, https://brewingturtlegames.com/patch-notes 45. ComfyUI: Open Source Alternative to Higgsfield AI and Krea AI, https://www.opensourcealternatives.to/item/comfyui 46. torchvulkan, a Vulkan compute backend for PyTorch. - Reddit, https://www.reddit.com/r/vulkan/comments/1ybem65/torchvulkan\_a\_vulkan\_compute\_backend\_for\_pytorch/ 47. Material Maker by RodZilla - itch.io, https://rodzilla.itch.io/material-maker 48. Material Maker on Steam, https://store.steampowered.com/app/4110830/Material\_Maker/ 49. Material Maker – Free Download for Windows New Version 2027, https://community.samsung.com/sa/conversations/adcc6e/material-maker-free-download-for-windows-new-version-2027/6afaf123271bf3d5887de169 50. All 1834 AI models A to Z — AIDb - The AI Database, https://theaidatabase.com/models.html 51. Best ComfyUI Extensions and Nodes Directory - RunComfy, https://www.runcomfy.com/comfyui-nodes 52. Hunyuan3D 2.1 vs TRELLIS.2 vs TripoSR (2026), https://triposr.org/blog/hunyuan3d-vs-trellis 53. TripoSR vs SF3D vs Hunyuan3D 2.1 (2026): Open-Source Image-to, https://www.triposrai.com/guides/triposr-vs-sf3d-vs-hunyuan3d-2026/ 54. Local Ai Generation of Nsfw 3D Models — Grokipedia, https://admin.field.studio/241011781/0771991.html 55. Trellis 2 vs Hunyuan 3D: Complete Comparison (2026 Benchmarks), https://trellis2.app/blog/trellis-2-vs-hunyuan-3d 56. Not working on AMD cards? · Issue \#52 · Tencent-Hunyuan ... - GitHub, https://github.com/Tencent-Hunyuan/Hunyuan3D-2/issues/52 57. Hunyuan3D-2.1 vs TRELLIS.2 (2026) - Image to 3D Model Generator, https://image3d.io/compare/hunyuan3d-2-1-vs-trellis-2-2026/ 58. Water Shader for Godot 4 - Tributary: Flowing Rivers, Lakes, Ocean, https://bitwisegaming.itch.io/tributary-godot-rivers-ponds-coast-water 59. Stylized Water Shader - Godot Learning, https://godotlearning.com/shaders/stylized-water 60. Stylized water in Godot 4: shallow/deep colour + shoreline foam, https://adielfru.itch.io/stylized-fx-shaders-godot/devlog/1807382/stylized-water-in-godot-4-shallowdeep-colour-shoreline-foam-from-the-depth-texture 61. Advanced post-processing - Godot Docs, https://docs.godotengine.org/en/latest/tutorials/shaders/advanced\_postprocessing.html 62. Water - Godot Asset Store, https://store.godotengine.org/search/?query=%23water 63. Took me one week but I have figured out reflections (SSR) using, https://www.reddit.com/r/godot/comments/1jmc6jo/took\_me\_one\_week\_but\_i\_have\_figured\_out/ 64. Godot 4.4.1 Transparent Water Shader with SSR and Refraction, https://www.youtube.com/watch?v=B8KeAzCApvc 65. Godot Lighting Exploration | Queen Of Squiggles's Blog, https://queenofsquiggles.github.io/tech/godot-lighting-exploration/ 66. shoreline foam and caustics on the bottom from a single plane : r/godot, https://www.reddit.com/r/godot/comments/1vvixhn/free\_stylized\_water\_in\_godot\_4\_shoreline\_foam\_and/ 67. PlanarReflector-CPP - Godot Asset Library, https://godotengine.org/asset-library/asset/4102 68. how to add realtime planar reflections to my water shader?, https://godotforums.org/d/39773-how-to-add-realtime-planar-reflections-to-my-water-shader 69. Absorption Based Stylized Water - Godot Shaders, https://godotshaders.com/shader/absorption-based-stylized-water/ 70. Sprite3D Depth Sorting Issues? : r/godot - Reddit, https://www.reddit.com/r/godot/comments/i0d93h/sprite3d\_depth\_sorting\_issues/ 71. sprite3d objects do not retain depth when there is a transparent, https://stackoverflow.com/questions/77743168/sprite3d-objects-do-not-retain-depth-when-there-is-a-transparent-object-undernea 72. Interactive water shader for Godot 4.3 - GitHub, https://github.com/Namey5/godot-interactive-water 73. Godot 4.6 Dynamic Water Ripples Update – V2.0.1 - Realism - Reddit, https://www.reddit.com/r/godot/comments/1ui7rro/godot\_46\_dynamic\_water\_ripples\_update\_v201\_realism/ 74. Godot 4.7 DrawableTexture2D: Draw Directly Onto Textures, https://codingquests.io/blog/godot-4-7-drawabletexture-tutorial 75. Godot 3D Lighting and Materials: Make a Small Scene Read Clearly, https://godotlearning.com/blog/godot-3d-lighting-materials-guide 76. Godot 4.7 3D Lighting: AreaLight3D, HDR Output, and Getting a, https://www.strayspark.studio/blog/godot-4-7-3d-lighting-arealight3d-hdr-guide 77. Godot 4.7: Stable Release Date, HDR & Key Features - Ziva, https://ziva.sh/blogs/godot-4-7 78. Volumetric Fog Demo - Godot Asset Store, https://store.godotengine.org/asset/godot-foundation/volumetric-fog-demo/ 79. Fog Volumes arrive in Godot 4.0, https://godotengine.org/article/fog-volumes-arrive-in-godot-4/ 80. How to Make God Rays in Godot 4 | Quick Tutorial - YouTube, https://m.youtube.com/watch?v=pGhAbO-5\_iI 81. Godot 4.6 Rendering Deep Dive: SSR Rewrite, Lightmapper, https://www.strayspark.studio/blog/godot-46-rendering-deep-dive-ssr-lightmapper-performance 82. Introduction to global illumination - Godot Docs, https://docs.godotengine.org/en/stable/tutorials/3d/global\_illumination/introduction\_to\_global\_illumination.html 83. Feature: LightmapGI bake op · Issue \#1177 - godot-ai - GitHub, https://github.com/hi-godot/godot-ai/issues/1177 84. Is there a way to get "Alpha Cut" shadows on Sprites with custom, https://www.reddit.com/r/godot/comments/1hldtxf/is\_there\_a\_way\_to\_get\_alpha\_cut\_shadows\_on/ 85. Reading Water: How to Fly Fish - High N Dry Fishing Products, https://highndryfishingproducts.com/how-to-read-water-for-fishing/ 86. WEBFISHING Review for PC: Man, I Love Fishing - GameFAQs, https://gamefaqs.gamespot.com/pc/480764-webfishing/reviews/177911 87. The Gamer's Reset: Our Favorite Cozy Games for High-Stress Days, https://monolithgaming.org/cozy-games-for-high-stress-days/ 88. 22 Best Fishing Games for Adventure Lovers in 2026 - Eneba, https://www.eneba.com/hub/games/best-fishing-games/ 89. My Top 5 Chill Idle Fishing Games on Steam\! - Lemon8 App, https://www.lemon8-app.com/@theoscillatingoce/7518613167657075214?region=us 90. 20 Games From The June 2025 Steam Next Fest That You Should, https://press-start.com.au/features/2025/06/09/20-games-from-the-june-2025-steam-next-fest-that-you-should-wishlist/ 91. Reading Pocket Water for Tenkara Reach: Fish the 15-Foot Squares, https://ffipodcast.com/blogs/fly-fishing-insider-podcast-blog/reading-pocket-water-for-tenkara-reach-fish-the-15-foot-squares 92. Smallmouth Bass Tenkara: River Tactics, Rod Class, and Flies, https://ffipodcast.com/blogs/fly-fishing-insider-podcast-blog/smallmouth-bass-tenkara-river-tactics-rod-class-and-flies 93. Reading water | Pennsylvania Fly Fishing, https://www.paflyfish.com/threads/reading-water.14054/ 94. How to Read Water for Trout - Into Fly Fishing, https://intoflyfishing.com/how-to-read-water-for-trout/ 95. Improve Your Skill at Reading Water for Fly Fishing: Riffles, https://www.thetriplehaul.com/post/improve-your-skill-at-reading-water-for-fly-fishing-riffles 96. Moonglow Bay: My Cozy Fishing & Cooking Game Review\!, https://www.lemon8-app.com/@cozygamerval/7417915033839305221?region=us 97. Navigation (grid A\*, point graphs, navigation meshes, https://engine.mainframe.games/docs/design/navigation/ 98. awesome-gamedev-agent-skills/skills/godot/godot-nodes-scenes, https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/main/skills/godot/godot-nodes-scenes/SKILL.md 99. 5 Engineering Decisions That Made Godot the Fastest-Growing, https://dev.to/ziva/5-engineering-decisions-that-made-godot-the-fastest-growing-game-engine-5hgh 100. JAMER: Project-Level Code Framework Dataset and Benchmark on, https://arxiv.org/html/2606.19830v1 101. Resources — Godot Engine (stable) documentation in English, https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html 102. AI Skill for Any LLM - Godot Scene Management - TypingMind, https://www.typingmind.com/skills/thedivergentai-godot-scene-management 103. GitHub - hi-godot/godot-ai: Production-grade MCP server and AI, https://github.com/hi-godot/godot-ai 104. Best Godot MCP Servers for Claude Code (2026): Free vs Paid, https://gamedevaihub.com/best-godot-mcp-servers-claude-code/ 105. Godot MCP by mcintalmo - Glama, https://glama.ai/mcp/servers/mcintalmo/godot-engine-mcp 106. Command line tutorial — Godot Engine (4.4) documentation in English, https://docs.godotengine.org/en/4.4/tutorials/editor/command\_line\_tutorial.html 107. GitHub - ahujasid/mcp-for-blender: Community plugin to control, https://github.com/ahujasid/mcp-for-blender 108. Is There an Official Blender MCP? Blender Lab vs MCP ... - StraySpark, https://www.strayspark.studio/blog/official-blender-mcp-server-comparison-2026 109. Blender MCP: official vs community server and setup - Voyager, https://voyager.so/blog/blender-mcp 110. MCP para Blender | MCP Servers - LobeHub, https://lobehub.com/es/mcp/ahujasid-mcp-for-blender 111. topotopo-dev - GitHub, https://github.com/topotopo-dev/topotopo 112. AMD Vulkan Drivers | AMDVLK vs AMDGPU-PRO vs RADV - Reddit, https://www.reddit.com/r/linux\_gaming/comments/1frhj73/amd\_vulkan\_drivers\_amdvlk\_vs\_amdgpupro\_vs\_radv/ 113. 60%+ FPS loss in Forward+ rendering performance compared to 4.6.3, https://github.com/godotengine/godot/issues/119963 114. Docs: Welcome to Material Creator - BiteTheBytes, https://www.bitethebytes.com/docs/material-creator/welcome/introduction 115. Smart Planar Reflector - Godot Asset Library, https://godotengine.org/asset-library/asset/4191 116. TokisanGames/Terrain3D: A high performance, editable terrain, https://github.com/TokisanGames/Terrain3D 117. Using Lightmap global illumination - Godot Docs, https://docs.godotengine.org/en/latest/tutorials/3d/global\_illumination/using\_lightmap\_gi.html 118. LightmapGI — Godot Engine (4.4) documentation in English, https://docs.godotengine.org/en/4.4/classes/class\_lightmapgi.html