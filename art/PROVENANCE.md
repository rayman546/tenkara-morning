# Asset provenance (DESIGN "Licensing", Topher 2026-12-15)

One row per batch: asset → tool/model, licence status, date, human edits. Non-commercial-model output is a
**placeholder** to replace before release. Started 2026-12-16; older assets are backfilled as found.

| Date | Assets | Tool / model | Licence status | Human / tool edits |
|---|---|---|---|---|
| 2026-12-15 | 20 fish stills `game/assets/fish/fish_{oikawa..sea_bass}_*.png` (batch 2) from `art/incoming/sheet_fish_*_v1.jpeg` | Gemini (Nano Banana 3), prompted by Topher | commercial tool, terms to confirm before release | chopped + palette-reduced to 160×80 with `tools/sheet-chop` |
| 2026-12-16 | 12 swim-cycle sheets `art/incoming/swim_gemini_2026-12-16/*_swim_24f_6x4.png` (24 frames, 6×4, RGBA); packed to 12 swim strips incl. `fish_shiner_t1_swim` (pond_shiner added 2026-12-16, doc 2026-12-16-pond-shiner-33) | Gemini, prompted by Topher (Drive "Tenkara Morning - Fish Swim Sprites (24f 6x4)") | commercial tool, terms to confirm before release | none yet (raw); preview GIFs + angler_run_front kept outside the repo |
| 2026-12-16 | 1 still `game/assets/fish/fish_shiner_t1.png` | derived from Gemini sheet `art/incoming/swim_gemini_2026-12-16/pond_shiner_swim_24f_6x4.png` frame 0 | commercial tool, terms to confirm before release | cropped to alpha bbox, centred on transparent 160×80 canvas, no rescale (one-off PIL) |
| 2026-12-16 | 5 swim strips `art/incoming/swim_spritekit_2026-12-16/` (iwana, ayu, yamame, sakuramasu, char trophy) | sprite-kit (Aseprite Lua procedural rig on our own still sprites) | ours (derived from the stills above/older; inherits their status) | procedural fin/body animation, Claude-tuned |
| 2026-12-25 | 6 fish stills `game/assets/fish/fish_{gengorobuna_t2,himemasu_t2,brook_trout_t2,biwa_catfish_trophy_t4,kunimasu_trophy_t4,gogi_trophy_t3}.png` (Gogi is a stand-in until Topher redraws it) from `art/incoming/sheet_fish_zones_v1.jpeg` | Gemini (Nano Banana), prompted by Topher | commercial tool, terms to confirm before release | `tools/sheet-chop --pixel-width 6` (gengorobuna 7, to fit 160×80) |
