# INV-13 · SFINV provider pages

[Architecture](../../../docs/architecture/inventory.md#sfinv-provider-pages) · [Client transcript](evidence/results.txt) · [Server events](evidence/server.txt)

Passed on 2026-12-28 with stock Luanti 5.18.1 Linux clients and dedicated servers, LuaJIT, Minetest Game release 38214, 3d Armor release 37711 and Luantorio Offhand. The provider tests ran on a private software-rendered KWin/Xwayland display at 1200 × 820 and GUI scale 1.25 in two disposable SQLite worlds.

## Acceptance checks

| Scenario | Observed result |
|---|---|
| Grouping and visibility | The [Mods directory](evidence/directory.png) contained five pages grouped under three providers. The player had Creative privileges. SFINV still registered Recipes, All, Nodes, Tools and Items, while Mods omitted all five. A hidden fourth fixture page and a provider with only a hidden page were absent. With no eligible pages the [empty directory](evidence/empty.png) showed no player lists. |
| Optional player inventory | [Counter](evidence/counter.png) used `show_inv = false` and contained no inventory list or hotbar images, including after refresh. [Details](evidence/details.png) requested and displayed all 32 main slots. The catalog stayed available on both. |
| Offhand | The [original page](evidence/offhand.png) [swapped a pick](evidence/swapped.png) into Offhand. Native clicks returned the exact pick with wear 1732 and its serial. Choosing [Sneak + Zoom](evidence/choice.png) wrote the provider’s shortcut. Clearing the catalog search left that setting intact. |
| 3d Armor | Native clicks equipped and removed a [steel helmet](evidence/equipped.png) with wear 3456 and a serial. Provider updates published fresh views on both moves. The provider preview and armor level changed. |
| Lifecycle and isolation | The page arrows ran leave before enter. The two embedded buttons incremented the same context once each. Choosing a [torch in the catalog](evidence/book.png) opened Crafting and left the provider exactly once. Every sample retained the same selected recipe object, nine exact crafting stacks and native torch preview. |
| Standalone and Return | A [wide custom form](evidence/wide.png) used its own coordinates without the catalog. Its [button refreshed the counter](evidence/wide-refresh.png) from 2 to 3 with no re-entry. [Return](evidence/returned.png) highlighted Wide view in Mods with the torch query and selection intact. [Inventory](evidence/preserved.png) retained the working grid. |

The Russian run checked [controls without inventory](evidence/counter-ru.png), [Offhand](evidence/offhand-ru.png), the [standalone form](evidence/wide-ru.png) and [Return](evidence/returned-ru.png). The detailed native moves and dropdown change used the English client.

## Reproduction and limits

Run `tests/inventory/providers/run.sh` from the repository root with the [workspace prerequisites](../workspace/README.md) and port 32759 available. Set `ARMOR_PATH` to the 3d Armor modpack if it is outside the sibling mods directory. The fixture enables `3d_armor`, `armor_steel`, `3d_armor_sfinv` and `luantorio_offhand`. Expect one `COMPLETE` per language.

The [driver](run.py) used XTest clicks and keys on the real clients. The [test mod](inv13_probe/init.lua) granted Creative privileges and prepared the torch recipe. It injected hidden and remapped page links, mixed navigation, stale markers and catalog fields accompanied by a different Offhand shortcut, swap and unrelated button. The search updated without swapping, writing the shortcut or incrementing a counter. The standalone page rejected an unrendered catalog action. These negative cases ran through the server callback chain.

The [two-player startup regression](evidence/startup.txt) passed isolation, provider refresh, Escape, reconnect, conflicting replacements and restoration after disabling Inventory. The [workspace regression](evidence/workspace.txt) passed all five configurations including the empty directory for a Creative player. Lua parsing, Python compilation, shell syntax, English and Russian gettext checks and whitespace checks passed.

This covers the installed providers, standard SFINV controls and a custom version 6 form. Other third-party layouts, direct inventory replacements, touch controls and scrolling a directory longer than nine pages were outside these runs.
