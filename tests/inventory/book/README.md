# INV-06 · Read-only Crafting book

[Architecture](../../../docs/architecture/inventory.md#recipe-book) · [Client checks](run.py) · [Server probe](inv06_probe/init.lua) · [Transcript](evidence/results.txt) · [Server events](evidence/events.txt)

The [INV-09 regression](../guided/evidence/book.txt) stages a real torch recipe before checking navigation. The original run below used a stand-in selection.

## Acceptance results

Tested 2026-12-28 on stock Luanti 5.18.1 Linux clients and dedicated server with LuaJIT, Minetest Game release 38214, Luantorio, Warfare and the disposable fixture.

| Criterion | Result and evidence |
| --- | --- |
| Acquisition over paginated uses | Passed. The [Sawmill](evidence/sawmill.png) shows 180 FE, all three outputs and the first 18 of 32 uses. [Page two](evidence/page-two.png) shows the remaining 14. Also inspected [shaped crafting](evidence/manual.png), [Warfare shapeless crafting](evidence/shapeless.png), [furnace cooking](evidence/cooking.png), [apple fermentation](evidence/fermenter.png) and a [fluid-only product](evidence/fermenting.png). No working lists, character, equipment, toolbar or availability markings appeared in the book. |
| Virtual navigation and Uses | Passed. Clicked an ingredient, machine, product, water and mulch. Tested the title button, ingredient branch and usage branch. The [source plate](evidence/no-acquisition.png) has three uses and no acquisition. The [gear](evidence/uses-empty.png) has two alternatives and no uses. |
| Same result, distinct links | Passed. The [manual preview](evidence/hover-manual.png) shows four plates around one ingot and yields two gears. The [Constructor preview](evidence/hover-constructing.png) takes three plates and 240 FE for four gears. Hover left the server state unchanged. Clicks opened the corresponding [manual](evidence/manual.png) and [machine](evidence/constructing.png) IDs. Also checked the [Sawmill](evidence/hover-sawmill.png) and [liquid preview](evidence/hover-fermenting.png). |
| History, routing and working state | Passed for the current workspace. The client opened Apple Tree from Mods, followed the Sawmill to Apple Wood Planks, then opened the first usage on page two. Back restored alternative 5 of 5 and page 2 of 2. Forward restored the door recipe. The selection survived tab changes and Escape. Settings routed Glass to Crafting. Reconnecting with the same name cleared history. |

## Integrated follow-up

The [release run](../release/README.md) uses a real staged torch recipe and checks its working context and native stacks while navigating. Hovering the localized item heading shows the English short description and registered item ID. See [English](../release/evidence/title-en.png), [Russian](../release/evidence/title-ru.png) and the [book transcript](../release/evidence/book.txt). The earlier stand-in described below applies only to the initial INV-06 run.

## Ownership and scope

The test world added Tempered Plate and Drive Gear solely to exercise duplicate products. The server rendered all 773 indexed recipes through the registered Crafting page in a scratch context, including all 13 industrial families. This checked the generated forms and bindings. Visual inspection covered the client scenes linked above.

The client made 86 state observations across three sessions. The probe compared the four native lists, wield index and working selection at every sample. Any inventory action or craft callback failed the run. Both [before](evidence/inventory.png) and [after](evidence/grid-after.png) show two Coal Lumps and two Sticks with a four-torch preview. ImageMagick reported zero changed pixels over the working grid and preview (434 × 280 at 441,150). The guided selection feature comes later. The probe placed an explicit selection and mode in the context as a stand-in. Repeat with a real guided selection once INV-09 lands.

The server also rejected a retired marker, an off-page key and mixed book, catalog and tab submissions. The [catalog regression](evidence/catalog.txt) passed in English and Russian, including reconnect. All five [native workspace scenarios](evidence/workspace.txt) passed, including cursor-held tab changes and manual crafting. Lua syntax, Python compilation, shell syntax, English and Russian gettext catalogs and whitespace checks passed.

## Reproduction

Run `tests/inventory/book/run.sh` from the repository root with the [catalog prerequisites](../catalog/README.md). The runner uses XTest, software rendering, a private 4096 × 2304 display, a disposable SQLite world and loopback port 32753. It prints the temporary output directory.

The complete navigation path runs in English at 1500 × 1030 with GUI scale 1.35. Repeat hover and exact ID checks run in [Russian at 900 × 640](evidence/hover-ru.png) with scale 1.25 and [English at 3840 × 2160](evidence/hover-4k.png) with scale 1.66. Compare the machine diagram in [Russian](evidence/constructor-ru.png) and [4K English](evidence/constructor-4k.png).
