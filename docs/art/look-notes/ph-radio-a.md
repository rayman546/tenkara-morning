# ph_radio_a — look notes (Tier A blendkit v2 Polish pass + reviewer fixes, 2026-12-19)

Player-house weather radio **A**, rebuilt for the v2 polish pass per `docs/design/2026-12-19-ph-radios.md`
and compared against the `radioA` turnaround reference. v1 was rejected as too flat/blocky; v2 adds
pixel-art textures + geometry polish; a reviewer round then fixed cord colour/placement, brightness and
dial-needle readability. Category `small_prop`.

## Pipeline
- `make_tex.py` (system python3 + PIL, CPU-only, deterministic) paints `tex/` next to the model script:
  - `cedar_wood.png` 64×64 — tileable warm mid-brown cedar plank streaks (4 boards, dark seams), raised
    albedo (peak ~0.47/0.31/0.17) after the reviewer flagged v2-first-run as near-black in the town shade.
  - `speaker_cloth.png` 64×64 — basket-weave cross-hatch in pale cream/tan, light vignette (0.86 floor).
  - `dial_a.png` 128×64 — backlit amber radial gradient, dark bezel, full-width frequency line, fine tick
    scale, thick bright needle (dark 5 px outline + 3 px bright core + hot centre line) at 64 % width.
  - `rear_a.png` 128×64 — cedar grain + crisp dark vertical vent slots (upper right), battery-cover outline
    with 4 screws (lower left), cord socket with prong slots (lower right); drawn AS SEEN FROM THE REAR.
- `ph_radio_a.py` loads each PNG as a packed `ShaderNodeTexImage`, `interpolation = 'Closest'`, into
  Principled BSDF Base Color; dial emission strength 0.35. Roughness 0.9.
- Per-part UVs: grille/dial/rear per-face 0..1 (rear u-mirrored for the rear view); body/rim/feet
  box-projected cedar tiled every 0.20 m. The dial box is 0.135 × 0.0675 (2:1) to match the 128×64
  texture — pixels are square, no stretch.

## Geometry v2 (bk-run VERIFY PASS: 0.360 × 0.247 × 0.377 m, 1644 tris / 6 mats, 22 parts, 0 detached)
- Cabinet bevel 0.008; 4-piece front rim; grille and dial recessed behind the rim.
- Stepped brass knobs (dark-collar cyl r 0.0235 + beveled face cyl r 0.0185, bevel 0.0022).
- 3-segment stepped antenna (0.009→0.0034 radii, tilted out/back) + ball tip.
- Textured rear panel (vents/battery/socket painted in) + a **dark rubber folded cord loop** (two stacked
  offset rings, r 0.021/0.019, `cord_dark` 0.05 grey-black) laid flat-ish and hanging below the socket
  graphic (socket z 0.049–0.102, loop z ~0.029–0.041), clear of the feet tops and floor.

## Materials (6, budget 6)
1. `cedar_wood` tex — body/rim/feet. 2. `speaker_cloth` tex — grille. 3. `dial_amber` tex + emission
0.35 — dial. 4. `rear_panel` tex — rear. 5. `brass` (0.44,0.34,0.15) m 0.45 r 0.5 — knobs + antenna.
6. `cord_dark` (0.05,0.05,0.05) r 0.9 — cord loop.

## Review iterations (v2: reviews 3–6 → READY → bk-final)
1. Review 3/4 (v2 first runs): flagged cedar too dark vs ref, needle too small, brass cord ring wrong.
2. Reviewer fixes: brighter cedar/cloth, outlined thick needle, 2:1 dial box, dark rubber cord.
3. Review 5/6: cord doubled into a folded dark coil below the socket; cedar/needle verified readable on
   the sheet. Remaining diff vs ref is the studio lamp cooling colours + the loop is not a tangled bundle.

## What the pixels actually show
- **Contact sheet (`out/draft`/`out/final/ph_radio_a_sheet.png`, opened)**: rear tile — vents upper right,
  battery + screws lower left, socket lower right with the dark folded cord loop hanging below it
  (unmirrored, matches the ref layout); front tile — pale woven grille left, amber dial with tick line
  and a clearly visible bright needle upper right, two brass knobs lower right; top/side tiles — cord ring
  visible at the back edge; cedar plank streaks tile with board seams; antenna + ball in every view;
  0 detached parts, no stretched/blank textures.
- **`model-shot --area town` (opened, after fixes)**: left instance (rot 0) — warm mid-brown cedar front,
  pale cream grille, amber dial with ticks (needle is ~1–2 px at this framing; readable on the sheet),
  knobs lower right; right instance (rot 180) — warm back with dark vent slots. Markedly brighter than
  the pre-fix shot; not blown out.

Status: **TESTED** (bk-run VERIFY pass, reviews 5+6 on the v2 scripts, bk-status READY, bk-final, sheet
frames and town model-shot opened). UNVERIFIED: in-room lighting inside `player_house.tscn` (A/B
comparison step, not this job); needle legibility at 1:1 town framing.