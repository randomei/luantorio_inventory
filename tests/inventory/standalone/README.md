# INV-17 through INV-20 · Standalone inventory and public integration

[API and examples](../../../API.md) · [Luantorio adapter](https://github.com/randomei/luantorio/blob/main/luantorio_inventory.lua) · [Independent provider](inv17_demo/init.lua) · [Architecture](../../../docs/architecture/inventory.md)

**Passed on 2026-12-29.** Stock Linux Luanti 5.18.1 clients and dedicated servers with LuaJIT and Minetest Game release 38214. Each configuration used disposable worlds. Client interactions used a private virtual display. [Server observations](evidence/server.txt) include the indexed record counts for each configuration.

## Standalone and independent provider

The [runner](run.py) omitted Luantorio entirely in two worlds. The [server probe](inv17_probe/init.lua) checked that neither the mod path nor the global existed. The [client transcript](evidence/standalone.txt) shows both runs at 1920 × 1080 and GUI scale 1.0.

| Check | Observation |
| --- | --- |
| MTG alone, English | [Inventory](evidence/inventory.png) showed 432 items and eight filters. The index held 431 manual and 15 cooking recipes. Searching for torch and clicking prepared one operation. [Max](evidence/max.png) prepared two. Shift-click crafted eight torches, emptied the grid and returned to free crafting. |
| Independent mod, Russian | 433 items and 448 recipes. Two new filters appeared. The empty third filter stayed hidden. The primary and overlapping filters both selected the same sample. Craftable only excluded the machine-only result. |
| Direct registration | The [Press](evidence/press.png) showed eight solid inputs including a counted wood group, three liters of binder and nine solid outputs, with a six-second duration and 240 EU cost. The server checked all 18 links, group expansion, co-product acquisition and copied definitions. |
| Deferred registration | The [Wash](evidence/wash.png) provider ran once after mods loaded and supplied an icon and a fluid-only output. Following Uses from Sample to Binder and back selected the exact Press recipe. The [large hover preview](evidence/large-preview.png) showed the input and output rows. Browsing left the grid empty. Neither process offered manual preparation. |
| Invalid registrations | Checked reserved types, duplicate IDs, zero counts, arrays with gaps, oversized diagrams and late registrations. An isolated registry on the same server exercised missing item, machine, type and fluid references and checked the reported provider and reference. |

## Migration and integrated checks

- The [original](evidence/before.txt) and [migrated](evidence/recipes.txt) transcripts match. Each run covered cold starts and reconnects. All 776 IDs and ordered acquisition and usage links matched across 502 manual, 28 cooking and 246 industrial recipes. Coverage included all 13 machine families, Warfare, group resolution, furnace fallback, co-products and container directions. The [recipe probe](../recipes/inv05_probe/init.lua) compares against the live sources.
- [Catalog](evidence/catalog.txt) showed [49 Components](evidence/components.png), 17 Machines and seven Energy entries in its fixture. The primary filter counts summed to All. English and Russian search, the legacy category alias, a separate overlapping provider, and reconnect reset passed.
- [Combined client](evidence/release.txt) indexed 789 recipes and 630 items with additional content and equipment mods. Both languages passed at 900 × 640, 1200 × 820, 1920 × 1080, 2560 × 1440 and 3840 × 2160. The 1080p checks used scale 1.0.
- [Startup](evidence/startup.txt) checked conflicts with i3 and Unified Inventory, reconnects and restoration of SFINV and saved stacks with the inventory disabled. The [alternate adapter check](unified.sh) verified all 13 craft families on the server with Unified Inventory release 38359 and Luantorio, with Luantorio Inventory disabled. It did not exercise the Unified Inventory client.
- Additional client and server regressions passed for [workspace](evidence/workspace.txt), [fonts](evidence/fonts.txt), [book](evidence/book.txt), [options](evidence/options.txt), [privileged clicks](evidence/give.txt), [planning](evidence/planner.txt), [grid transactions](evidence/grid.txt), [guided crafting](evidence/guided.txt), [completion](evidence/completion.txt), [equipment](evidence/equipment.txt), [SFINV providers](evidence/providers.txt) and [Settings](evidence/settings.txt).
- Offline checks covered Lua syntax, shell and Python driver syntax, both production mods’ English and Russian PO catalogs, and [34,568 ingredient allocations](evidence/allocations.txt). The demo uses English and Russian TR catalogs.

The migration comparison used the same recipe fixture on both sides. Other test worlds intentionally load different mods. The migration and standalone runs were repeated after moving the inventory into its own directory. The wider regression runs span the move and use the same mod through its original symlink or its final directory. The scope is Minetest Game with SFINV. Custom entries describe recipes for browsing. Machine processing remains with the owning mod.

## Reproduce

Install the two mods as sibling directories. From the Luantorio root, use the [client prerequisites](../release/README.md) and the standard MTG and mod paths or set `MTG_PATH` and `UNIFIED_INVENTORY_PATH`. Each runner prints the disposable directory. Keep the fixtures out of normal worlds.

```sh
tests/inventory/standalone/run.sh
tests/inventory/standalone/unified.sh
tests/inventory/recipes/run.sh
tests/inventory/catalog/run.sh
tests/inventory/release/run.sh
luajit tests/inventory/options/verify.lua
```

The [migration baseline](evidence/before.txt) predates digging. Compare current runs with the [digging results](../recipes/evidence/digging.txt). The [INV-15 report](../release/README.md) describes the earlier acceptance matrix and the individual regression runners.
