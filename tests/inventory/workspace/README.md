# INV-03 · Workspace and free crafting

[Architecture](../../../docs/architecture/inventory.md) · [Client driver](run.py) · [Fixture](inv03_probe/init.lua) · [Input and state transcript](evidence/results.txt)

## Top-row hotbar

[1920 × 1080 screenshot](evidence/top-hotbar.png) · [Client transcript](evidence/top-hotbar.txt)

All six workspace scenarios passed on Luanti 5.18.1. The first eight slots match the HUD hotbar. Pressing 8 selected the apple. Dragging, stack splitting, Shift-click transfers and manual crafting passed.

## Trash slot

Passed on 2026-12-29 in a disposable SQLite world with stock Luanti 5.18.1 Linux clients and dedicated server, LuaJIT and Minetest Game release 38214. [Client transcript](evidence/trash/results.txt) · [Server callbacks](evidence/trash/server.txt)

- All five configurations below showed 43 separate bordered slots on [Inventory](evidence/trash/inventory.png), with Trash directly under the result. Crafting, Mods and Settings omitted it. Checked the [English](evidence/trash/trash.png) and [Russian](evidence/trash/trash-ru.png) warning tooltips.
- Four English clients each dragged 36 cobble into Trash, discarded two of three apples by splitting the stack and placed an empty bucket from the grid into Trash. The fixture vetoed a pickaxe discard. [The pickaxe and remaining apple stayed in place](evidence/trash/discarded.png). All other stacks matched expectations. Shift-click still moved coal to the grid and back, and both native crafts passed.
- The Russian client with creative privilege discarded 20 torches while the diamond pickaxe recipe and native preview stayed intact. The server checked that Trash was empty after every sampled action and absent from Shift-click routing.
- Lua syntax, Python compilation, icon generator syntax and English and Russian gettext checks passed. The clients ran sequentially. Simultaneous drops were not tested.

## Original acceptance results

Tested on 2026-12-27 with stock Luanti 5.18.1 Linux clients and dedicated server, LuaJIT, Minetest Game release 38214 and Luantorio. XTest drove the clients on a private software-rendered display. Each configuration used a fresh player in a disposable SQLite world.

| Check | Result |
| --- | --- |
| Four tabs and fixed panel | Passed. [Inventory](evidence/1200x820-125.png), [Crafting](evidence/crafting.png), [Mods](evidence/mods.png) and [Settings](evidence/settings.png) occupy the left 60.9%. Client captures matched pixel for pixel inside the right panel across tab changes. The preview, disabled equipment, recipe controls and toolbar have dedicated space. |
| Native inventory | Passed. The form shows 24 slots starting at offset 8 and eight starting at offset 0. Selecting 8 changed the wielded item from the pickaxe to six apples. Moving them to slot 25 emptied the wield slot. Dragging them back restored it. Right-click split them 3 + 3 between slots 8 and 26. Shift-click transferred 14 coal to the grid and back to slot 17. |
| Free crafting | Passed. Three diamonds and two sticks produced one diamond pickaxe in slot 32. The grid emptied. Manually placing [one water bucket and one sand](evidence/water.png) produced [one clay in slot 31 and one empty bucket in the grid](evidence/empty.png). The bucket recipe exists only in the probe. Both crafts used native prediction, collection and callbacks. |
| Layout and preservation | Passed. Each baseline showed 42 separate native slots including nine ingredients and one result. The driver checked four borders per slot, dimensions and pairwise separation. Visual review found no clipping. Tab changes with empty and [occupied cursor](evidence/held.png), Escape and reopening left the grid, output preview and main stacks intact, with zero moves and zero crafts before collection. |

The probe takes server snapshots on Up. Assertions compare all nonempty slots of `main`, `craft`, `craftpreview` and `craftresult`, the current page, wield selection and callback counts. Each full run finished with nine native moves and two crafts. The add-on itself only renders lists and routes navigation.

## Client baselines

| Window | GUI scale | Approximate pixels per form unit | Full interaction sequence |
| --- | --- | --- | --- |
| 900 × 640 | 1.00 | 47 | [Passed](evidence/900x640-100.png) |
| 900 × 640 | 1.25 | 47 | [Passed](evidence/900x640-125.png) |
| 1200 × 820 | 1.00 | 53 | [Passed](evidence/1200x820-100.png) |
| 1200 × 820 | 1.25 | 63 | [Passed](evidence/1200x820-125.png) |

The smaller window limits form size at both requested scales. Text still scales. The additional Russian client used 900 × 640 at 1.25 with creative privilege. It checked the default workspace, [armor](evidence/armor-ru.png) and [offhand](evidence/offhand-ru.png) tooltips, navigation and [creative page links](evidence/mods-ru.png). The English clients exercised native crafting.

## Regression and boundaries

The [INV-02 rerun](evidence/startup.txt) passed with two real clients, provider pages opened through Mods, both conflict worlds, rejoin and disabled restart. Server checks also rejected invalid workspace tabs, provider links on Inventory, native tab indices on Inventory, multiple workspace actions and navigation with quit.

The catalog and recipe book remain placeholders. No guided crafting, equipment integration, embedded provider layouts, settings or toolbar actions were tested. These belong to later tasks. INV-01's book overlay is separate and needs another integrated check in INV-09.

Lua syntax, Python compilation, Bash syntax and gettext checks passed. Both catalogs contain all 14 add-on source strings.

## Reproduce

Run `tests/inventory/workspace/run.sh` from the repository root with Luanti and luantiserver 5.18.1, MTG, Python 3, Pillow, python-xlib, English and Russian UTF-8 locales, and Xvfb or KWin/Xwayland with dbus-run-session. The runner prints the temporary output directory. Set `MTG_PATH` or `LUANTI_TEST_PORT` to override the game path or loopback port 32748. Run [the startup fixture](../startup/README.md#reproduce) separately for regression coverage.
