# Look note: gear equip tab + rod swap (2026-12-18)

Frames: `/home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-gear-equip/`
Scenario: `tests/scenarios/gear_equip.json` (stream2, dev grant, scripted fight).
Only what the pixels show; one line per frame.

## 01_rod_bamboo_fight (1600x900)
Foggy stream at 05:00. Angler on the right bank; a thin line runs from him up-left to a fish
shadow under the surface mid-water; the line arcs high near the fish. Top-left HUD chip:
"Fighting · Sakasa Kebari" with the rod icon and a 0 counter; top-right day/HUD strip with
flower, 05:00, 0/8 and "none" fly. A small green tick (surge/cue marker) floats above the water
right of the fish. Bottom banner: "Pull opposite with Left/Right Arrows (ease on surge)". The
drawn rod itself is a thin dark line against the trees — the bamboo bend is not discernible at
this size.

## 02_gear_tab_1600x900
Notebook open, header "Field Notebook (Clock Paused)", "Close (Tab)" button top-right; tabs
Gear (active), Stream, Creel, Catalog. "Equipped Tenkara Rig · Coins: 0" summary lists Rod:
3.3m Bamboo Tenkara, Line: Level Line #3.5, 3.0m, Tippet: 4X Nylon Tippet. Icon row: rod,
orange line spool, blue tippet spool, red/brown kebari fly, labelled. Top-right strip also shows
the flower, sun-behind-cloud and basket-with-coins icons, 05:00, 0/8. "Equip owned gear by
tapping one below." Four pill rows — Rod: Bamboo (Equipped, greyed) / 3.6m Carbon Tenkara /
3.9m Keiryu Master Rod; Line: #3.5 (Equipped, greyed) / 3.6m / 4.5m / Tapered Furled; Tippet:
4X (Equipped, greyed) / 3X Fluorocarbon / 2X Heavy; Fly: Sakasa Kebari (Equipped, greyed) /
Futsuu / Blue-Winged Olive Dry / Elk Hair Caddis / Golden Stonefly Nymph / Olive Damselfly
Nymph. Fly Box title and icon are visible; only the second text line of its description is clipped
by the panel's bottom edge (not by the window). A vertical scrollbar shows at the panel's
right edge. Bottom banner: "The hook pulled free — keep the line tight."

## 03_gear_tab_936x1020
Same panel and same content at 936x1020: everything stays inside the viewport. The Fly row now
keeps the same two-line wrap as 02 but the break point shifts (line 1: Sakasa/Futsuu/BWO/Elk/
Golden Stonefly, line 2: Olive Damselfly — in 02 line 1 ended at Golden Stonefly with only
Olive Damselfly on line 2); the scrollbar stays at the panel's right edge; the Fly Box
description ("Reverse-hackle tenkara kebari that pulses in stream currents.") is fully visible.
The HUD chip is already "Idle · Sakasa Kebari" in 02's top-left, so it does not change between
the two frame sizes. Top-right strip still shows flower, sun-behind-cloud and basket icons at
05:00, 0/8. Equipped pills are still the same greyed ones as in 02.

## 04_rod_master_fight (1600x900)
Same fight setup with rod_master_t3 equipped (EVAL confirmed `rod_master_t3`): angler right
bank, fish shadow mid-water, line arcing from rod tip; green tick marker right of the fish;
"Fighting · Sakasa Kebari" chip; same bottom banner; clock 05:03 (vs 05:00 in 01). At a glance 01 and 04 look nearly the same:
same composition, same line colour, same fish position. Per pixel comparison the line at
mid-span (x≈800–1100 px) sits ~8–10 px higher in 04 than in 01, while on the fish/left side
(x≈400–700 px) the two lines are essentially identical. Water shimmer, character pose and the
fish shadow position also differ slightly between the frames (plus the top-right sun/cloud and
basket icons and their shading shift with the clock). The rod itself is too thin/dark in both
frames to tell bamboo from master by bend in these pixels.

## Notes
- Equipped markers, greyed-out equipped pills, and the four labelled rows are identical
  between 02 and 03 (same pixels, different window size / wrap).
- Rod flex before/after swap is NOT visually confirmed from these frames; the drawn rod bend
  is indistinguishable at this resolution. Unverified beyond the EVAL readback.