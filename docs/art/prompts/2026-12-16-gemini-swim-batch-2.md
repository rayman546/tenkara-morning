# Gemini swim sheets, batch 2: the 16 fish that still don't swim (2026-12-16)

**How to run it:** one Gemini chat turn per fish. Attach that fish's still from
`game/assets/fish/<id>.png` (the table below), paste the **shared prompt** with the fish's line from the
table filled in at `{FISH}`, and save the result as `<file name>` in a new Drive folder
"Tenkara Morning - Fish Swim Sprites batch 2". Download the folder to ~/Downloads and tell Claude.
Claude maps each sheet into `MAP.json` and packs it with `tools/swim-pack` (same pipeline as batch 1).

## Shared prompt (paste this, replace {FISH})

> Make a pixel-art swim animation sprite sheet of the fish in the attached image: {FISH}
>
> - **Match the attached sprite exactly**: same species, colours, markings, outline, proportions and
>   pixel-art style (crisp pixels, no anti-aliasing blur, no painterly gradients). It is the same fish,
>   now swimming.
> - **Side view, facing LEFT**, head on the left, in every frame. No camera movement, no zoom, no
>   rotation of the whole fish.
> - **24 frames in a 6 columns × 4 rows grid**, read left-to-right then top-to-bottom, one seamless
>   loop at 20 fps: frame 24 must flow straight back into frame 1.
> - The fish stays in the **same place** in every cell (swimming in place); only the body, tail and fins
>   move. Keep the whole fish inside its cell with a few pixels of margin. Nothing crosses into a
>   neighbouring cell.
> - Each cell is about **150 × 75 px**; the fish fills the cell width (long thin fish stay thin, don't
>   stretch them taller).
> - **Truly transparent background** (PNG alpha). No checkerboard, no white, no water, no shadow, no
>   bubbles, no ground, no text, no grid lines, no frame numbers.
> - Motion: {MOTION}

## The 16 fish

| file name | attach still | {FISH} | {MOTION} |
|---|---|---|---|
| amago_swim_24f_6x4.png | fish_amago_t2.png | Amago trout (red-spotted stream trout) | trout swim: steady S-wave from mid-body, strong tail beat, pectoral fins flick |
| oikawa_swim_24f_6x4.png | fish_oikawa_t1.png | Oikawa, pale chub | quick darting minnow swim: fast tail beat, body barely bends, long anal fin ripples |
| tamoroko_swim_24f_6x4.png | fish_tamoroko_t1.png | Tamoroko, gudgeon | bottom-hugging gudgeon: slow tail sweeps, barbels sway slightly, fins spread |
| aburahaya_swim_24f_6x4.png | fish_aburahaya_t1.png | Aburahaya, fat minnow | small minnow: fast flickering tail, little body bend |
| yoshinobori_swim_24f_6x4.png | fish_yoshinobori_t1.png | Yoshinobori, freshwater goby | goby hover: pectoral fins fan constantly, short tail flicks, dorsal fins rise and fall |
| dojo_swim_24f_6x4.png | fish_dojo_t1.png | Dojo, weather loach | loach wriggle: the whole long body ripples like a small eel, barbels sway |
| ugui_swim_24f_6x4.png | fish_ugui_t2.png | Ugui, Japanese dace | dace cruise: smooth tail beat, slight body S-wave |
| rainbow_trout_swim_24f_6x4.png | fish_rainbow_trout_t3.png | Rainbow trout | trout swim: steady S-wave from mid-body, strong tail beat, pectoral fins flick |
| brown_trout_swim_24f_6x4.png | fish_brown_trout_t3.png | Brown trout | heavy trout swim: slower, powerful tail beat, pectoral fins flick |
| namazu_swim_24f_6x4.png | fish_namazu_t3.png | Namazu, Japanese catfish | catfish glide: slow long-body wave, long anal fin ripples, whiskers drift |
| ito_swim_24f_6x4.png | fish_ito_t4.png | Ito, Japanese huchen (large salmonid) | big predator cruise: slow powerful body wave, tail sweeps wide |
| wakasagi_swim_24f_6x4.png | fish_wakasagi_t1.png | Wakasagi, Japanese smelt | slender smelt: fast tail flicker, straight body |
| unagi_swim_24f_6x4.png | fish_unagi_t3.png | Japanese eel | eel swim: a travelling wave runs head to tail along the whole body, fin fringe ripples |
| grass_carp_swim_24f_6x4.png | fish_grass_carp_t4.png | Grass carp | big carp cruise: slow wide tail sweeps, fins paddle |
| snakehead_swim_24f_6x4.png | fish_snakehead_t4.png | Snakehead | long predator: slow body wave, long dorsal and anal fins ripple |
| sea_bass_swim_24f_6x4.png | fish_sea_bass_t4.png | Suzuki, Japanese sea bass | bass cruise: firm tail beat, spiny dorsal raises and lowers |

Pass check (Claude will verify on intake): 6×4 grid, alpha background, faces left, loop closes
(frame 24 → frame 1 without a jump), colours match the still.
