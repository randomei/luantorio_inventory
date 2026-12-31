# INV-12 · Character preview and equipment

[Architecture](../../../docs/architecture/inventory.md#character-preview-and-equipment) · [Renderer](../../../equipment.lua) · [Client transcript](evidence/results.txt) · [Server samples](evidence/server.txt)

Tested 2026-12-28 on stock Luanti 5.18.1 Linux clients and dedicated servers with LuaJIT, Minetest Game release 38214 and Luantorio. Each configuration used a separate disposable SQLite world, the same player name and a private software-rendered KWin/Xwayland display at 1200 × 820 with GUI scale 1.25.

## Provider configurations

| Enabled add-ons | Observed behavior |
|---|---|
| Neither provider, standard MTG | The [Russian client](evidence/base.png) showed the current character and all seven disabled positions. Hover named [3d_armor](evidence/requires-armor-ru.png) and [luantorio_offhand](evidence/requires-hand-ru.png). Attempting to place the worn pick on either group left it in main with zero moves. The preview followed a [live skin change](evidence/skin.png) while the form stayed open. |
| MTG character pack only | The [full body](evidence/pack.png) remained visible with both providers absent. The live player kept the pack's head mesh and five child meshes. |
| 3d Armor only | The [steel set and shield](evidence/armor.png) updated on the native armor model. The [Offhand position](evidence/requires-hand.png) stayed disabled. |
| Offhand only | A worn pick moved into the hand and swapped with [eleven torches](evidence/hand.png). Armor stayed disabled. |
| Both providers, MTG character pack and armor adapter | The [empty layout](evidence/combined-start.png), [steel set](evidence/equipped.png), [bronze helmet and pick](evidence/pick.png), [torch swap](evidence/torch.png) and [removed equipment](evidence/removed.png) kept the same cell positions. |

## Native moves and provider ownership

- The client put boots into detached index 1 and a shield into index 6. Both were accepted by 3d Armor and displayed beside the correct silhouettes. The six display positions for provider indices 1–6 became 4, 1, 2, 3, 6, 5. Each index appeared once. The test equipped the helmet, chestplate and leggings separately.
- A stone stack and a second helmet in a spare armor position were rejected. A bronze helmet swapped with the equipped steel one. The provider's saved equipment agreed with the live worn stacks. No manual copying or reordering of the detached inventory was needed.
- The combined world rejected a second shield in Offhand while a shield was equipped as armor. Both Offhand worlds honored a test permission veto on the seven stones. Shift-click returned the torch stack and chestplate to main. The other armor pieces were removed by clicking their destinations.
- Each stack started with a unique metadata serial matching its original main slot. Tools had wear equal to 987 times that serial. At every sample the probe compared complete ItemStacks, rejected missing or duplicate serials and checked the expected slot. In the transcript, `at` maps serials to displayed slots and `indices` maps real armor indices to displayed positions.
- During development an automatic redraw during a Shift gesture could suppress the next click. Inventory now allows the gesture to finish before redrawing. The combined run removed the helmet immediately after returning the Offhand stack.
- With both providers enabled, Shift-click still sent seven stones from main slot 10 to craft slot 1 and back to main slot 3. Neither equipment inventory received them.

## Preview and rendering limits

The preview region from (148, 125) to (267, 395) matched pixel for pixel between the standard and character-pack captures, both without equipment and in the full steel set. Swapping the helmet or changing the skin changed those pixels. Swapping the Offhand pick for torches left that region unchanged.

The [probe](inv12_probe/init.lua) checked the original `player_api` model record, live mesh, preview mesh, live texture expressions and child objects. With the MTG pack active the player kept the five body attachments while the preview used the full source model. In the combined test a separate Offhand child appeared on equip. Shift-returning the torches removed it and put the torches in the selected hotbar slot, where the character pack displayed its normal wielded item. The probe counted the two roles independently.

The formspec renders one static mesh. It shows the skin, armor and shield texture layers. It does not reproduce attached hand objects, segmented movement or tool poses. The native Offhand slot still shows the real item, count and wear. Arbitrary third-party character rigs, other armor releases, touch input, death, equipment persistence across restarts and additional resolutions were outside this run.

## Reproduction and regressions

Run `tests/inventory/equipment/run.sh` from the repository root with the [workspace prerequisites](../workspace/README.md) and port 32758 available. The [driver](run.py) expects 3d Armor release 37711 under the sibling `3d_armor` directory or `ARMOR_PATH`. It enables `3d_armor`, `armor_steel`, `armor_bronze` and `shields` in the armor worlds. The driver prints the temporary output directory and one `COMPLETE` per world. Set `INV12_CASE` to `combined`, `armor`, `hand`, `pack` or `base` to isolate a world.

XTest sent the actual clicks and key presses. Only the disposable probe set up the stacks, vetoed a stone transfer and requested the blue skin from MTG. The [grid](evidence/grid.txt) and [craft completion and session reset](evidence/completion.txt) regression runners also passed. Offline checks covered Lua parsing, Python compilation, shell syntax, English and Russian gettext catalogs, local links and whitespace. Regenerating the backgrounds and icons reproduced all 58 PNGs byte for byte.
