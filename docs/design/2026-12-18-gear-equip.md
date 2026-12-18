# Gear equip / swap (2026-12-18)

Source: Topher 2026-12-18: "I don't think that we have set it up so that we can equip different
things. So I wouldn't even be able to swap them to check." Today `Economy.buy_item` equips what you buy
and nothing else ever changes `Game.active_loadout`, so owned gear can never be swapped back. This is
plumbing + UI only: gear STATS stay the Topher workshop (#4).

## Build
1. **One equip path.** `Game.equip_item(item_id) -> Dictionary {ok, message}`: refuses items not in
   `Game.owned_items` or of a non-equippable type; sets the slot by item type (rod/line/tippet/fly);
   calls `sync_loadout_modifiers()` for every slot change (today tippet and fly skip it); emits a
   `loadout_changed` signal. `Economy.buy_item` calls it after buying instead of setting slots itself.
   Buying an item you already own is refused ("You already own X") instead of charging again.
2. **Only while idle.** Equipping is allowed only when fishing is IDLE (not casting/drifting/fighting);
   otherwise `{ok:false, message:"Reel in first."}`.
3. **Notebook Gear tab.** Under the equipped-rig summary, one row per slot (Rod, Line, Tippet, Fly):
   each owned item of that type as a button/card with its name; the equipped one is marked
   ("Equipped") and disabled; clicking another equips it and refreshes the tab and the HUD. Rows wrap
   (HFlowContainer) so it fits narrow windows (`docs/design/2026-12-18-ui-fit.md`). Mouse and gamepad/
   keyboard focus both work. Message line shows the result ("Equipped Carbon Rod").
4. **Drawn rod follows.** After a rod swap the next drawn rod uses the new rod's `flex`
   (playtest r3), with no scene reload.
5. **Dev-only: grant all gear.** In debug builds only (same seam as F1 notes, `OS.is_debug_build()`),
   the pause menu gets "Dev: own all gear" which adds every rod/line/tippet/fly to `owned_items`
   without touching money. Inert and absent in release builds. For playtesting per-rod flex.

## Tests
equip_item: owned/not-owned/wrong-type; every slot calls sync (spy or modifier readback); refused
while FIGHTING; buy_item equips via equip_item and refuses a second purchase without charging;
save/load keeps the equipped set. UI: open the notebook Gear tab with 2 owned rods, press the second
rod's button, `active_loadout.rod_id` changes and the button states flip; at 936x1020 the slot rows
stay inside the viewport. Dev grant: present + works with is_debug true, absent with false.
Frame job: Gear tab with all gear owned at 1600x900 and 936x1020; the drawn rod before/after swapping
bamboo -> master in a fight pose.
