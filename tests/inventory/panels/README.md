# Rounded inventory panels · Option A

[Workspace](../../../docs/architecture/inventory.md#rounded-panels) · [Vector masters](https://github.com/randomei/luantorio/blob/main/tools/generate_inventory_panels.sh)

Tested 2026-12-28 on stock Luanti 5.18.1 Linux clients and dedicated servers with Minetest Game, private KWin/Xwayland displays, software rendering and disposable worlds.

## Screenshots

| Client | Inventory | Crafting book |
| --- | --- | --- |
| 1600 × 1080 at 1.0 | [Factory Wrench](evidence/inventory.png) · [Empty slot hover](evidence/hover.png) | [Iron Gear](evidence/crafting.png) |
| 3840 × 2160 at 1.66 | [Factory Wrench](evidence/inventory-4k.png) | [Iron Gear](evidence/crafting-4k.png) |

These captures repeat the preview scene with the integrated renderer. The disposable fixture populated the grid with two gears in position 2 and two rods each in 4, 5 and 8, and selected Iron Gear in the book. The native client drew the output preview. The fixture supplied no styles or textures. The screenshots illustrate presentation only.

## Regression checks

Run the commands below from the repository root with the [stock client prerequisites](../workspace/README.md) and [startup dependencies](../startup/README.md).

| Command | Result |
| --- | --- |
| `tests/inventory/workspace/run.sh` | [Passed five configurations](evidence/workspace.txt). All 42 native cells had separate borders. The empty slot kept a transparent corner when hovered. English runs exercised clicks, dragging, splitting, Shift-click, crafting and bucket replacement. The small Russian client also visited the [Mods page](evidence/mods-ru.png). |
| `tests/inventory/catalog/run.sh` | [Passed three sessions](evidence/catalog.txt). Checked [Russian search and selection](evidence/selection-ru.png), English search, category overflow, paging, reconnect and consistent catalog content across tabs. |
| `tests/inventory/book/run.sh` | [Passed English, Russian and 4K](evidence/book.txt). Checked item and Uses targets, recipe previews and navigation. The server rendered all 773 indexed recipes with the probe and Warfare enabled. |
| `tests/inventory/fonts/run.sh` | [Passed eight combinations](evidence/fonts.txt). Checked English and Russian at 900 × 640, 1920 × 1080, 2560 × 1440 and 3840 × 2160. Text stayed within bounds and the 4K icon checks passed. |
| `tests/inventory/startup/run.sh` | [Passed](evidence/startup.txt). Opened provider pages through Mods, checked session isolation and restored SFINV and saved stacks after disabling the add-on. |

Native artwork can reach the slot boundary. The border check samples the midpoint and both quarter points of each edge so a torch covering the midpoint does not hide an intact border. Catalog comparisons exclude the moving sky visible through the window corners. Font measurements exclude the active tab underline. Rounding is visual and preserves rectangular click targets.

Lua parsing, English and Russian catalog validation, Python compilation and shell syntax checks passed. Running the panel generator a second time reproduced all 26 PNGs byte for byte.
