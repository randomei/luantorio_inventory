# INV-04 · Shared catalog and category registration

[API](../../../docs/architecture/inventory.md#category-registration) · [Client checks](run.py) · [Provider and server checks](inv04_probe/init.lua) · [Transcript](evidence/results.txt) · [Server events](evidence/server.txt)

The [INV-09 regression](../guided/evidence/catalog.txt) browses items on Crafting so the read-only inventory assertions still apply. Inventory picks now prepare recipes.

## Acceptance results

Tested on 2026-12-27 with stock Luanti 5.18.1 Linux clients and dedicated server, LuaJIT, Minetest Game release 38214 and Luantorio. The runner used XTest in a private KWin/Xwayland display with software rendering and a disposable SQLite world.

| Requirement | Evidence |
| --- | --- |
| Categories and registration | Passed. All 11 built-in filters were present. The separate probe registered [Stairs and slabs](evidence/extension.png) with 148 items. Rejected duplicate, malformed and late registrations. The predicate ran once per indexed item across the connections. The [Components hover](evidence/components.png) shows its name, tinted monochrome icon and active underline. |
| Search and pages | Passed. English `ingot` and Russian `СЛИТОК` each matched 16 resources. [Железный слиток](evidence/exact-ru.png) matched only `default:steel_ingot`. Components with `ingot` produced [zero matches](evidence/zero.png) and no item or page actions. Searching `stair` on page 4 of 4 reset to page 1 of 3 with 111 matches. The [final page](evidence/partial.png) had 27 unique clickable items. |
| Selection and lifetime | Passed. One native button per displayed item. Single left clicks selected items on all four tabs. [Steel](evidence/steel.png) and [Iron](evidence/iron-ru.png) show the standard item tooltips and selection highlight. Selected the last result on page 3. The server state and the pixels inside the catalog stayed identical through the tab cycle and [Escape and reopening](evidence/reopen.png). [Reconnecting under the same name](evidence/reconnect.png) restored All, an empty query, page 1 and no selection. |
| Displayed results and stale input | Passed. The first result changed from `stairs:stair_acacia_wood` to `stairs:stair_inner_sandstone`. Replaying the old key and marker, the new key with the old marker and the old key with the current marker left the state, page and published form unchanged. A previous connection's marker and a [different player's marker](evidence/startup.txt) were also rejected. |

All 607 visible items were indexed. The ten primary filters contained 343 blocks, 85 resources, 49 components, 17 machines, 31 logistics items, 7 energy items, 35 tools, 2 equipment items, 6 food items and 32 other items. The additional provider overlaps these categories.

An early test revealed that the lower-right Next tooltip could cover the arrow and interrupt repeated clicks. The pager now uses plain arrows. With the pointer stationary, four Next clicks advanced from page 1 to 5 and four Previous clicks returned to page 1. Hovering and clicking [the last cell](evidence/last-cell.png) selected black wool.

## Scope of verification

- The English client ran at 1200 × 820 with GUI scale 1.25. It typed search queries and submitted them with Enter or the magnifier. The Russian client ran at 900 × 640 with scale 1.25. The private X server sent US keycodes, so the probe prefilled Cyrillic text in the edit box only. The client submitted both searches through the real controls. Physical Cyrillic keyboard entry was not verified.
- The probe inspected all nonempty native slots on each sample. The main stacks, coal and stick in the grid, preview of four torches and empty result list stayed unchanged. Any inventory action or craft would fail this fixture. Replay checks used the registered server callback chain with live players.
- [Crafting](evidence/tab-crafting.png), [Mods](evidence/tab-mods.png) and [Settings](evidence/tab-settings.png) retain the same right panel. INV-04 selects items only. Recipe lookup, routing and preparation are later tasks. This run covers twelve categories including one extension. Overflow beyond twelve was not exercised.
- [INV-02 startup and two-player regression](evidence/startup.txt) and [INV-03 native interaction regression](evidence/workspace.txt) passed. The latter covers 900 × 640 and 1200 × 820 at 1.00 and 1.25 with the production catalog and no fixture category. [Production capture](evidence/production.png).
- Lua syntax, Python compilation, Bash syntax, gettext catalog validation and source-string coverage passed.

## Reproduce

Run `tests/inventory/catalog/run.sh` from the repository root. The [shared client driver](../stock_client.py) requires Bash, Luanti and luantiserver 5.18.1, MTG, Python 3, Pillow, python-xlib, English and Russian UTF-8 locales, and Xvfb or KWin/Xwayland with dbus-run-session. The runner prints the temporary output directory. Set `MTG_PATH` or `LUANTI_TEST_PORT` to override the game path or loopback port 32750. The fixture expects the MTG release and item set above. Run [startup](../startup/README.md#reproduce) and [workspace](../workspace/README.md#reproduce) separately for regressions.
