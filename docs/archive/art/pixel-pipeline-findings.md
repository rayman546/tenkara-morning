# Pixel-art pipeline findings (adopted 2026-12-12)
Source: Topher's Drive dossier "Local LLM + ComfyUI to HD-2D Pixel Art Pipeline - Deep Research (2026-12-12)" (Google Drive, owner Topher). Four findings Topher approved for the project. The dossier's ComfyUI/Windows sections are stale (we run Omarchy Linux, ROCm) and its "32 px/m" is stale: `ENVIRONMENT.md` fixes the world at **64 px per metre**.

## 1. One master palette (Claude builds, everyone obeys)
- Problem: `tools/sheet-chop` and `pixelify` quantize each asset to its own 24-32 colours, so props, tiles and sprites drift apart.
- Rule: a single locked `data/palette_master.gpl` (48-64 colours, 4-step hue-shifted ramps: cool-tinted shadow -> mid -> warm base -> golden highlight, taken from the approved sprite sheets). Map every asset to it by nearest colour in **Oklab**, lightness weight 1.2-1.5, **no dithering**.
- **BUILT 2026-12-12: `data/palette_master.gpl` (68 colours: +4 neutral stone/slate greys 2026-12-12, uncommitted).** 48 = k-means (Oklab) of Cast n Chill's morning/dusk/autumn Steam screenshots (warm amber/rust, cool blue-purple shadows, cream); 16 = hand-ramped muted greens and waters (grass x6, pine x4, water x4, sage, mist) because the extraction has no real greens. Lospec AAP-64 was the fallback (too neon). Cast n Chill colours are statistical samples, not copied art; reference screenshots are NOT in the repo.
- Owner: Claude (tools/ and the Colab pixel-ify scripts). Crew job later: extend `tools/sprite_check.py` with a mixel/palette-membership check.

## 2. Texel density: 64 px per metre on every 3D surface
- Texture size follows the real size of the object: atlas side ~ sqrt(surface area in m2) x 64, rounded to a power of two. A 1-2 m prop fits 128-256 px; a building needs 1024 px or more. Never use one fixed size for everything.
- Owner: Claude for generated assets (pixelify takes the target size). Crew: reject any imported model whose texel density is far from 64 px/m (data check).

## 3. Licensing (DECIDED LATER, flag only)
- Per the dossier: `nerijs/pixel-art-xl` has an active commercial-fee dispute; Qwen-Image-2.1 / Turbo carry the non-commercial Qwen Research License; briaai/RMBG-2.0 and FLUX.2-klein-9B are non-commercial. Apache-2.0 alternatives named: FLUX.2-klein-4B + Limbicnation/pixel-art-lora, Qwen-Image-2512 / Edit-2511, MIT-licensed BiRefNet, and the deterministic PixelOE pixelizer (no model).
- We use SDXL + the nerijs LoRA only for pixel-look tile tests; TRELLIS licence not yet verified. Topher will decide when a commercial release becomes likely. Until then: keep a list of every generated asset's source model in its manifest so a swap is possible.

## 4. Godot import traps (crew checks these in the import job)
| Setting | Value | Why |
|---|---|---|
| `compress/mode` | 0 (Lossless) | keeps exact palette colours and 1 px outlines |
| `detect_3d/compress_to` | 0 (Disabled), also in Project Settings > Import Defaults > Texture2D | Godot silently flips any texture used on a 3D mesh to VRAM-compressed + mipmaps on reimport |
| `mipmaps/generate` | false | crisp nearest-neighbour pixels |
| `process/fix_alpha_border` | true | stops dark halos on cut-out sprites |
| Sprite3D `texture_filter` | NEAREST | |
| Sprite3D `pixel_size` | 1/64 | one density with the world (the dossier says 1/32: stale) |
| Sprite3D `alpha_cut` | DISCARD (0.5) | avoids Forward+ sorting bugs; allows cast shadows |
| headless import | `godot --headless --path . --import` | generates .import sidecars after assets land |
Also: export lossless PNG (never JPEG) and keep outlines baked into the sprite, not a shader.
