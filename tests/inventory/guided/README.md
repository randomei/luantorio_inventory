# INV-09 · Guided crafting

[Grid controller](../../../guided.lua) · [Architecture](../../../docs/architecture/inventory.md#guided-crafting) · [Client driver](run.py) · [Server probe](inv09_probe/init.lua) · [Client transcript](evidence/results.txt) · [Server events](evidence/server.txt)

Tested 2026-12-28 on stock Luanti 5.18.1 Linux clients and dedicated server with LuaJIT, Minetest Game release 38214 and Luantorio. The English client ran on a private KWin/Xwayland display with software rendering. Four players used a disposable SQLite world.

## Catalog recipe preference

The [guided client check](evidence/preference.txt) and [read-only book regression](evidence/preference-book.txt) passed on stock Luanti 5.18.1 at 1200 × 820, GUI scale 1.25. Only this resolution was rerun for recipe preference.

- With one apple tree, [Inventory](evidence/preferred.png) selected the fourth of five plank recipes. Previous still selected the unavailable third recipe. Clicking the planks again restored the four-plank preview.
- With the tree now in the working grid, the same catalog click in [Crafting](evidence/preferred-book.png) opened recipe 4 of 5 without an inventory move. Without any matching ingredients, the glass book entry retained its original cooking recipe.
- With one blank and one stick, the [partial layout](evidence/preferred-partial.png) filled two of three positions. The other recipe could fill one of two. The stick counted only once across two group positions. When both Gear recipes were complete, the first indexed recipe won.

## Updated slot tint

[Visual check on Luanti 5.18.1 at 1200 × 820, GUI scale 1.25](evidence/tint.png). The missing stick and unavailable torch have a translucent pink fill and matching rose borders. [Placing sticks](evidence/ready.png) restores the normal ingredient border and green result frame. Both quantities and the book icon remain legible. This styling check used one resolution. The original acceptance captures below show the earlier solid fill.

## Acceptance results

| Check | Observed |
| --- | --- |
| Selection and routing | Clicking Torch moved the only coal into the grid. [Probe Gear](evidence/manual.png) preferred a single manual operation over constructing. Both arrows followed the exact indexed variants. A machine alternative, [machine-only item](evidence/casing.png) and [cooking recipe](evidence/baked.png) opened the requested book entries. With all 32 main slots full, choosing Gear opened its first manual recipe and left the selected Torch, coal and missing stick intact. [Unknown acquisition](evidence/unknown.png) showed a footer message without moving anything. |
| Virtual items | [Missing Stick × 1](evidence/missing.png) displayed its group. [Unavailable Torch × 4](evidence/output.png) had no button. Only the missing ingredient opened the [Stick acquisition](evidence/book.png). Returning to Inventory preserved the working recipe, mode and real items. Placement removed the overlays and exposed four real torches. Removal restored the overlays. |
| Conflicts and unrelated output | Both an [incompatible stack](evidence/incompatible.png) and an [occupied required gap](evidence/extra.png) had red borders and remained removable. Removing the extra stack restored four torches. Coal alone normally produced four black dye. All eight clicks on the unavailable torch produced zero crafts. A [partial Gear recipe](evidence/same-output.png) matched another recipe with the same product and quantity. Clicking it also produced zero crafts. Restoring the stick allowed one collection of two gears. |
| Clear and native interaction | Clear removed both virtual cells after collection. Manually placing the remaining gold and collecting [two more gears](evidence/free.png) raised the craft count from one to two. The integrated book bounds passed all four configurations below. |

## Book and native slot hit areas

| Window | GUI scale | Measured cyan backing | Hover |
| --- | --- | --- | --- |
| 900 × 640 | 1.00 | 17 × 17 px | [View recipe](evidence/small.png) |
| 900 × 640 | 1.25 | 17 × 17 px | [View recipe](evidence/small125.png) |
| 1200 × 820 | 1.00 | 20 × 20 px | [View recipe](evidence/wide.png) |
| 1200 × 820 | 1.25 | 24 × 24 px | [View recipe](evidence/hover.png) |

The driver located the backing from the rendered pixels. At 900 × 640 the fitted form had the same dimensions at both GUI scales. The three inside points were the center, one pixel inside the left edge and one pixel above the bottom edge. Each opened Stick once with an empty cursor and once with [five sticks held](evidence/held.png). All 24 openings preserved five sticks in main, zero in craft and the selected torch recipe.

Outside the button, clicks with an empty cursor left the grid alone. Left clicks at the slot center, two pixels left of the backing and two pixels below it [placed five sticks](evidence/stack.png). A right click at the center [placed one](evidence/single.png) and left four in main. All 16 placements and 16 removals used normal inventory moves without navigation. These checks sample the edges with a mouse. Touch input and every individual border pixel were outside this run.

## Reproduction and scope

Run `tests/inventory/guided/run.sh` from the repository root with the [workspace prerequisites](../workspace/README.md). It uses loopback port 32756 and prints a temporary directory. Look for four boundary passes, the extended checks on the large client and a final `COMPLETE`.

XTest sent the actual clicks and keys. The probe registered test recipes, supplied stacks at controlled points and compared raw engine output with the native preview. It recorded the real lists, selection, recipe IDs and callback counts. It also submitted mixed, stale and absent book actions through the registered server field handlers and verified rejection. The probe never overrides prediction. An early run sent a placement click while the two gears were still in the native result list. The driver now checks the held result and allows the client time to receive it before clicking the destination. Both the final destination and the empty result list are required. Client clicks on empty output slots test ordinary collection attempts. No custom network packets or third-party prediction overrides were tested.

Fresh regressions passed for the [workspace](evidence/workspace.txt), [catalog](evidence/catalog.txt), [recipe book](evidence/book.txt), [planner](evidence/planner.txt) and [grid transactions](evidence/grid.txt). Catalog browsing used Crafting to keep its read-only stack checks. The book used a [real staged torch selection](evidence/book-server.txt), including Russian and 4K sessions. Grid tests used production prediction with and without Offhand. The planner checked 3,821 plans.

Lua parsing, Python compilation, shell syntax, English and Russian gettext checks and whitespace checks passed. Regenerating the panel and icon assets in a temporary directory reproduced all 55 generated files byte for byte. The original captures predate INV-10. The current driver expects the next craft to refill after collection. See the [INV-10 regression run](../completion/README.md#regressions).
