# Gemini / Nano Banana swim sheets, batch 3: the six new fish (2026-12-27)

One chat turn per fish. Attach the 8x reference from `~/Downloads/fish-refs-batch3/`, paste the shared
prompt, then the fish's line. Save results under the given file name. Intake: `MAP.json` + `tools/swim-pack`.

## 0. Gogi still redraw (do this first; attach fish_iwana_t1.png)

```
Pixel-art game sprite of a Gogi char (Salvelinus leucomaenis imbrius), in exactly the same pixel-art style,
outline, size and side view (facing LEFT) as the attached Iwana sprite. It must be clearly a different fish:
large round creamy-white spots continue right onto the TOP OF THE HEAD AND SNOUT (the Gogi's signature mark),
darker olive-brown back, spots on the back larger and more distinct than on the attached fish, warm orange
belly, white leading edges on the orange lower fins. Crisp pixels, no blur, no gradients. Truly transparent
background (PNG alpha). One fish only, no text, no shadow, no water.
```
Save as `fish_gogi_trophy_t3_still.png`. Use it, not the old stand-in, as the reference for the Gogi sheet.

## Shared swim prompt

```
Make a pixel-art swim animation sprite sheet of the fish in the attached image.
- Match the attached sprite exactly: species, colours, markings, outline, proportions and pixel-art style
  (crisp pixels, no anti-aliasing blur, no painterly gradients). It is the same fish, now swimming.
- Side view, facing LEFT in every frame. No camera movement, zoom or rotation of the whole fish.
- 24 frames in a grid of 6 columns x 4 rows, read left to right then top to bottom, one seamless loop at
  20 fps: frame 24 flows straight back into frame 1.
- The fish stays in the same place in every cell; only body, tail, fins (and barbels) move. The whole fish
  stays inside its cell with a few pixels of margin. Nothing crosses into another cell.
- Each cell is about 150 x 75 px; the fish fills the cell width. Do not stretch it taller.
- Truly transparent background (PNG alpha). No checkerboard, white, water, shadow, bubbles, text, grid
  lines or frame numbers.
The fish and its motion:
```

| Attach | Fish line | Save as |
|---|---|---|
| fish_biwa_catfish_trophy_t4.png | Lake Biwa giant catfish: a slow, heavy long-body wave; the long anal fin ripples; whiskers drift. | biwa_catfish_swim_24f_6x4.png |
| fish_brook_trout_t2.png | Brook trout: lively trout S-wave from mid-body, strong tail beat, pectoral fins flick; white fin edges stay sharp. | brook_trout_swim_24f_6x4.png |
| fish_gengorobuna_t2.png | Gengorobuna, a deep-bodied silver crucian: stiff deep body barely bends, slow tail sweeps, fins paddle. | gengorobuna_swim_24f_6x4.png |
| fish_himemasu_t2.png | Himemasu (kokanee salmon): quick smooth salmon cruise, firm tail beat, slight body wave. | himemasu_swim_24f_6x4.png |
| fish_kunimasu_trophy_t4.png | Kunimasu, a dark deep-water salmon: slow calm cruise, long gentle body wave; keep it dark, do not brighten. | kunimasu_swim_24f_6x4.png |
| the new Gogi still | Gogi char: unhurried mountain-stream char, steady S-wave, tail beat, pectoral fins fanning; keep the head spots in every frame. | gogi_swim_24f_6x4.png |

Sixteen older fish still have no swim strip; their prompts are ready in `2026-12-16-gemini-swim-batch-2.md`.
