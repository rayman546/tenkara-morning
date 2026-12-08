# **Local AI Pixel Art & Animation Pipeline for Godot HD-2D: Deep Research (2026-12-08)**

**Date Anchor (AS\_OF):** 2026-12-08  
**Research Depth:** Level 5 (Ultra-Deep, Multi-Wave Parallel Subagents + Wave 2 Red-Team & Loop-Back Audit)  
**Target Project:** Cozy Non-Chibi Isometric HD-2D Tenkara Fishing Game in Godot 4.x (2D pixel-art characters on 3D backgrounds)  
**Target Hardware & Stack:** Windows 11 Pro, AMD Radeon RX 6700 XT (12 GB VRAM, RDNA2 gfx1031), 32 GB DDR4 RAM; local Qwen4 multimodal agent (automatic VRAM unload/load already solved), ComfyUI with Qwen-Image 2.1, Blender, and Godot.

# **Executive Summary & Recommended Architecture Blueprint**

Building a repeatable local AI pipeline for **non-chibi animated pixel-art characters** in an **HD-2D Godot game** (2D pixel-art sprites standing inside lit 3D mountain-stream environments) runs directly into a well-documented technical divide: pure 2D image and video diffusion models excel at static concept art, dialogue portraits, fish species icons, and seamless textures, yet still fail reliably at strict frame-to-frame animation consistency, locked 2:1 isometric camera angles, foot-anchor stability, and ultra-thin held props such as a 10 to 13 foot flexible tenkara rod \[VERIFIED\] / \[MY ESTIMATE\].

  

Across 30+ primary sources audited in December 2026 (including official Hugging Face model cards, ComfyUI and Godot 4.7 documentation, Blender CLI guides, late-2026 pixel-art post-processing repositories, and Steam/itch.io/USCO legal guidance), five headline conclusions dictate the optimal framework for your exact rig and game:

  

1.  **Use a Hybrid Two-Lane Production Architecture (Blender 3D-to-2D for Animated Characters; ComfyUI for Concept Art, Textures, Portraits & Static Sprites)** **\[MY ESTIMATE\]****:** Rather than forcing ComfyUI to hallucinate consistent 8-way non-chibi walk and casting frames, let your local **Qwen4** agent orchestrate **headless Blender (****blender --background --python****)** with a **CC0 MPFB2** rigged non-chibi angler (plus Mixamo locomotion and Rigify IK casting poses) to render pixel-crisp orthographic sprites alongside exact 1:1 camera-space **Normal Maps** and **Roughness Maps** \[VERIFIED\]. Reserve **ComfyUI** for character concept turnarounds, hand-painted UV textures applied to the 3D angler and stream environment, UI/dialogue portraits, fish species encyclopedia sprites, and static props \[MY ESTIMATE\].
2.  **Never Bake the Tenkara Rod and Fixed Line into Character Sprite Sheets** **\[MY ESTIMATE\]****:** Baking a flexible 3.5 m tenkara rod and thin level/furled line into pixel sprites explodes canvas dimensions, destroys AI consistency, and prevents dynamic bending against fish pulls. Export a per-frame 2D/3D hand\_socket coordinate from Blender (or animate a Marker3D in Godot) and render the flexible rod and fixed tenkara line procedurally in Godot using a Bezier ImmediateMesh + Verlet chain anchored to the rod tip (lillian) and fly (kebari), paired with shader-array water ripples \[VERIFIED\] / \[MY ESTIMATE\].
3.  **Critical Commercial-Readiness Warning on Qwen-Image 2.1** **\[VERIFIED\]****:** While **Qwen-Image 2.1** (released September 20, 2026) is an impressive 7B unified text-to-image + editing model with native 2K output and native 4-channel RGBA transparency ([Qwen/Qwen-Image-2.1](https://huggingface.co/Qwen/Qwen-Image-2.1)), it is licensed under the **Qwen Research License Agreement ("FOR NON-COMMERCIAL PURPOSES ONLY")** ([Qwen-Image-2.1 LICENSE](https://github.com/QwenLM/Qwen-Image-2.1/blob/main/LICENSE)). It is completely fine for your personal prototyping phase today, but if you ever decide to release commercially on Steam or itch.io, swap shipped AI-generated assets to end-to-end **Apache 2.0** models (**FLUX.2 \[klein\] 4B**, **Z-Image-Turbo**, or **Qwen-Image-Edit-2511**) or keep all shipped sprites inside the **Blender 3D-to-2D pipeline** (which is fully copyrightable under U.S. Copyright Office Part 2 rules and requires zero Steam/itch.io generative-AI disclosure) \[VERIFIED\].
4.  **Deterministic Post-Processing Beats Raw AI Pixels Every Time** **\[VERIFIED\]****:** Even pixel-art LoRAs emit "mixels" (irregular cell grids, anti-aliased fringes, and color bloat). Pair your pipeline with late-2026 deterministic tools that run cleanly on Windows + AMD RX 6700 XT: **PixelOE v1.0.1** (explicitly targeting d3d12 or vulkan via SlangPy, not "auto"), **pixfix v0.2.0** (prebuilt Windows Rust CLI with OKLab palette locking and --lospec fetching), **ProperPixelArt v2.0.0** (shared-mesh animation locking), and **alpha-bleed** to eliminate 3D dark halo fringes \[VERIFIED\].
5.  **Closed-Loop Agentic Control Requires Two QA Gates** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:** Wire Qwen4 to **ComfyUI** via artokun/comfyui-mcp (--compact mode, Node 22.14+/24+, never calling restart\_comfyui start on Windows) or direct REST/WebSocket API, to **Blender** via manifest-driven blender --background --python subprocesses (active Windows desktop session supports EEVEE\!), and to **Godot 4.7** via godot --headless --import or shin2344234/godot-mcp (\>=0.1.2, compact mode). Split visual QA into **Gate 1 (deterministic Python/Rust checks for grid, palette, alpha leaks, and foot-anchor jitter)** and **Gate 2 (Qwen4 multimodal inspection of 4x to 8x nearest-upscaled contact sheets with burnt-in cell IDs)** \[VERIFIED\] / \[MY ESTIMATE\].

## **End-to-End Recommended Pipeline Summary (****\[MY ESTIMATE\]****)**

|  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: |
| \*\*Asset Class\*\* | \*\*Primary Generator\*\* | \*\*Animation / Multi-View Method\*\* | \*\*Post-Processing & Normal Maps\*\* | \*\*Godot 4.7 Ingestion\*\* |
| \*\*Animated Angler & NPCs (Non-Chibi)\*\* | MPFB2 (CC0) rigged mesh in Blender + ComfyUI concept/UV textures | Headless bpy 4-way/8-way ortho turntable (Mixamo walk/idle + Rigify IK tenkara poses) | PixelOE (d3d12/vulkan) + OKLab Lospec palette lock + Blender Camera-Space Normal & Roughness AOVs + alpha-bleed | QuadMesh or Sprite3D.material\\\_override with spatial shader (NORMAL\\\_MAP, filter\\\_nearest, ALPHA\\\_SCISSOR) |
| \*\*Tenkara Rod, Fixed Line & Fly\*\* | Procedural Godot geometry | Real-time Bezier rod flex + 12-16 pt Verlet line pinned to exported hand\\\_socket | Pixel-width ribbon + shader-array river ripples | ImmediateMesh + Marker3D socket + Forward+ depth water shader |
| \*\*Fish Species, Portraits & UI Icons\*\* | ComfyUI (Qwen-Image 2.1 for personal; FLUX.2-klein-4B or Z-Image-Turbo Apache 2.0 for commercial) | Static or 2-frame wiggle/flop | pixfix (Windows CLI) or ProperPixelArt + Lospec OKLab palette + alpha-bleed | SpriteFrames .tres / Texture2D (compress/mode=0, mipmaps=false) |
| \*\*3D Stream Environment & Props\*\* | Blender low-poly modular terrain + optional TripoSG-rocm static props | Static 3D meshes + animated Forward+ water shader | Uniform 32 px/m texel density + pixel-snapped UVs + ComfyUI tileable textures | Native Godot 4.7 Forward+ MeshInstance3D + Narrow-FOV Perspective Camera + CameraAttributesPractical DoF |

# **1. Methodology, Date Anchor & Hardware Baseline**

## **Research Methodology & Verification Standard**

This Level 5 dossier is anchored to **2026-12-08** and executed across two structured waves:

  

  - **Wave 1 (6 Parallel Specialist Subagents):** Primary-source investigation spanning (1) Qwen-Image 2.1 and local ComfyUI pixel-art models, (2) local character animation and Blender 3D-to-2D pipelines, (3) deterministic pixel-art post-processing and normal-map tooling, (4) Qwen4 agentic orchestration across ComfyUI/Blender/Godot, (5) Godot 4.x HD-2D rendering and tenkara physics visuals, and (6) Steam/itch.io/USCO licensing and non-chibi HD-2D art direction.
  - **Wave 2 (Adversarial Red-Team & Loop-Back Verification):** Targeted audits that resolved a Wave 1 conflict over Godot 4.7 Sprite3D normal-map support (godot-proposals\#3979), verified local Windows 11 desktop-session blender --background EEVEE behavior, audited AMD RDNA2/Windows traps across SpriteKiln, PixelOE, ProperPixelArt, comfyui-mcp, and godot-mcp, and verified exact commercial licenses for MPFB2 and key Apache 2.0 LoRAs.
  - **Claim Classification Key:**
      
      - \[VERIFIED\] = Directly confirmed by opening and reading an authoritative primary source (official docs, GitHub repo/LICENSE, Hugging Face model card, arXiv paper, or legal policy page) cited inline.
      - \[UNCONFIRMED\] = Plausible or indirectly referenced, but primary proof was unavailable, conflicting, or not independently benchmarked on AMD RDNA2 Windows.
      - \[MY ESTIMATE\] = Engineering synthesis, architecture recommendation, or performance/frame-budget estimate derived from verified constraints.

## **Hardware & Compute Baseline (Windows 11 + AMD RX 6700 XT 12 GB)**

Because your automatic VRAM unload/load cycle between Qwen4 and ComfyUI is already working, the remaining hardware constraint is AMD RDNA2 (gfx1031, 12 GB VRAM) Windows backend compatibility for image/video generation versus native Vulkan/Direct3D graphics:

  

  - **Official AMD Windows ROCm/HIP SDK 7.2.0 Drops RDNA2** **\[VERIFIED\]****:** AMD's official [HIP SDK for Windows 7.2.0 System Requirements](https://rocm.docs.amd.com/projects/install-on-windows/en/latest/reference/system-requirements.html) (official, 2026-07-31) explicitly lists the RX 6700 XT (gfx1031) as unsupported for Runtime, HIP SDK, and Debugger; official Windows ROCm covers only RDNA3 (RX 7000), RDNA3.5, and RDNA4 (RX 9000).
  - **DirectML Removed; ZLUDA Deprecated in Favor of TheRock ROCm Forks** **\[VERIFIED\]****:** Upstream ComfyUI removed DirectML support in Comfy-Org\#17711 (\~November 2026), and [patientx/ComfyUI-Zluda](https://github.com/patientx/ComfyUI-Zluda) (community, updated Dec 2026) now directs RDNA1-RDNA4 users to migrate to **patientx-cfz/comfyui-rocm** (built on AMD's TheRock gfx103X-all PyTorch/ROCm wheels, with ComfyUI-INT8-Fast-ROCM, Flash Attention, Triton, and Sage Attention; see [ComfyUI-Zluda Issue \#435](https://github.com/patientx/ComfyUI-Zluda/issues/435), community, 2026-02 to 2026-06, and [patientx-cfz/comfyui-rocm](https://github.com/patientx-cfz/comfyui-rocm), community, late 2026).
  - **GGUF Slowdown Warning on AMD Windows ROCm** **\[VERIFIED\]****:** Community reports on the [ComfyUI Official ROCm Blog](https://blog.comfy.org/p/official-amd-rocm-support-arrives) (official/community comments, 2026-02-15) flag severe GPU underutilization when running certain GGUF UNET loaders on AMD Windows ROCm, making native FP8/INT8 or safetensors checkpoints preferable where they fit in 12 GB VRAM (while qwen-image-edit INT8 on RDNA2 specifically required setting dtype=float32 per patientx-cfz/comfyui-rocm).
  - **Native Graphics Advantage** **\[VERIFIED\]****:** Both **Blender** (Workbench/EEVEE via OpenGL/Vulkan and Cycles via HIP) and **Godot 4.7** (Forward+ Vulkan) run natively on standard Windows AMD Adrenalin drivers with zero ROCm/CUDA friction.

# **2. Local Pixel-Art Image Generation Models & ComfyUI Ecosystem**

## **2.1 Qwen-Image 2.1 & the 2025-2026 Qwen-Image Family**

Understanding the exact split between the 2025 20B Qwen-Image releases and the September 2026 **Qwen-Image 2.1** release is essential for both technical workflow design and future licensing:

  

  - **Qwen-Image 2.1 & 2.1-Turbo (Released 2026-09-20)** **\[VERIFIED\]****:** A unified text-to-image and image-editing architecture combining a **7B-parameter Single-Stream DiT** (32 layers) with a **Qwen3-VL 8B** text encoder (qwen3vl\_8b) and a **4-channel RGBA VAE** ([Qwen-Image-2.1 Blog](https://qwen.ai/blog?id=qwen-image-2.1), official, 2026-09-20; [Qwen/Qwen-Image-2.1](https://huggingface.co/Qwen/Qwen-Image-2.1), official, 2026-09-20).
      
      - **Standout Feature for Game Assets (Native RGBA & Multi-Reference):** Generates native 2048x2048 images with **true 4-channel RGBA transparency** directly from text or edits, removing the need for separate background-removal passes on clean static sprites ([Comfy.org Qwen-Image 2.1 Docs](https://comfy.org/qwen-image-2.1/), official, Sep 2026). Uses **mixed-granularity attention** and **prefix KV cache reuse** so up to 10 reference images (up to 16 image inputs in ComfyUI's Text Encode Qwen Image 2.1 node) are encoded once on step 1. ComfyUI's official docs specifically showcase a 4-view character turnaround sheet and warn that you must connect the node's own latent output (not an empty latent) to avoid spatial edit shift \[VERIFIED\].
      - **12 GB RX 6700 XT Fit:** Full BF16 diffusion weights are \~14.2 GB plus qwen3vl\_8b (\~8 GB in FP8/INT8), exceeding 12 GB \[VERIFIED\]. On 12 GB VRAM with 32 GB RAM, use **Qwen-Image-2.1-Turbo** (8-step distilled, CFG=1; [Qwen/Qwen-Image-2.1-Turbo](https://huggingface.co/Qwen/Qwen-Image-2.1-Turbo), official, 2026) in Q6\_K GGUF (\~5.5-5.84 GB) or Q5\_K\_M (\~4.6-4.89 GB) ([AlperKTS/Qwen-Image-2.1-GGUF](https://huggingface.co/AlperKTS/Qwen-Image-2.1-GGUF), community, 2026; [unsloth/Qwen-Image-2.1-Turbo-GGUF](https://huggingface.co/unsloth/Qwen-Image-2.1-Turbo-GGUF), community, 2026), and set ComfyUI's Qwen Image 2.1 Cache node to cpu or int8 \[VERIFIED\]. Expected speed on RX 6700 XT is \~15 to 35 seconds per 1024x1024 Turbo image \[MY ESTIMATE\].
      - **Pixel-Art LoRA Gap on 2.1** **\[VERIFIED\]** **/** **\[UNCONFIRMED\]****:** While Qwen-Image-2.1 has 192 adapters on Hugging Face as of Dec 2026, no widely benchmarked pixel-art sprite-sheet LoRA was verified for 2.1 \[UNCONFIRMED\]. Base 2.1 LoRAs are incompatible with 2.1-Turbo, and community trainers report domain degradation when fine-tuning directly on Turbo ([MicksHF/Qwen-Image-2.1-Anime-Fusal](https://huggingface.co/MicksHF/Qwen-Image-2.1-Anime-Fusal), community, 2026).
      - **License Catch** **\[VERIFIED\]****:** Qwen-Image-2.1 and 2.1-Turbo use the **Qwen Research License Agreement (Non-Commercial Only)** ([Qwen-Image-2.1 LICENSE](https://github.com/QwenLM/Qwen-Image-2.1/blob/main/LICENSE)).
  - **2025 20B Apache 2.0 Qwen-Image Family (****Qwen-Image-Edit-2511****)** **\[VERIFIED\]****:** Released Dec 23, 2025 under **Apache 2.0** ([Qwen/Qwen-Image-Edit-2511](https://huggingface.co/Qwen/Qwen-Image-Edit-2511), official), with 222 Hugging Face adapters and strong character/viewpoint consistency. In [bunnyUFO-lab/pixel-studio-comfyui-workflows](https://github.com/bunnyUFO-lab/pixel-studio-comfyui-workflows) (community, updated Nov 2026, MIT), Qwen-Image-Edit-2511 at 4 steps won blind quality picks for 1-sprite-to-8-direction turnarounds (image-to-directions-2511) and palette-preserving sprite recolors (sprite-edit-2511). Also has an Apache 2.0 pixel-art LoRA (artificialguybr/PIXELART-REDMOND-QWENIMAGE for Qwen-Image-2512; [ArtificialGuyBR Blog](https://artificialguy.com/blog/pixelart-redmond-qwenimage/), community, 2026-08-16). Tradeoff: 20B parameters require Q4/Q5 quantization and heavy RAM offloading on 12 GB VRAM \[VERIFIED\].

## **2.2 Top Open-Source ComfyUI Alternatives (Late 2026)**

|  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: |
| \*\*Model / Stack\*\* | \*\*Architecture & Size\*\* | \*\*License\*\* | \*\*12 GB RX 6700 XT Fit\*\* | \*\*Best Role in Cozy Tenkara HD-2D Pipeline\*\* |
| \*\*Qwen-Image 2.1 / Turbo\*\* | 7B DiT + Qwen3-VL 8B + RGBA VAE |  \*\*Non-Commercial (Research)\*\* | Good in Q5/Q6 GGUF + CPU/INT8 KV cache | Personal prototyping, RGBA character turnarounds, concept art \\\[VERIFIED\\\] |
| \*\*FLUX.2 \\\[klein\\\] 4B\*\* | 4B Rectified Flow DiT + \\\~4B Qwen3 |  \*\*Apache 2.0\*\* | \*\*Strong\*\* (\\\~13 GB BF16; easy FP8/INT8) | Commercial-safe T2I + multi-ref editing (4 steps); has Apache 2.0 2x2 isometric/side/top sprite-sheet LoRA (fal/flux-2-klein-4b-spritesheet-lora) \\\[VERIFIED\\\] |
| \*\*Z-Image-Turbo\*\* | 6B S3-DiT + Qwen3 + Flux VAE |  \*\*Apache 2.0\*\* | \*\*Strong\*\* (\\\~11.5 GB BF16; fast FP8/INT8) | Commercial-safe 8-step generation; 896 HF adapters incl. Apache 2.0 tarn59/pixel\\\_art\\\_style\\\_lora\\\_z\\\_image\\\_turbo (official ComfyUI template); ideal for portraits, fish, icons, textures \\\[VERIFIED\\\] |
| \*\*Qwen-Image-Edit-2511\*\* | 20B DiT + Qwen2.5-VL |  \*\*Apache 2.0\*\* | Tight (Q4/Q5 GGUF + heavy RAM offload) | Commercial-safe 8-direction sprite turnarounds & palette-locked recolors \\\[VERIFIED\\\] |
| \*\*FLUX.2 \\\[klein\\\] 9B\*\* | 9B Rectified Flow DiT |  FLUX Non-Commercial v2.1 | Moderate (Q5/Q6 or INT8 + offload) | Has LPC 4-direction sprite LoRA (Mystic07/flux-lora-spritesheet), but non-commercial \\\[VERIFIED\\\] |
| \*\*SDXL 1.0 +\*\* \*\*pixel-art-xl\*\* | \\\~3.5B UNet |  OpenRAIL++-M | \*\*Excellent\*\* (\\\~6-7 GB) | Fast ControlNet (OpenPose/Depth) + LCM compositions; weak for finished pixel sprites without heavy cleanup \\\[VERIFIED\\\] |
| \*\*PixelWave FLUX.1-dev\*\* | 12B FLUX.1-dev fine-tune |  FLUX.1-dev Non-Commercial | Tight (GGUF + offload) | General art/photo model (not a pixel-art model despite its name) \\\[VERIFIED\\\] |

  

  - **Primary Verification Notes** **\[VERIFIED\]****:**
      
      - [black-forest-labs/FLUX.2-klein-4B](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B) (official, Jan 15 / updated Apr 6, 2026) and [fal/flux-2-klein-4b-spritesheet-lora](https://huggingface.co/fal/flux-2-klein-4b-spritesheet-lora) (official/industry) are both **Apache 2.0** end-to-end; the fal LoRA turns a single image into a 2x2 grid (isometric front-right, isometric front-left, side, top-down).
      - [Tongyi-MAI/Z-Image-Turbo](https://huggingface.co/Tongyi-MAI/Z-Image-Turbo) (official, Nov 27, 2025) and [tarn59/pixel\_art\_style\_lora\_z\_image\_turbo](https://huggingface.co/tarn59/pixel_art_style_lora_z_image_turbo) (community, Nov 30, 2025; featured on [Comfy.org Hub](https://comfy.org/hub/models/local/pixel-art-style-z-image-turbo/)) are both **Apache 2.0** end-to-end. Note: use base Tongyi-MAI/Z-Image if training custom character LoRAs, as Turbo is marked non-fine-tunable \[VERIFIED\].
      - **RetroDiffusion (****retrodiffusion.ai****)** remains a closed-source hosted SaaS/API ($0.03 to $0.18/image); only its browser post-processing utilities run locally ([Retro Diffusion](https://retrodiffusion.ai/), official, 2026) \[VERIFIED\].
      - **Open-Source Local Suites:** [bunnyUFO-lab/pixel-studio-comfyui-workflows](https://github.com/bunnyUFO-lab/pixel-studio-comfyui-workflows) (MIT, Nov 2026) and [gfargo/pixelkiln](https://github.com/gfargo/pixelkiln) (MIT, v0.150.0, Dec 2026, manifest-driven pipeline with direct Godot SpriteFrames and TileSet export) are the strongest open-source local equivalents to hosted sprite studios \[VERIFIED\].

## **2.3 Structural Limits of Pure 2D Diffusion for Non-Chibi Isometric Sprites**

Pure 2D diffusion and flow-matching models decode through continuous 8x or 16x VAEs rather than a discrete pixel lattice. Across primary benchmarks and devlogs, four failure modes consistently break pure-2D animated sprites \[VERIFIED\]:

  

1.  **Mixels & Non-Uniform Floating-Point Grids:** Logical pixel sizes drift within a single image (e.g., 15 to 21 px cells inside an 887x887 output) with anti-aliased alpha fringes (alpha 1 to 254) and painterly sub-cell shading ([rhinoc/xprite-pixelate](https://github.com/rhinoc/xprite-pixelate), community, Dec 2026; [KennethJAllen/proper-pixel-art](https://github.com/KennethJAllen/proper-pixel-art), community, Oct 2026).
2.  **Isometric Projection & Foot-Anchor Drift:** Game-ready isometric sprites require strict **2:1 dimetric projection (\~26.57 degrees)** and pixel-locked foot anchors; even a 1-pixel frame offset causes visible jitter against 3D Godot terrain ([RocketBrush Isometric Sprite Sheet Guide](https://rocketbrush.com/blog/isometric-sprite-sheet), secondary-industry, 2026-11-04). Pure 2D generators have no camera matrix.
3.  **Proportion Warp & "Spinning Lamp" Lighting Across 4/8 Directions:** Non-chibi characters have elongated limbs, subtle foreshortening, and asymmetric gear (creel, landing net, rod). Across multi-angle rotations, 2D models alter limb lengths, mirror asymmetric accessories, and rotate highlights with the character rather than keeping world lighting fixed ([RocketBrush](https://rocketbrush.com/blog/isometric-sprite-sheet), 2026-11-04) \[VERIFIED\].
4.  **Small-Sprite Video Smearing:** When animating sprites through 2D video models (LTX-2.5 or MiniMax H3), bunnyUFO-lab/pixel-studio-comfyui-workflows measured first-frame accuracy dropping from **98.7% at 8x upscale** to **75% at 4x**, while still leaving stray color splats around moving feet ([bunnyUFO-lab/pixel-studio-comfyui-workflows](https://github.com/bunnyUFO-lab/pixel-studio-comfyui-workflows), Nov 2026) \[VERIFIED\].

  

# **3. Character Animation & Temporal Consistency Pipelines**

Animating a **non-chibi** character (2.8 to 3.5 heads tall) across 4 or 8 isometric directions for a cozy tenkara fishing game tests the hardest weaknesses of generative AI: subtle wrist/forearm casting arcs, natural wading posture, and locked pixel silhouettes that react cleanly to 3D Godot lighting.

## **3.1 Pure 2D ComfyUI Animation (Grids, ControlNet & Local I2V)**

  - **Single-Pass Sprite-Sheet Grids (2x2 / 4x2):** Prompting Qwen-Image 2.1, FLUX.2-klein-4B, or SDXL to paint a flat-backdrop grid ([Comfy Hub: Sprite Sheet Generator](https://comfy.org/hub/workflows/sprite-sheet-generator-fe5600667e2c/), official/community, 2026; [Comfy Hub: Single Image to Animated Sprite Sheet](https://comfy.org/hub/workflows/single-image-to-animated-sprite-sheet-5cef286d4c51/), 2026) fits in 12 GB VRAM \[VERIFIED\]. However, non-chibi faces, limb lengths, and foot anchor positions drift cell-to-cell, and separate action sheets rarely match camera pitch \[MY ESTIMATE\].
  - **ControlNet (OpenPose / Depth) + Reference / Edit Chaining:** Open-source pipelines like [Tidwell32/comfyui-sprite-generator](https://github.com/Tidwell32/comfyui-sprite-generator/blob/main/README.md) (community, 2026) chain Qwen-Image-Edit to transfer pose skeletons onto a character reference, then run SDXL + Pixel\_Art\_SDXL LoRA + pixelateX8VAEForSDXL\_v10 to output 64px sprites \[VERIFIED\]. While feasible on 12 GB VRAM via sequential offloading, independent per-frame denoising induces **pixel "boiling" (temporal flicker)** on clothing folds and silhouettes ([ai-cinema-method](https://github.com/ismael-joffroy-chandoutis/ai-cinema-method/blob/main/research/methods/blender-comfyui-realtime.md), community, 2024-2026) \[VERIFIED\], and standard OpenPose skeletons do not encode thin held props like a tenkara rod \[MY ESTIMATE\].
  - **Local Image-to-Video (I2V) Models Downsampled to Pixel Art:**
      
      - **Wan 2.1 / Wan 2.2 (Apache 2.0):** Wan 2.1 1.3B (8-12 GB VRAM; [Spheron Guide](https://www.spheron.network/blog/deploy-wan-2-1-ai-video-generation-gpu-setup/), secondary-industry, 2026-03-18) and Wan 2.2-TI2V-5B (\~8 GB with native ComfyUI offload; [Contabo Guide](https://contabo.com/blog/wan-2-2-video-generation-with-comfyui-a-gpu-vps-setup-guide/), secondary-industry, 2026-10-23) fit theoretically \[VERIFIED\]. In practice, Windows RX 6700 XT (gfx1031) users report Open runtime library for device gfx1031 not found, KSampler Advanced crashes, and access violations on Wan 2.2 in ComfyUI ([r/comfyui RX 6700 XT report](https://www.reddit.com/r/comfyui/comments/1t6lovk/video_creation_with_amd_gpu_wan_22_and_ltx_23/), community, 2026-05-07) \[VERIFIED\].
      - **LTX-Video / LTX-2.3 / LTX-2.5 (LTX Community License):** LTX-2.5 (Aug 11, 2026) supports multi-keyframe conditioning, and distilled FP8 variants fit in 12 GB VRAM ([Lightricks/LTX-2](https://github.com/Lightricks/LTX-2), official, 2026; [LTX Official Specs](https://ltx.io/llm-info), official, 2026-10-15) \[VERIFIED\], but Windows RX 6700 XT stability remains fragile ([r/comfyui](https://www.reddit.com/r/comfyui/comments/1t6lovk/video_creation_with_amd_gpu_wan_22_and_ltx_23/), 2026-05-07) \[VERIFIED\].
      - **FramePack / FramePack-F1 (Apache 2.0):** Runs a 13B model in 6 GB VRAM ([lllyasviel/FramePack](https://github.com/lllyasviel/framepack), academic/official, NeurIPS 2025) \[VERIFIED\], **but** explicitly requires NVIDIA RTX 30XX/40XX/50XX (CUDA 12.6) and its own prompting guide notes it strongly prefers large dynamic motion over subtle actions like casting \[VERIFIED\].
      - **AnimateDiff Evolved (SD 1.5):** Most stable temporal diffusion option on RX 6700 XT Windows (6-10 GB VRAM; [Kosinkadink/ComfyUI-AnimateDiff-Evolved](https://github.com/Kosinkadink/ComfyUI-AnimateDiff-Evolved), community) \[VERIFIED\] / \[MY ESTIMATE\], though SD 1.5 anatomy lags modern models.
      - **Core I2V Dealbreaker:** Video models subtly drift camera zoom/pan, violate orthographic projection, melt 1-2 px rods/lines, and produce zero true 3D normal maps for Godot HD-2D lighting \[MY ESTIMATE\].

## **3.2 Blender 3D-to-2D Orthographic Pixel-Art Pipeline (Recommended Winner)**

Motion Twin's *Dead Cells* proved that rendering low-poly rigged 3D characters to \~50px sprites with paired **diffuse + normal map** passes yields fluid animation and dynamic 2D lighting with a fraction of the hand-drawn workload ([Game Developer Deep Dive](https://www.gamedeveloper.com/production/art-design-deep-dive-using-a-3d-pipeline-for-2d-animation-in-i-dead-cells-i-), secondary-industry, 2018-01-24) \[VERIFIED\].

  - **Non-Chibi Rigging Without Modeling From Scratch (****MPFB2** **+ Mixamo + Rigify):** [MPFB2](https://static.makehumancommunity.org/mpfb/docs/characters/rig.html) (MakeHuman Plugin for Blender, official docs, updated 2026-04-18) generates customizable non-chibi human meshes natively inside Blender with 1-click **Rigify**, **GameEngine**, or **Mixamo** rigs, plus a 1-click reduced doll FBX exporter for Mixamo motion-capture retargeting ([Mixamo in MPFB Docs](https://static.makehumancommunity.org/mpfb/docs/rigging_posing/mixamo.html), official) \[VERIFIED\]. Critically, all MPFB2 core assets (base mesh, targets, skins, bundled MHCLO clothes, rigs, and poses) are **CC0 1.0 Universal** ([mpfb2/LICENSE.ASSETS.md](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.ASSETS.md), official) \[VERIFIED\]. Use Mixamo for walk/idle/wade locomotion and keyframe subtle tenkara casts with Rigify IK \[MY ESTIMATE\].
  - **Local AI 3D Mesh Generators (Static Props Only):** [TwelveNights/TripoSG-rocm](https://github.com/TwelveNights/TripoSG-rocm) (community, 2026) strips CUDA-only diso/torch\_cluster dependencies and runs natively on AMD ROCm PyTorch on Windows (16-19s per mesh on RX 7800 XT) \[VERIFIED\]. By contrast, Hunyuan3D 2.1 requires 29 GB VRAM for textured meshes and excludes EU/UK/South Korea in its license ([MetaCreations Review](https://metacreations.com/3d/hunyuan3d-review/), secondary-industry, 2026-12-02), and [microsoft/TRELLIS.2](https://github.com/microsoft/trellis.2) (MIT) officially requires Linux + NVIDIA CUDA + 24 GB VRAM \[VERIFIED\]. Because AI-generated meshes have dense, unrigged topology, use **MPFB2** for animated characters and reserve **TripoSG-rocm** for static 3D background props (boulders, wicker creels, lanterns) \[MY ESTIMATE\].
  - **Headless Isometric Rendering (****bpy****) on Windows 11 + RX 6700 XT:**
      
      - Launch blender --background rig\_template.blend --factory-startup --python render\_isometric.py -- --angles 8 (always placing -b and the .blend file before --python, and script flags after --) ([Blender Stack Exchange](https://blender.stackexchange.com/questions/294066/headless-blender-on-cloud-not-using-blend-settings), community; [iRender Headless EEVEE Guide](https://irendering.net/eevee-next-headless-dilemma-cloud-render-farm-guide/), secondary-industry, 2026-10-29) \[VERIFIED\].
      - **Windows 11 Desktop Session Confirmed** **\[VERIFIED\]****:** EEVEE and Workbench --background rendering **DO work locally on Windows 11** when invoked from a local terminal or agent inside an active interactive desktop session (only display-less Windows Services / Session 0 / SSH sessions fail, because Blender's EGL headless backend is Linux-only; [iRender EEVEE CLI Guide](https://irendering.net/eevee-next-headless-dilemma-cloud-render-farm-guide/), 2026-10-29). Guard against Blender engine-ID churn: Blender 4.2-4.x uses BLENDER\_EEVEE\_NEXT, whereas Blender 5.x reverted to BLENDER\_EEVEE \[VERIFIED\].
      - **Pixel-Crisp Camera & Shader Setup** **\[VERIFIED\]****:** Set camera.data.type = 'ORTHO', Rotation X = 60° for 2:1 dimetric pixel isometric (or 54.736° for true isometric), Z = 45°, Film -\> Transparent, Film -\> Filter Size = 0.01 (disables anti-aliasing), Color Management -\> Standard (never AgX/Filmic on data passes), and route EEVEE Principled BSDF -\> Shader to RGB -\> Color Ramp (Constant) for quantized cel-shading ([ArtStation Blender Isometric Pixel Sprite Tutorial](https://www.artstation.com/jsabbott/blog/YQaAw/tutorial-creating-2d-pixel-art-style-isometric-sprites-from-a-3d-model-in-blender), community, 2025-09-24). Ready-made scripts/add-ons include [ManasMakde/SpriteSheetMaker](https://github.com/ManasMakde/SpriteSheetMaker/), [Maghwyn/blender\_directional\_spritesheets](https://github.com/Maghwyn/blender_directional_spritesheets) (MIT), and [chinjieh/blender-isometric-renderer](https://github.com/chinjieh/blender-isometric-renderer) \[VERIFIED\].

## **3.3 Hybrid Blender-to-ComfyUI Repainting, Godot** **Skeleton2D** **& Pixel Composer**

  - **Hybrid Blender -\> ComfyUI AI Repainting:** Rendering 3D depth/pose/albedo frames in Blender and repainting each frame via ComfyUI ControlNet + IP-Adapter ([ai-cinema-method](https://github.com/ismael-joffroy-chandoutis/ai-cinema-method/blob/main/research/methods/blender-comfyui-realtime.md)) works on 12 GB RX 6700 XT for concepting and dialogue portraits \[VERIFIED\], **but** running per-frame AI repainting on gameplay animations reintroduces pixel boiling and desynchronizes pixels from Blender's 3D normal maps \[MY ESTIMATE\]. Instead, use ComfyUI upstream to paint **UV textures** applied directly to the 3D Blender mesh once, so every rendered frame stays 100% temporally locked \[MY ESTIMATE\].
  - **Godot** **Skeleton2D** **/ Cutout Rigging:** Native Bone2D + Polygon2D rigs ([Godot 2D Skeletons Docs](https://docs.godotengine.org/en/stable/tutorials/animation/2d_skeletons.html), official) require rendering into a low-res SubViewport to prevent rotated mixels, and **4-way/8-way isometric non-chibi humans require 3 to 5 separate 2D rigs** with per-direction Z-order swaps, eliminating most time savings \[VERIFIED\] / \[MY ESTIMATE\].
  - **Pixel Composer (v1.22, Sep 28, 2026, $15 USD):** [Pixel Composer](https://makham.itch.io/pixel-composer) (official, [v1.22 Release Notes](https://makham.itch.io/pixel-composer/devlog/1680231/122-full-release-note), [Smear Docs](https://docs.pixel-composer.com/nodes/_index/smear.html)) offers Armature IK, Clean Edge rotation, Smear (with depth pass), Trail, and 3D object import \[VERIFIED\]. It excels as a non-destructive VFX and post-processing companion to Blender (adding cast smear frames, splashes, and water ripples) \[MY ESTIMATE\].

## **3.4 Animation Pipeline Comparison Matrix**

|  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: |
| \*\*Pipeline\*\* | \*\*RX 6700 XT (12 GB Win)\*\* | \*\*4/8-Way Isometric Locomotion & Wading\*\* | \*\*Tenkara Cast & Subtle Motion\*\* | \*\*HD-2D Normal Maps & Temporal Lock\*\* |
| \*\*Pure 2D ComfyUI (Grids / ControlNet)\*\* | Moderate-High (comfyui-rocm) | Poor (angle & proportion drift) | Very Poor (thin rod breaks) | Poor (flicker; no 3D normals) |
| \*\*Local I2V (Wan / LTX / FramePack / AnimateDiff)\*\* | Low-Moderate (gfx1031 crashes; FramePack CUDA-only) | Poor (camera zoom/pan drift) | Very Poor (rod melts) | Poor (heavy cleanup needed) |
| \*\*Blender 3D-to-2D (\*\*\*\*bpy\*\* \*\*+ MPFB2)\*\* | \*\*Excellent\*\* (Native GPU; zero ROCm friction) | \*\*Excellent\*\* (exact 45°/90° camera math) | \*\*Excellent\*\* (Rigify IK + exported hand socket) | \*\*Excellent\*\* (native albedo + normal AOVs; zero flicker) |
| \*\*Hybrid Blender -\\\> ComfyUI Per-Frame Repaint\*\* | Moderate (comfyui-rocm SDXL/SD1.5) | Fair (locked pose, boiling texture) | Poor-Fair (rod smears) | Fair (desyncs from 3D normals) |
| \*\*Godot\*\* \*\*Skeleton2D\*\* \*\*/ Pixel Composer\*\* | Excellent (Native CPU/GPU) | Fair (needs 3-5 separate directional rigs) | Good (smooth FK/IK + smear nodes) | Fair (flat normals unless beveled) |

-----

# **4. Automated Deterministic Post-Processing & True Pixel-Art Cleanup**

Whether frames originate from ComfyUI (fish, portraits, UI icons, textures) or headless Blender 3D renders, a deterministic post-processing pipeline converts raw images into crisp, 1:1 grid-aligned, halo-free Godot assets.

## **4.1 Grid Recovery & "Mixel" Elimination Tools (Late 2026)**

|  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: |
| \*\*Tool / Repo\*\* | \*\*Core Algorithm\*\* | \*\*Best Use Case\*\* | \*\*Windows / AMD RX 6700 XT Compatibility\*\* | \*\*License & Status\*\* |
| \[\*\*KohakuBlueleaf/PixelOE\*\*\](https://github.com/KohakuBlueleaf/PixelOE) (v1.0.0 PyPI / 1.0.1 main, Oct 2026) | Contrast-aware outline expansion + CIELAB luminance downsampling + deterministic k-means | Pixelizing \*\*high-res 3D Blender renders\*\* or illustrations into readable sprites | \*\*Works on AMD Windows\*\*, but \*\*do NOT use\*\* \*\*"auto"\*\* on CPU tensors (tries MSVC CPU compiler); explicitly set get\\\_context("d3d12") or "vulkan" via slangpy (runs via host staging) \\\[VERIFIED\\\] | Apache-2.0 \\\[VERIFIED\\\] |
| \[\*\*lovelaced/pixfix\*\*\](https://github.com/lovelaced/pixfix) (v0.2.0, Jul 21, 2026) | Edge-alignment fractional pitch/phase search + --coarsen + OKLab AA removal | Fast, deterministic CLI cleanup of \*\*AI-generated sprites & sheets\*\* | \*\*Excellent:\*\* Ships prebuilt Windows x64 portable CLI (pixfix-windows-x86\\\_64.zip) and .msi installer on \[GitHub Releases\](https://github.com/lovelaced/pixfix/releases) \\\[VERIFIED\\\] | MIT \\\[VERIFIED\\\] |
| \[\*\*KennethJAllen/proper-pixel-art\*\*\](https://github.com/KennethJAllen/proper-pixel-art) (v2.0.0, Oct 2026) | Canny edges + probabilistic Hough lines + gradient projection + shared-mesh video lock | Recovering drifting AI sprites and \*\*multi-frame GIFs/MP4s\*\* on one locked grid | \*\*Safe:\*\* Pure CPU CV (OpenCV, NumPy, Pillow, SciPy); zero GPU/ROCm deps (ComfyUI-ProperPixelArt wrapper available) \\\[VERIFIED\\\] | MIT (PyAV wheels bundle GPL FFmpeg) \\\[VERIFIED\\\] |
| \[\*\*rhinoc/xprite-pixelate\*\*\](https://github.com/rhinoc/xprite-pixelate) (v0.1.3, Dec 2026) | Automated native-grid recovery (WASM/Node) | Benchmarking/recovering exact AI grid dimensions (83.6% exact recovery vs 72.2% for proper-pixel-art on 1,746-case benchmark) | Pure WASM/Node; platform-independent \\\[VERIFIED\\\] | MIT \\\[VERIFIED\\\] |
| \[\*\*Hugo-Dz/spritefusion-pixel-snapper\*\*\](https://github.com/Hugo-Dz/spritefusion-pixel-snapper) (3.6k stars) | Rust CLI grid snapping + strict hex palette lock | Lightweight batch CLI snapping (--pixel-size N --palette) | Pure Rust CLI; zero GPU deps (note: Xprite benchmark measured 91% alpha fringe if alpha isn't binarized after) \\\[VERIFIED\\\] | MIT \\\[VERIFIED\\\] |
| \[\*\*brunocpf/spritekiln\*\*\](https://github.com/brunocpf/spritekiln) (Nov 2026) | 41 ComfyUI nodes (SK Pixel Perfect, SK Stabilize Sprite Frames, SK Sprite Normal Map) | Reference design for ComfyUI sprite nodes (foot stabilization, mask+key BG removal) | \*\*High Risk on 12 GB Win AMD:\*\* Built/tested only on macOS Apple M5 Pro (48 GB); install.sh is macOS/Linux bash (brew); default workflows target 24-48 GB \\\[VERIFIED\\\] | GPL-3.0 \\\[VERIFIED\\\] |

## **4.2 Palette Quantization, Cozy Color Lock & Dithering**

  - **Use OKLab / CIELAB Instead of sRGB** **\[VERIFIED\]****:** Perceptual color spaces preserve warm cozy hues and prevent muddy skin/cloth midtones. pixfix runs k-means, Lospec palette snapping (--lospec \<slug\> caches 3,000+ Lospec palettes locally), and AA cleanup natively in **OKLab** \[VERIFIED\]. High-throughput Rust libraries [Ivordir/quantette](https://github.com/Ivordir/quantette) (MIT/Apache-2.0) and [imazen/zenquant](https://github.com/imazen/zenquant) (AGPL-3.0, supports build\_palette\_rgba(\&frames) for animation-locked palettes) also operate in OKLab \[VERIFIED\]. For Aseprite CLI batch locking: aseprite -b sprite.png --palette cozy.gpl --dithering-algorithm none --color-mode indexed --save-as out.png \[VERIFIED\].
  - **Dithering Rules for HD-2D Sprites** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:**
      
      - **Animated characters & UI:** Use **no dithering** so 48-64 px silhouettes stay crisp in 3D camera motion \[MY ESTIMATE\].
      - **Large animated props needing gradients:** Use **ordered Bayer (2x2 or 4x4)** (--dithering-algorithm ordered --dithering-matrix bayer4x4), because fixed spatial thresholds prevent frame-to-frame shimmer \[VERIFIED\].
      - **Static surfaces only:** Use Floyd-Steinberg error diffusion only on still tiles/textures, never on moving sprites where error propagation causes boiling shimmer \[VERIFIED\].

## **4.3 Background Removal, Alpha-Bleed Defringing & Foot-Anchor Stabilization**

  - **Clean Alpha Extraction** **\[VERIFIED\]****:** For non-RGBA AI models, combine a **BiRefNet** (MIT) foreground mask with an OKLab backdrop color key (pixfix --remove-bg --bg-tolerance 0.05 --chroma-key \<HEX\>) to punch out enclosed gaps between arms and torso, then **binarize alpha strictly to** **0** **or** **255** after grid snapping (briaai/RMBG-2.0 is non-commercial free only; avoid for commercial builds).
  - **Mandatory RGB Alpha Bleeding for 3D HD-2D** **\[VERIFIED\]****:** Even with filter\_nearest, 3D sub-pixel sampling and MSAA in Godot can bleed (0, 0, 0) black RGB from adjacent alpha == 0 pixels into sprite edges. Run [EgoMoose/alpha-bleed](https://github.com/EgoMoose/alpha-bleed) (Rust CLI: alpha\_bleed in.png out.png) or [urraka/alpha-bleeding](https://github.com/urraka/alpha-bleeding) to dilate opaque edge RGB into neighboring transparent pixels without altering alpha \[VERIFIED\].
  - **Foot-Baseline Anchor Stabilization** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:** Never center animation frames by bounding-box centroid (extending an arm shifts the angler backward). Anchor every frame to the character's bottom-center foot contact coordinate (the approach used in SpriteKiln's SK Stabilize Sprite Frames) and pad all frames of an animation to one uniform canvas \[VERIFIED\].

## **4.4 Normal Map & Roughness Map Generation for HD-2D Lighting**

  - **Blender Camera-Space Normal & Roughness AOVs (Gold Standard for 3D-to-2D)** **\[VERIFIED\]****:** Blender's built-in Normal pass exports **world-space** normals, which break on billboarded 2D sprites in Godot. Instead, inside your Blender material shader, compute Geometry -\> Normal -\> Vector Transform (World to Camera) -\> Vector Math (Multiply 0.5, Add 0.5), output to a **Shader AOV**, and export via Compositor File Output using **Color Management:** **Standard** **(or Raw/Non-Color)** so AgX/Filmic tone mapping does not distort normal vectors \[VERIFIED\]. Export a matching Roughness AOV with identical nearest/center sampling so every albedo pixel has a 1:1 normal and roughness texel \[MY ESTIMATE\].
  - **2D/AI Sprite Normal Maps (****Laigter** **CLI & OpenGL Convention)** **\[VERIFIED\]****:** Godot 4 expects **OpenGL tangent-space normals (****X+ right, Y+ up, Z+ out****)**. [Laigter](https://github.com/azagaya/laigter) (GPL-3.0 source on GitHub; prebuilt [itch.io binaries](https://azagaya.itch.io/laigter) became $4.99+ on Aug 24, 2026) supports full headless CLI (laigter --no-gui -d in.png -r preset.lp -n -c -o -p) and **requires Invert Y enabled** for Godot per [Laigter Docs](https://github.com/azagaya/laigter-docs/blob/master/docs/source/HowTo/normal-map-generation.rst) \[VERIFIED\]. For pure-2D roughness, map each color index in your locked Lospec palette to a material roughness value in Python (e.g., cloth = 0.90, wood = 0.75, wet waders = 0.40, fish scales = 0.20) \[MY ESTIMATE\].

## **4.5 Sprite-Sheet Packing & Godot** **.tres** **Export**

  - **Aseprite CLI (Gold Standard)** **\[VERIFIED\]****:** Per [aseprite/docs/cli.md](https://github.com/aseprite/docs/blob/main/cli.md), run headless packing with --batch --sheet out.png --data out.json --format json-array --sheet-type packed --shape-padding 1 --extrude (the --extrude flag duplicates 1 px around every sprite cell to prevent 3D atlas UV bleeding). Pair with [viniciusgerevini/godot-aseprite-wizard](https://github.com/viniciusgerevini/godot-aseprite-wizard) (MIT, v8.0+, Oct 2026) for automatic Godot SpriteFrames import \[VERIFIED\].
  - **Zero-Cost Python/Pillow Alternative** **\[MY ESTIMATE\]****:** Pack identical uniform-grid UV layouts for \_albedo.png, \_normal.png, and \_roughness.png (with 1-2 px extruded borders) in Pillow, and emit Godot .tres (\[gd\_resource type="SpriteFrames" format=3\]) directly or via headless Godot GDScript (ResourceSaver.save()).

# **5. Agentic Orchestration Framework (Qwen4 + ComfyUI + Blender + Godot)**

Because your local **Qwen4** setup already handles automatic VRAM unloading and reloading when invoking ComfyUI, the engineering focus shifts entirely to **deterministic tool contracts, crash-isolated batch execution, and closed-loop multimodal visual QA**. Released December 4, 2026, [QwenLM/Qwen4](https://github.com/QwenLM/Qwen4) (Qwen/Qwen4-35B-A3B, official) natively combines a 1,000,000-token context window with text + vision capabilities explicitly trained for long-horizon agentic tool calling, 3D modeling, and game development \[VERIFIED\].

## **5.1 Programmatic ComfyUI Orchestration**

  - **Native REST + WebSocket Contract** **\[VERIFIED\]****:** Per [ComfyUI Server Routes](https://docs.comfy.org/development/comfyui-server/comms_routes) and [API Examples](https://docs.comfy.org/development/comfyui-server/api-examples) (official, 2026), always use **Method 2 (WebSocket +** **/history/{prompt\_id}** **+** **/view****)** rather than blind polling:

<!-- end list -->

1.  POST /upload/image to stage reference/ControlNet inputs.
2.  POST /prompt with an API-format workflow JSON and unique client\_id.
3.  Listen on WS /ws?clientId=\<id\> until type == "executing" and data\["node"\] is None for your prompt\_id.
4.  Fetch output paths from GET /history/{prompt\_id} and download bytes via GET /view, or inspect live installed node schemas via GET /object\_info before running.

<!-- end list -->

  - **ComfyUI MCP & Python SDK Options (Late 2026)** **\[VERIFIED\]****:**
      
      - [**artokun/comfyui-mcp**](https://github.com/artokun/comfyui-mcp) **(MIT, 981 stars, v0.52.206 Dec 2026):** Most mature local-first ComfyUI MCP server. Exposes 38 tools (workflow creation, validation, PNG metadata extraction, SHA-256 lockfiles, get\_image(action="view") for VLM inspection, and get\_image(action="analyze\_color") for deterministic palette stats) plus one-command Hermes setup (npx -y comfyui-mcp setup hermes). **Critical local-LLM & Windows rules:** Use --compact (COMFYUI\_MCP\_TOOL\_MODE=compact, collapsing 38 tools into 3 meta-tools), run **Node.js** **\>=22.14** **or** **24+** (Node 23 is unsupported), stick to local stdio (never --tunnel or unauthenticated --http --host 0.0.0.0), and **never call** **restart\_comfyui(action="stop")** **on Windows** because action="start" is explicitly refused on Windows \[VERIFIED\].
      - [**Comfy-Org/comfy-python-sdk**](https://github.com/Comfy-Org/comfy-python-sdk) **(****v0.6.0****, Dec 2026, MIT) +** [**comfy-api-proxy**](https://github.com/Comfy-Org/comfy-api-proxy)**:** Official API v2 Python SDK with blake3 asset deduplication and wf.set\_input(); requires running comfy-api-proxy locally (127.0.0.1:8189) to bridge to /prompt.
      - [**deimos-deimos/comfy\_api\_simplified**](https://github.com/deimos-deimos/comfy_api_simplified)**:** Lets Python scripts address ComfyUI nodes by **human-readable node title** rather than brittle numeric node IDs.

## **5.2 Programmatic Blender & Godot Orchestration**

  - **Blender: Interactive MCP for Look-Dev, Subprocess CLI for Production** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:**
      
      - [ahujasid/mcp-for-blender](https://github.com/ahujasid/mcp-for-blender) (GPL-3.0, 37.8k stars, Dec 2026) provides live bpy execution, BLENDER\_MCP\_SAFE\_MODE=1 validation, and multi-angle/animation-strip visual verification, but requires an open Blender GUI \[VERIFIED\]. [scenario-labs/blender-plugin](https://github.com/scenario-labs/blender-plugin) (GPL-3.0, Blender 5.0+, Nov 2026) supports native headless entry (blender --background scene.blend --command scenario\_blender) \[VERIFIED\].
      - **Best practice** **\[MY ESTIMATE\]****:** Use interactive MCP only while tuning a rig or shader. For batch 4-way/8-way isometric sprite rendering, have Qwen4 invoke blender --background rig.blend --python render\_isometric.py -- --manifest asset\_manifest.json as a clean subprocess so every render is deterministic, crash-isolated, and repeatable.
  - **Godot 4.7 Headless CLI & MCP Ingestion** **\[VERIFIED\]****:**
      
      - **Critical Godot 4 Pixel-Art Import Rule:** Godot 4 does **not** store Nearest texture filtering inside .import files ([Godot Importing Images Docs](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html), official Godot 4.7). Set project-wide \[rendering\] -\> textures/canvas\_textures/default\_texture\_filter=0 in project.godot, and configure \[importer\_defaults\] (or per-sheet .import files) with compress/mode=0 (Lossless), mipmaps/generate=false, process/fix\_alpha\_border=true, and detect\_3d/compress\_to=0 (prevents Godot from silently VRAM-compressing pixel art when attached to 3D nodes) \[VERIFIED\].
      - **Headless Import Command:** Run godot --headless --path \<project\_dir\> --import to import modified PNGs and assign UIDs, followed by godot --headless --path \<project\_dir\> --script res://tools/build\_spriteframes.gd -- --manifest res://manifest.json to emit verified .tres SpriteFrames via ResourceSaver.save() ([Godot Command Line Tutorial](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html), official Godot 4.7) \[VERIFIED\].
      - **Godot MCP Comparison:** [shin2344234/godot-mcp](https://github.com/shin2344234/godot-mcp/releases) (**pin to** **\>=0.1.2**, requires Godot \>=4.7 and Node \>=22) is the strongest fit for headless asset pipelines because it falls back to one-shot godot --headless when the editor is closed, supports native SpriteFrames cutting and import.get/import.set, and offers GODOT\_MCP\_MODE=compact (\~2.2k tokens; keep --allow-eval disabled) \[VERIFIED\]. By contrast, [hi-godot/godot-ai](https://github.com/hi-godot/godot-ai) (MIT, v4.5.2 Dec 2026) and [NPGameDev/godot-mcp-server](https://github.com/NPGameDev/godot-mcp-server) require an open Godot editor \[VERIFIED\].

## **5.3 Structured Asset Manifest & Two-Gate Closed-Loop Visual QA**

Recent 2025-2026 VLM graphics research converges on three rules for reliable agentic visual loops \[VERIFIED\]:

1.  **Staged Generator-Verifier Decomposition (SEIG,** [**arXiv:2606.02580v1**](https://arxiv.org/html/2606.02580v1)**, Cornell, Jun 2026):** Monolithic write-render-revise loops degrade because coupled errors obscure fixes. Isolate stages (*Silhouette/Pose -\> Palette/Material -\> Multi-Direction Alignment*), return a structured discrepancy checklist, and enforce a hard retry cap (2 to 5 rounds).
2.  **Multi-View Verifier Scaling (BlenderGym,** [**arXiv:2504.01786v1**](https://arxiv.org/html/2504.01786v1)**, Stanford, CVPR 2025):** Visual verification precision, not tool calling, is the primary bottleneck; comparing reference renders against candidates across all viewpoints beats blind regeneration.
3.  **Evidence-Guided Revision Memory (LightHarness,** [**arXiv:2611.24565v1**](https://arxiv.org/html/2611.24565v1)**, Nov 2026):** Persist structured revision history across attempts so the VLM stops repeating failed parameter tweaks.

Because vision-language models patchify inputs and cannot reliably count single-pixel alpha leaks or 2-RGB-unit palette errors, split your framework's QA into **two sequential gates** driven by a single asset\_manifest.json \[MY ESTIMATE\]:

  - **Gate 1 (Deterministic Python/Rust Assertions, Zero LLM Tokens):** Run pixfix / PixelOE / alpha-bleed, then assert via Pillow/NumPy: (a) exact cols \* cell\_w by rows \* cell\_h dimensions, (b) zero semi-transparent pixels (0 \< alpha \< 255), (c) zero out-of-palette RGB values against palette\_hex, (d) foot-anchor bottom-Y drift \<= 1 px across frames, and (e) no blank or duplicate frames (SSIM check). Auto-repair deterministic failures before waking Qwen4 \[MY ESTIMATE\].
  - **Gate 2 (Qwen4 Multimodal Semantic QA):** Render a **4x to 8x nearest-neighbor upscaled contact sheet** with burnt-in cell IDs (\[R0C0\] cast\_SE\_00), a 1 px high-contrast grid, and the canonical reference frame pinned top-left (nearest upscaling prevents ViT patch downsampling from blurring 1 px details). Prompt Qwen4 to return a strict JSON verdict per frame\_id (anatomical\_error, direction\_mismatch, prop\_drift, pose\_discontinuity, action: pass | re\_render\_blender | regen\_comfy\_seed). Loop only failed frames up to max\_retries = 3, then quarantine unresolved frames to needs\_human\_review \[MY ESTIMATE\].

-----

# **6. Godot 4.7 HD-2D Implementation & Cozy Tenkara Visual Architecture**

## **6.1 Crisp Non-Chibi Pixel Art on 3D Backgrounds (****Sprite3D** **&** **AnimatedSprite3D****)**

  - **Core** **SpriteBase3D** **Settings** **\[VERIFIED\]****:** Per [SpriteBase3D Docs (Godot 4.7)](https://docs.godotengine.org/en/stable/classes/class_spritebase3d.html) and [Standard Material 3D Docs](https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html), configure:
      
      - texture\_filter = TEXTURE\_FILTER\_NEAREST (eliminates linear edge bleeding).
      - alpha\_cut = ALPHA\_CUT\_DISCARD (Alpha Scissor, threshold 0.5): puts pixel sprites in the opaque pipeline so they **cast real 3D shadows**, appear in screen-space water reflections, and never suffer transparency sorting pops behind reeds or translucent water planes (unlike ALPHA\_CUT\_DISABLED, which cannot cast shadows).
      - shaded = true so 3D DirectionalLight3D sunlight, campfire OmniLight3Ds, and GI bounce illuminate the angler.
      - billboard = BILLBOARD\_FIXED\_Y (stays upright while facing the camera) or BILLBOARD\_DISABLED angled directly toward a fixed isometric camera to avoid vertical foreshortening \[VERIFIED\] / \[MY ESTIMATE\].
      - pixel\_size = 0.03125 (for 32 px/m texel density, making a 56 px non-chibi angler stand 1.75 m tall in 3D space) \[MY ESTIMATE\].
  - **Avoiding Sub-Pixel Shimmer** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:** For an *Octopath Traveler*-style HD-2D look, render the 3D world at **native display resolution (1080p/1440p)** rather than a 320x180 viewport, keeping Nearest filtering on sprites while letting 3D water, lighting, and tilt-shift DoF run at full HD (low-res texel-snapped SubViewport cameras only work cleanly with orthographic projection and break on camera rotation; [Godot Forums](https://godotforums.org/d/36180-subpixel-snapping-in-a-3d-pixel-art-game), community, 2023; [r/godot](https://www.reddit.com/r/godot/comments/1kqr5xc/how_to_reduce_jitter_in_slowly_moving_pixel_art/), community, 2025-05-20).

## **6.2 Normal-Mapped 2D Sprites in 3D & Accurate Shadow Casting**

  - **Confirmed Godot 4.7 Engine Constraint (****godot-proposals\#3979** **Resolved)** **\[VERIFIED\]****:** Despite a November 2026 issue closure on [godotengine/godot-proposals\#3979](https://github.com/godotengine/godot-proposals/issues/3979), Wave 2 verification confirmed that PR godot\#57830 was closed unmerged and @AThousandShips archived the proposal and removed it from the 4.x milestone. Official Godot 4.7 [Sprite3D Docs](https://docs.godotengine.org/en/4.7/classes/class_sprite3d.html) confirm **no built-in** **normal\_texture** **property exists**, and [CanvasTexture Docs](https://docs.godotengine.org/en/latest/classes/class_canvastexture.html) explicitly warn that CanvasTexture **cannot be used in 3D**.
  - **Recommended Godot 4.7 Solution** **\[VERIFIED\]****:** Use a MeshInstance3D (QuadMesh) or Sprite3D.material\_override with a custom ShaderMaterial (shader\_type spatial) sampling paired diffuse and normal\_map spritesheets (filter\_nearest) using h\_frames, v\_frames, and frame uniforms animated by AnimationPlayer ([Godot Forum \#79106](https://forum.godotengine.org/t/3d-sprites-normal-mapping/79106), community, 2024-08-23; [Godot Shaders: Sprite3D Normal Maps + Billboard](https://godotshaders.com/shader/sprite3d-normal-maps-billboard/), community, 2025-12-31).
      
      - Assign tangent-space OpenGL normals to **NORMAL\_MAP = texture(normal\_map, frame\_uv).rgb;** (never directly to NORMAL), set **ALPHA = col.a; ALPHA\_SCISSOR\_THRESHOLD = 0.5;** for shadows, multiply **ALBEDO \*= COLOR.rgb;** if using modulate, and invert norm.r = 1.0 - norm.r whenever flipping horizontally (flip\_h) ([Spatial Shaders Docs](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html), official Godot 4.7) \[VERIFIED\] / \[MY ESTIMATE\].
  - **Shadows Without Paper-Thin Grazing Artifacts** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:** Set cast\_shadow = SHADOW\_CASTING\_SETTING\_DOUBLE\_SIDED on the sprite ([GeometryInstance3D Docs](https://docs.godotengine.org/en/stable/classes/class_geometryinstance3d.html), official), pair with a soft ground-contact Decal ([HD2D-template-meowa](https://github.com/Meowa-AI/HD2D-template-meowa), community), or attach an invisible low-poly capsule set to SHADOW\_CASTING\_SETTING\_SHADOWS\_ONLY if your game has a full day/night sun arc. Note: avoid multi-camera billboard shadow setups, which Godot's SpriteBase3D docs flag as having undefined shadow orientation \[VERIFIED\].

## **6.3 HD-2D Camera, Tilt-Shift DoF & Cozy River Water Shader**

  - **Narrow-FOV Perspective Camera (****22° to 28° FOV****, pitched down** **25° to 35°****)** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:** Pulling a narrow telephoto perspective camera back preserves isometric clarity while giving real 3D diorama parallax and smooth depth-of-field falloff ([r/godot 2.5D camera](https://www.reddit.com/r/godot/comments/1w6hp43/how_to_make_a_25d_platformer_fighter/), community, 2026-09-03).
  - **Tilt-Shift DoF (****CameraAttributesPractical****)** **\[VERIFIED\]****:** Assign a CameraAttributesPractical resource to your Camera3D with dof\_blur\_far\_enabled = true and dof\_blur\_near\_enabled = true bracketing the angler/stream focal plane, keeping dof\_blur\_amount modest (\~0.06-0.12) for performance. Requires **Forward+ or Mobile** (unsupported in Compatibility or with transparent\_bg = true; [CameraAttributesPractical Docs](https://docs.godotengine.org/en/stable/classes/class_cameraattributespractical.html), official Godot 4.7).
  - **Forward+ Cozy River Water Shader** **\[VERIFIED\]****:** Read hint\_depth\_texture and hint\_screen\_texture on a smoothly subdivided river mesh to drive Beer's Law shallow-to-deep color absorption, world-space projected riverbed caustics, directional scrolling flow normal maps, and automatic white foam collars around submerged boulders and the angler's wading boots ([Absorption Based Stylized Water](https://godotshaders.com/shader/absorption-based-stylized-water/), community, updated Nov 6, 2026; [r/godot Stylized Water Devlog](https://www.reddit.com/r/godot/comments/1vvixhn/free_stylized_water_in_godot_4_shoreline_foam_and/), community, Aug 22, 2026).

## **6.4 Modular Procedural Tenkara Visual Architecture (Rod, Fixed Line, Fly & Ripples)**

Keeping the tenkara rod and fixed line **out** of the character sprite sheets slashes sprite canvas bloat by \>80% and unlocks responsive physics feedback \[MY ESTIMATE\]:

1.  **Hand Socket (****Marker3D****):** Export per-frame hand-bone pixel coordinates from Blender into JSON (or keyframe a child Marker3D in AnimationPlayer) so the rod butt tracks the angler's hand cleanly \[MY ESTIMATE\].
2.  **Flexible Tenkara Rod (****ImmediateMesh** **Cubic Bezier):** Render an 8 to 12 segment tapered 3D ribbon/cylinder along a cubic Bezier from hand\_socket to rod\_tip ([Using ImmediateMesh Docs](https://docs.godotengine.org/en/stable/tutorials/3d/procedural_geometry/immediatemesh.html), official). Deflect the control points dynamically with cast whip acceleration and hooked-trout tension so you always have exact world-space rod\_tip coordinates \[MY ESTIMATE\].
3.  **Fixed Tenkara Line (****lillian** **to** **kebari** **Fly):** Use a 12 to 16 point GDScript Verlet chain (see [sanyabeast/verlet\_rope\_4\_gd](https://github.com/sanyabeast/verlet_rope_4_gd), community, Nov 2025; or C\# [Tshmofen/verlet-rope-4](https://github.com/Tshmofen/verlet-rope-4), v2.3.1, Nov 2026) pinned at rod\_tip and fly\_pos with high stiffness for classic high-sticking tight-line drift and a sinusoidal cast-loop impulse on forward flick, rendered as a 1-2 px camera-facing ribbon \[VERIFIED\] / \[MY ESTIMATE\].
4.  **Interactive Water Ripples (Shader Uniform Array):** Maintain an 8 to 16 slot GDScript ring buffer of world-space contact points (vec4(world\_x, world\_z, age, strength)) passed into the river fragment shader whenever the *kebari* fly lands, twitches (*sasoi*), or a trout rises ([Moonjump Forum: Godot 4 Interactive Water Ripple System](https://moonjump.com/forum/game-dev/wrote-a-godot-4-interactive-water-ripple-system-world-space-contact-points-to-shader-array-surprisingly-clean-582a92), community, Feb 10, 2026) \[VERIFIED\]. Evaluating expanding rings in the fragment shader avoids low-poly mesh faceting and avoids the multi-camera billboard shadow bug triggered by SubViewport wave cameras \[VERIFIED\] / \[MY ESTIMATE\].

# **7. Non-Chibi HD-2D Proportions, Texel Density, Cozy Palette & MVP Animation Scope**

## **7.1 Non-Chibi Sprite Proportions & Pixel Dimensions**

Empirical native-scale measurements from [Blake Crosley's Pixel-Art Character Study](https://blakecrosley.com/blog/pixel-art-characters-on-iphone) (secondary-industry, Oct 3, 2026) and [Epic Games' Interview on Octopath Traveler II](https://www.unrealengine.com/developer-interviews/octopath-traveler-ii-builds-a-bigger-bolder-world-in-its-stunning-hd-2d-style) (official/industry, Aug 22, 2023) clarify how HD-2D proportions scale (\[VERIFIED\]):

|  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: |
| \*\*Proportion Band\*\* | \*\*Reference Benchmarks (Native Scale)\*\* | \*\*Figure / Cell Size\*\* | \*\*Head Ratio\*\* | \*\*Visual Characteristics\*\* |
| \*\*Chibi (1.5 to 1.8 heads)\*\* | \*Pokemon Emerald\* (14x21 in 16x32), \*FFVI\* Terra (15x24 in 16x24) | 16 to 24 px tall | \\\~54% to 67% head | 1x2 px eyes, no mouth; max face readability \\\[VERIFIED\\\] |
| \*\*Classic HD-2D (2.1 to 2.6 heads)\*\* | \*Octopath Traveler\* Ophilia (18x32, \\\~2.4 heads), \*Stardew Valley\* (14x27), LPC (32x48 in 48x64) | 27 to 48 px tall | \\\~38% to 48% head | 2x2 eyes with highlight; \*Octopath II\* shrank head ratio further for richer action \\\[VERIFIED\\\] |
| \*\*Non-Chibi / Natural (2.8 to 4.0 heads)\*\* | \*Hyper Light Drifter\* (12x28, 3.5 heads); taller indie sprites (48-64 px tall in 64x64 to 128x128) | 48 to 64 px tall | \\\~25% to 36% head | Natural limb articulation, readable waders, vest pockets, straw hat, and creel \\\[VERIFIED\\\] / \\\[MY ESTIMATE\\\] |

  - **Recommended Target for Your Angler** **\[MY ESTIMATE\]****:** **52 to 60 px figure height** (\~2.8 to 3.3 heads tall, 16 to 18 px head) inside a **64x64** **locomotion cell** (since the tenkara rod is rendered procedurally in Godot, you do not even need oversized 128x96 cells for casting\!).

## **7.2 Uniform Texel Density (Pixels Per Unit) in HD-2D**

Every 2D sprite and every 3D terrain surface must share **one uniform world-space texel density (****px/m****)** with Nearest filtering and no mipmaps so pixels look identical in physical size across characters and 3D terrain ([Makko AI Blog](https://blog.makko.ai/pixels-per-unit-explained/), secondary-industry, Nov 5, 2026; [RebusFarm Texel Density Guide](https://rebusfarm.net/blog/texel-density-basics-every-artist-should-know), secondary-industry, Oct 9, 2025) \[VERIFIED\].

  - **Worked Formula & Setup** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:** World Height (m) = Sprite Height (px) / PPU (px/m). Locking your project to **32 px/m (****PPU = 32****, Godot** **Sprite3D.pixel\_size = 0.03125****)** makes a **56 px** angler stand **1.75 m** tall; every 1 m x 1 m 3D riverbed tile or wooden bridge plank uses a 32x32 px texture (or a 128x128 px texture tiled across 4 m x 4 m). In Blender, enforce uniform texel density and snap UV vertices to the pixel grid (Shift+S -\> Snap to Pixel) ([r/godot 3D pixel-art texturing](https://www.reddit.com/r/godot/comments/1caws8s/assistance_regarding_3d_pixel_art_texturing/), community) \[VERIFIED\].

## **7.3 Cozy Mountain-Stream Palette & Minimum Viable Tenkara Animation Budget**

  - **Cozy Palette Principles** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:** Follow [Slynyrd's HSB Hue-Shifted Ramp Method](https://www.slynyrd.com/blog/2018/1/10/pixelblog-1-color-palettes) (secondary-industry, Jan 16, 2018) and [Lospec Nature Palettes](https://lospec.com/palette-list/tag/nature): shift shadows **9° to 20° cooler** (blue/violet) and highlights **warmer** (yellow/gold), peak saturation in midtones, pull saturation down at high brightness, replace pure \#000000 outlines with dark cool-shifted colored outlines (\~40-50% value), and keep 3D river foliage slightly lower-contrast so the angler (warm tan straw hat, ochre vest, or rust neckerchief) pops cleanly against sparkling water reflections.
  - **Tenkara Authenticity & MVP Frame Budget** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:** Traditional tenkara uses a **fixed line with no reel**: instead of cranking a reel, the angler raises the rod tip, steps back, and **hand-lines** the trout into a wooden *tamo* net. Grounded in Pedro Medeiros (Saint11) frame budgets ([Simple Walk Cycle](https://www.patreon.com/saint11/posts/simple-walk-14234033); [Pixel Art Tutorials](https://saint11.art/blog/pixel-art-tutorials/)), a clean MVP requires only **\~42 to 50 unique frames** (starting with 4 directions = 3 drawn + 1 mirrored; or trivially 8 directions if rendered from Blender\!):

|  |  |  |  |
| :-: | :-: | :-: | :-: |
| \*\*Animation State\*\* | \*\*MVP Frames\*\* | \*\*FPS\*\* | \*\*Tenkara Implementation Shortcut\*\* |
| \*\*Idle (Standing)\*\* | 4 frames x 3 dirs | 2-4 | 1 px shoulder/breath settle + occasional blink \\\[MY ESTIMATE\\\] |
| \*\*Walk (Bank)\*\* | 6 frames x 3 dirs | 8-10 | Classic 6-frame bounce stride; mirror left/right \\\[MY ESTIMATE\\\] |
| \*\*Wade (Stream)\*\* | 0 extra body frames | 6-8 | Reuse slower Walk clipped at knee/thigh by 3D water plane + animated ripple collar \\\[MY ESTIMATE\\\] |
| \*\*Cast Windup (Backcast)\*\* | 3-4 frames | 10-12 | Anticipation pose -\\\> rod raised cleanly to 12 o'clock stop \\\[MY ESTIMATE\\\] |
| \*\*Cast Release (Forward)\*\* | 3-4 frames | 12 | Crisp forearm flick; procedural Godot Bezier rod + Verlet line handles arc \\\[MY ESTIMATE\\\] |
| \*\*Drift / Presentation\*\* | 2-4 frames (loop) | 3-4 | High-stick hold + subtle \*sasoi\* wrist pulse \\\[MY ESTIMATE\\\] |
| \*\*Hookset\*\* | 2-3 frames | 12 | Snappy upward lift into bent-rod tension pose \\\[MY ESTIMATE\\\] |
| \*\*Play / Hand-Line Retrieve\*\* | 4-6 frames (loop) | 8 | Rod angled back under bend; off-hand pulling fixed line hand-over-hand \\\[MY ESTIMATE\\\] |
| \*\*Land / Catch Celebration\*\* | 4-6 frames | 6-8 | Scoop with \*tamo\* net or hold up trout/iwana/yamame \\\[MY ESTIMATE\\\] |

-----

# **8. Commercial Readiness, AI Asset Licensing & Platform Disclosure Rules**

*(Note: This section summarizes public platform policies, open-source licenses, and U.S. Copyright Office guidance for informational planning; consult an intellectual property attorney before a commercial launch.)*

## **8.1 Platform Disclosure Policies (Steam & itch.io, Dec 2026)**

  - **Steam (Valve)** **\[VERIFIED\]****:** Per [Steamworks Content Survey Documentation](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) (official, live Dec 2026; updated Jan 16, 2026 per [StraySpark Studio](https://www.strayspark.studio/blog/steam-ai-disclosure-rules-2026-indie-developer-guide), secondary-industry, Mar 24, 2026), any **Pre-Generated AI content** shipped in the build or marketing must be disclosed on your Steam store page, and you warrant it is non-infringing. Crucially, Valve's official docs include an **efficiency tool exemption**: AI coding assistants, agent/MCP automation, and private concept-art references that never ship in the build do **not** require disclosure \[VERIFIED\]. Valve has not published an exact pixel-overpaint threshold \[UNCONFIRMED\].
  - **itch.io** **\[VERIFIED\]****:** Mandatory AI Disclosure form since Nov 2024 ([PC Gamer](https://www.pcgamer.com/software/platforms/indie-distribution-platform-itch-io-now-requires-asset-creators-to-disclose-the-use-of-generative-ai-in-their-work/), journalism, Nov 20, 2024) and expanded Nov 2-3, 2026 with search filters ([BlendedBoris](https://blendedboris.com/our-blog/tpost/itch-io-ai-policy), secondary-industry, Nov 9, 2026; admin leafo on [itch.io](https://itch.io/profile/leafo), official, Dec 3, 2026). Generative AI assets must be tagged **even if modified afterwards**, whereas traditional procedural algorithms (Blender Geometry Nodes, Godot water shaders, procedural lines) do **not** require disclosure \[VERIFIED\].
  - **Strategic Advantage of Blender 3D-to-2D** **\[VERIFIED\]** **/** **\[MY ESTIMATE\]****:** If your shipped character sprites are rendered from human-posed **CC0 MPFB2** rigs in Blender and your AI agent (Qwen4) only assists with scripting, workflow automation, and private concept art, you can ship a **zero-generative-AI-asset build** that requires no AI store disclosure on Steam or itch.io and enjoys full copyright protection\!

## **8.2 U.S. Copyright Office Guidance (Part 2 Report, 2025-2026)**

Per [U.S. Copyright Office: Copyright and Artificial Intelligence, Part 2: Copyrightability](https://www.copyright.gov/ai/Copyright-and-Artificial-Intelligence-Part-2-Copyrightability-Report.pdf) (official federal report, Jan 29, 2025) and [USCO NewsNet 1060](https://www.copyright.gov/newsnet/2025/1060.html) \[VERIFIED\]:

  - Purely prompt-generated AI outputs lack human authorship and are **not copyrightable** (must be disclaimed in copyright registrations).
  - **Blender 3D-to-2D renders** created by human modeling, posing, and lighting are **fully copyrightable** as human-authored visual art.
  - Hybrid assets protect only the perceptible human-authored input, creative selection/arrangement, and substantial hand-drawn modifications (archive dated .blend and .aseprite WIP files to document authorship) \[VERIFIED\].

## **8.3 Commercial License Matrix (Models, Rigs & Tools)**

|  |  |  |  |
| :-: | :-: | :-: | :-: |
| \*\*Asset / Tool\*\* | \*\*License & Primary Source\*\* | \*\*Commercial Game Shipping?\*\* | \*\*Key Legal Caveats\*\* |
| \*\*Qwen-Image 2.1 / 2.1-Turbo\*\* | Qwen Research License (\[GitHub LICENSE\](https://github.com/QwenLM/Qwen-Image-2.1/blob/main/LICENSE)) | \*\*NO\*\* (without paid license) | Explicitly \*"FOR NON-COMMERCIAL PURPOSES ONLY"\*; fine for personal prototyping, swap before commercial launch \\\[VERIFIED\\\] |
| \*\*Qwen-Image / Edit-2511 (20B)\*\* | Apache 2.0 (\[HF Model Card\](https://huggingface.co/Qwen/Qwen-Image-Edit-2511)) | \*\*YES\*\* | Permissive commercial use of weights & outputs \\\[VERIFIED\\\] |
| \*\*FLUX.2 \\\[klein\\\] 4B +\*\* \*\*fal\*\* \*\*Sprite LoRA\*\* | Apache 2.0 (\[BFL LICENSE.md\](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B/blob/main/LICENSE.md), \[fal LoRA\](https://huggingface.co/fal/flux-2-klein-4b-spritesheet-lora)) | \*\*YES\*\* | End-to-end Apache 2.0; explicitly permits commercial game sprites \\\[VERIFIED\\\] |
| \*\*Z-Image-Turbo +\*\* \*\*tarn59\*\* \*\*Pixel LoRA\*\* | Apache 2.0 (\[Z-Image-Turbo\](https://huggingface.co/Tongyi-MAI/Z-Image-Turbo), \[tarn59 LoRA\](https://huggingface.co/tarn59/pixel\_art\_style\_lora\_z\_image\_turbo)) | \*\*YES\*\* | End-to-end Apache 2.0 \\\[VERIFIED\\\] |
| \*\*FLUX.1 \\\[dev\\\] / FLUX.2 \\\[klein\\\] 9B\*\* | FLUX Non-Commercial License (\[FLUX.1-dev LICENSE\](https://github.com/black-forest-labs/flux/blob/main/model\_licenses/LICENSE-FLUX1-dev)) | \*\*NO / Risky\*\* | Restricts running the model in commercial production without a BFL license \\\[VERIFIED\\\] |
| \*\*SDXL 1.0\*\* | CreativeML Open RAIL++-M (\[HF LICENSE\](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0/resolve/main/LICENSE.md?download=true)) | \*\*YES\*\* | Royalty-free commercial use subject to ethical use terms \\\[VERIFIED\\\] |
| \*\*Blender & GPL-3.0 Tools\*\* (PixelOE Apache-2.0, pixfix/ProperPixelArt MIT, Laigter/SpriteKiln GPL-3.0) | GNU GPL v3 / MIT / Apache 2.0 (\[GNU GPL FAQ\](https://www.gnu.org/licenses/gpl-faq.html)) | \*\*YES\*\* | GPL applies to tool source code only, \*\*never\*\* to exported game artwork/sprites; just do not bundle GPL binaries inside your game \\\[VERIFIED\\\] |
| \*\*MPFB2 (MakeHuman for Blender)\*\* | Core assets: \*\*CC0 1.0 Universal\*\*; code: GPLv3 (\[mpfb2/LICENSE.ASSETS.md\](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.ASSETS.md), \[MPFB Closed-Source FAQ\](https://static.makehumancommunity.org/mpfb/faq/use\_in\_closed\_source.html)) | \*\*YES\*\* | 100% free for closed-source commercial games without attribution; \*\*audit third-party community clothes\*\* (some are CC-BY) \\\[VERIFIED\\\] |
| \*\*Mixamo (Adobe)\*\* | Adobe Mixamo Terms (\[Adobe Help Center\](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html)) | \*\*YES\*\* | Free & royalty-free for commercial games; cannot redistribute raw files as asset packs or train ML models \\\[VERIFIED\\\] |
| \*\*Aseprite / Pixelorama / LibreSprite\*\* | EULA ($19.99) / MIT / GPLv2 (\[Aseprite EULA\](https://github.com/aseprite/aseprite/blob/main/EULA.txt), \[Pixelorama LICENSE\](https://github.com/Orama-Interactive/Pixelorama/blob/master/LICENSE)) | \*\*YES\*\* | Full commercial rights to exported art \\\[VERIFIED\\\] |

-----

# **9. Wave 2 Multi-Angle Red-Team Critique, Conflict Resolutions & Known Unknowns**

## **9.1 Adversarial Red-Team Findings & Wave 1 Conflict Resolutions**

1.  **Conflict Resolved: Godot 4.7** **Sprite3D** **Normal Maps (****godot-proposals\#3979****)** **\[VERIFIED\]****:** Wave 1 surfaced an apparent contradiction on whether godot-proposals\#3979 had been implemented in Godot 4.7. Wave 2 inspected the primary GitHub issue and official Godot 4.7 class references directly: PR \#57830 was closed unmerged, the proposal was archived and stripped from the 4.x milestone, and CanvasTexture remains explicitly unsupported in 3D. **Action:** Build your HD-2D character renderer on a QuadMesh (or Sprite3D.material\_override) with a spatial ShaderMaterial sampling paired albedo + normal sheets.
2.  **Trap Caught:** **brunocpf/spritekiln** **Hardware & Platform Mismatch** **\[VERIFIED\]****:** Although SpriteKiln looks compelling on paper (41 ComfyUI nodes), Wave 2 inspection proved it was developed and tested **exclusively on macOS Apple M5 Pro (48 GB unified memory)**, uses macOS/Linux bash (brew), and defaults to 24-48 GB workflows. **Action:** Do not install its full stack on 12 GB Windows AMD; borrow its design ideas (foot-anchor stabilization, mask+key BG removal) via lightweight Windows-native CLI tools (pixfix, ProperPixelArt, alpha-bleed).
3.  **Trap Caught:** **PixelOE** **v1.0.1** **"auto"** **Backend on Windows AMD** **\[VERIFIED\]****:** In "auto" mode, CPU tensors attempt to compile Slang C++ kernels via **MSVC** on Windows rather than selecting D3D12/Vulkan. **Action:** Always explicitly initialize get\_context("d3d12") (or "vulkan") in Python, and note PyPI's stable release is 1.0.0 (1.0.1 is on main / --pre).
4.  **Trap Caught: Blender Headless EEVEE Nuance & Engine-ID Churn** **\[VERIFIED\]****:** Blender's manual warns headless EEVEE fails on Windows, which almost caused us to rule out EEVEE unnecessarily. Wave 2 confirmed it **works fine locally on Windows 11 inside an active interactive desktop session** (failing only in display-less Services/SSH). Also check Blender version for BLENDER\_EEVEE\_NEXT (4.2-4.x) vs. BLENDER\_EEVEE (5.x).
5.  **Security & Windows Traps in MCP Servers** **\[VERIFIED\]****:**

<!-- end list -->

  - artokun/comfyui-mcp: Requires Node \>=22.14 or 24+ (NO Node 23), refuses restart\_comfyui(action="start") on Windows, and exposes destructive tools (list\_local\_models remove, arbitrary file reads in get\_workflow strip). Run strictly in local stdio + --compact mode.
  - shin2344234/godot-mcp: Early-stage (v0.1.2); v0.1.0 had path-traversal and Windows CRLF edit bugs. Pin \>=0.1.2, require Godot \>=4.7, keep --allow-eval off, and use GODOT\_MCP\_MODE=compact.

## **9.2 Known Unknowns & Local Smoke Tests to Run First**

  - \[UNCONFIRMED\] **AMD RX 6700 XT SlangPy Benchmark for PixelOE:** Neither PixelOE nor SlangPy publishes official Radeon Windows benchmarks; run a 1-image smoke test comparing d3d12, vulkan, and torch timing on your RX 6700 XT.
  - \[UNCONFIRMED\] **Blender 5.x** **--gpu-backend vulkan** **Stability on RX 6700 XT** **--background****:** Run a 1-frame CLI test comparing --gpu-backend opengl vs. --gpu-backend vulkan before batching 8-way animations.
  - \[UNCONFIRMED\] **Qwen-Image 2.1 Pixel-Art LoRA Maturity:** No benchmarked sprite-sheet LoRA for Qwen-Image-2.1 was verified as of Dec 2026; check Hugging Face again if you ever need pure-2D 2.1 sprite sheets for personal experiments.
  - \[UNCONFIRMED\] **Steam Exact Overpaint Threshold:** Valve has not defined a numeric pixel-overpaint cutoff for when AI-originated art stops requiring disclosure; assume any shipped pixel derived from a generative model requires disclosure.

-----

# **10. Source-Credibility Table, Evidence Families & Claim-by-Claim Bibliography**

## **10.1 Evidence-Family Grouping**

To prevent echo-chamber inflation, overlapping sources were grouped into single evidence families:

  - **Family A (Qwen-Image 2.1 Official Spec):** Qwen Blog + Qwen/Qwen-Image-2.1 HF Card + Comfy.org Qwen-Image 2.1 Docs + GitHub LICENSE (1 primary vendor family).
  - **Family B (AMD RDNA2 Windows ROCm Status):** AMD HIP SDK 7.2.0 Docs + ComfyUI ROCm Blog + patientx/ComfyUI-Zluda Issue \#435 + patientx-cfz/comfyui-rocm (2 independent families: official AMD docs + community TheRock fork maintainers).
  - **Family C (Godot 4.7** **Sprite3D** **& HD-2D Rendering):** Godot 4.7 Official Docs (SpriteBase3D, Sprite3D, CanvasTexture, Spatial Shaders, CameraAttributesPractical, GeometryInstance3D) + godot-proposals\#3979 + Godot Forum \#79106 (1 official engine family + independent community confirmation).
  - **Family D (Platform AI Policies & Copyright):** Steamworks Content Survey + itch.io admin leafo/PC Gamer/BlendedBoris + U.S. Copyright Office Part 2 Report (3 independent primary institutional families).

## **10.2 Master Source-Credibility Table & Bibliography (30+ Verified Primary Sources)**

|  |  |  |  |  |  |
| :-: | :-: | :-: | :-: | :-: | :-: |
| \*\*\\\#\*\* | \*\*Source & Link\*\* | \*\*Type\*\* | \*\*Date / Version\*\* | \*\*Credibility\*\* | \*\*Claims Supported\*\* |
| 1 | \[Qwen/Qwen-Image-2.1 (Hugging Face)\](https://huggingface.co/Qwen/Qwen-Image-2.1) & \[LICENSE\](https://github.com/QwenLM/Qwen-Image-2.1/blob/main/LICENSE) | Official | 2026-09-20 | High | 7B DiT + Qwen3-VL 8B, native 2K RGBA, Non-Commercial Research License |
| 2 | \[Comfy.org Qwen-Image 2.1 Docs\](https://comfy.org/qwen-image-2.1/) | Official | Sep 2026 | High | 16 ref inputs, KV cache cpu/int8, turnaround latent workflow |
| 3 | \[Qwen/Qwen-Image-Edit-2511\](https://huggingface.co/Qwen/Qwen-Image-Edit-2511) | Official | 2025-12-23 | High | 20B Apache 2.0 edit/viewpoint model |
| 4 | \[black-forest-labs/FLUX.2-klein-4B\](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B) & \[fal Sprite LoRA\](https://huggingface.co/fal/flux-2-klein-4b-spritesheet-lora) | Official / Industry | Jan-Apr 2026 | High | Apache 2.0 4B T2I/edit + Apache 2.0 2x2 isometric sprite LoRA |
| 5 | \[Tongyi-MAI/Z-Image-Turbo\](https://huggingface.co/Tongyi-MAI/Z-Image-Turbo) & \[tarn59 Pixel LoRA\](https://huggingface.co/tarn59/pixel\_art\_style\_lora\_z\_image\_turbo) | Official / Community | Nov 2025 | High | Apache 2.0 6B 8-step S3-DiT + Apache 2.0 pixel-art LoRA |
| 6 | \[QwenLM/Qwen4\](https://github.com/QwenLM/Qwen4) | Official | 2026-12-04 | High | 1M context, multimodal text+vision, game/3D agent training |
| 7 | \[AMD HIP SDK Windows 7.2.0 Requirements\](https://rocm.docs.amd.com/projects/install-on-windows/en/latest/reference/system-requirements.html) | Official | 2026-07-31 | High | RX 6700 XT (gfx1031) unsupported by official Windows HIP SDK |
| 8 | \[patientx/ComfyUI-Zluda\](https://github.com/patientx/ComfyUI-Zluda) & \[patientx-cfz/comfyui-rocm\](https://github.com/patientx-cfz/comfyui-rocm) | Community | Dec 2026 | High (Primary Maintainer) | DirectML removal, ZLUDA EOL, TheRock gfx103X ROCm path on Windows |
| 9 | \[bunnyUFO-lab/pixel-studio-comfyui-workflows\](https://github.com/bunnyUFO-lab/pixel-studio-comfyui-workflows) | Community | Nov 2026 | Medium-High | Edit-2511 blind-test wins, 8x vs 4x video sprite accuracy drop |
| 10 | \[gfargo/pixelkiln\](https://github.com/gfargo/pixelkiln) | Community | v0.150.0, Dec 2026 | Medium-High | Manifest-driven pipeline + Godot SpriteFrames/TileSet export |
| 11 | \[KohakuBlueleaf/PixelOE\](https://github.com/KohakuBlueleaf/PixelOE) & \[PyPI pixeloe\](https://pypi.org/project/pixeloe/) | Official / Community | v1.0.0 / 1.0.1, Oct 2026 | High | Apache-2.0 SlangPy backend, "auto" MSVC trap on Windows |
| 12 | \[lovelaced/pixfix\](https://github.com/lovelaced/pixfix) & \[Releases\](https://github.com/lovelaced/pixfix/releases) | Community | v0.2.0, Jul 2026 | High | MIT Rust CLI, prebuilt Windows .zip/.msi, OKLab + --lospec |
| 13 | \[KennethJAllen/proper-pixel-art\](https://github.com/KennethJAllen/proper-pixel-art) | Community | v2.0.0, Oct 2026 | High | MIT CPU CV shared-mesh video grid recovery |
| 14 | \[rhinoc/xprite-pixelate\](https://github.com/rhinoc/xprite-pixelate) | Community | v0.1.3, Dec 2026 | Medium-High | 1,746-case AI pixel grid-recovery benchmark |
| 15 | \[brunocpf/spritekiln\](https://github.com/brunocpf/spritekiln) | Community | Nov 2026 | Medium (macOS-only) | 41 ComfyUI sprite nodes; macOS 48 GB MPS caveat audited |
| 16 | \[EgoMoose/alpha-bleed\](https://github.com/EgoMoose/alpha-bleed) | Community | Active | High | Rust CLI RGB alpha bleeding to eliminate 3D sprite dark halos |
| 17 | \[azagaya/laigter\](https://github.com/azagaya/laigter) & \[Laigter Docs\](https://github.com/azagaya/laigter-docs/blob/master/docs/source/HowTo/normal-map-generation.rst) | Official | Aug 2026 | High | Headless CLI normal/specular generation; Invert Y for Godot |
| 18 | \[Aseprite CLI Docs\](https://github.com/aseprite/docs/blob/main/cli.md) & \[godot-aseprite-wizard\](https://github.com/viniciusgerevini/godot-aseprite-wizard) | Official / Community | Oct 2026 | High | \\--extrude sheet packing and automated Godot SpriteFrames import |
| 19 | \[MPFB2 Docs\](https://static.makehumancommunity.org/mpfb/docs/rigging\_posing/mixamo.html), \[LICENSE.ASSETS.md\](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.ASSETS.md) & \[Closed-Source FAQ\](https://static.makehumancommunity.org/mpfb/faq/use\_in\_closed\_source.html) | Official | Apr-Dec 2026 | High | CC0 1.0 core human meshes/rigs/clothes; Mixamo/Rigify integration |
| 20 | \[Dead Cells 3D-to-2D Pipeline (Game Developer)\](https://www.gamedeveloper.com/production/art-design-deep-dive-using-a-3d-pipeline-for-2d-animation-in-i-dead-cells-i-) | Secondary-Industry | 2018-01-24 | High | Proven 3D-to-pixel albedo + normal map production workflow |
| 21 | \[iRender Headless EEVEE CLI Guide\](https://irendering.net/eevee-next-headless-dilemma-cloud-render-farm-guide/) | Secondary-Industry | 2026-10-29 | High | Windows desktop-session EEVEE support vs Linux-only EGL; engine IDs |
| 22 | \[Pixel Composer v1.22\](https://makham.itch.io/pixel-composer/devlog/1680231/122-full-release-note) & \[Smear Docs\](https://docs.pixel-composer.com/nodes/\_index/smear.html) | Official | 2026-09-28 | High | Pixel-art smear, trail, clean-edge rotation, 3D import |
| 23 | \[ComfyUI Server Routes\](https://docs.comfy.org/development/comfyui-server/comms\_routes) & \[Comfy-Org Python SDK\](https://github.com/Comfy-Org/comfy-python-sdk) | Official | Dec 2026 | High | REST/WS execution contract and official API v2 SDK + proxy |
| 24 | \[artokun/comfyui-mcp\](https://github.com/artokun/comfyui-mcp) | Community | v0.52.206, Dec 2026 | High | Local MCP --compact mode, Node 22.14+/24+, Windows restart caveat |
| 25 | \[shin2344234/godot-mcp\](https://github.com/shin2344234/godot-mcp/releases) | Community | v0.1.2, Oct 2026 | Medium-High | Headless Godot 4.7+ MCP fallback, SpriteFrames, v0.1.0 security fixes |
| 26 | \[SEIG (arXiv:2606.02580v1)\](https://arxiv.org/html/2606.02580v1), \[BlenderGym (arXiv:2504.01786v1)\](https://arxiv.org/html/2504.01786v1), \[LightHarness (arXiv:2611.24565v1)\](https://arxiv.org/html/2611.24565v1) | Academic | 2025-2026 | High | Staged VLM verifier loops, multi-view scaling, revision memory |
| 27 | \[Godot 4.7 Docs: SpriteBase3D\](https://docs.godotengine.org/en/stable/classes/class\_spritebase3d.html), \[Sprite3D\](https://docs.godotengine.org/en/4.7/classes/class\_sprite3d.html), \[CanvasTexture\](https://docs.godotengine.org/en/latest/classes/class\_canvastexture.html), \[Spatial Shaders\](https://docs.godotengine.org/en/stable/tutorials/shaders/shader\_reference/spatial\_shader.html) | Official | Godot 4.7 | High | ALPHA\\\_CUT\\\_DISCARD, NORMAL\\\_MAP, no 3D CanvasTexture, billboard shadow caveat |
| 28 | \[godotengine/godot-proposals\\\#3979\](https://github.com/godotengine/godot-proposals/issues/3979) | Official Repo | Nov 2026 | High | Confirmed Sprite3D normal-map property archived unmerged |
| 29 | \[Absorption Based Stylized Water\](https://godotshaders.com/shader/absorption-based-stylized-water/) & \[Moonjump Ripple System\](https://moonjump.com/forum/game-dev/wrote-a-godot-4-interactive-water-ripple-system-world-space-contact-points-to-shader-array-surprisingly-clean-582a92) | Community | Feb-Nov 2026 | Medium-High | Forward+ depth-buffer river water + shader-array ripple rings |
| 30 | \[Steamworks Content Survey\](https://partner.steamgames.com/doc/gettingstarted/contentsurvey), \[USCO Part 2 Report\](https://www.copyright.gov/ai/Copyright-and-Artificial-Intelligence-Part-2-Copyrightability-Report.pdf) & \[BlendedBoris itch.io Analysis\](https://blendedboris.com/our-blog/tpost/itch-io-ai-policy) | Official / Secondary | 2025-2026 | High | Steam efficiency exemption, itch.io Nov 2026 policy, USCO copyrightability |
| 31 | \[Blake Crosley Pixel Proportions\](https://blakecrosley.com/blog/pixel-art-characters-on-iphone) & \[Slynyrd Color Palettes\](https://www.slynyrd.com/blog/2018/1/10/pixelblog-1-color-palettes) | Secondary-Industry | 2018-2026 | High | Native HD-2D sprite ratios, HSB hue-shifted cozy palettes |

1.    