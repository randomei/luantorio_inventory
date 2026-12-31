# INV-10 and INV-11 · Craft completion and session reset

[Architecture](../../../docs/architecture/inventory.md#preparation-controls-and-craft-completion) · [Client transcript](evidence/results.txt) · [Server events and stacks](evidence/server.txt)

Passed on 2026-12-28 with stock Luanti 5.18.1 Linux clients and dedicated server, LuaJIT, Minetest Game release 38214 and Luantorio. The new scenarios used the English client at 1200 × 820 with GUI scale 1.25 on a private software-rendered KWin/Xwayland display.

## Refresh recipe

The initial display session ended after reconnect during the server restart. Restart and disconnect checks passed separately on a copy of the same disposable world.

The English Luanti 5.18.1 client at 1920 × 1080 and GUI scale 1.0 showed the button only when ingredients were missing. With copper available for a different recipe, Refresh kept the selected gold and sticks recipe. It moved one available stick and [kept the second hint and button visible](evidence/refresh-partial.png). After another stick arrived, [Refresh completed the grid and disappeared](evidence/refresh-complete.png). A conflicting copper ingot blocked the operation with no stack changes. Free crafting had no refresh button.

## INV-10 · Acceptance results

| Check | Observed result |
|---|---|
| Inventory Max | Stayed visible and disabled with a [valid free preview](evidence/free.png), [invalid selection](evidence/invalid.png), [conflict](evidence/conflict.png) or [shortage](evidence/short.png). With one gold ingot in the grid and two sticks in main, [Max offered one craft](evidence/combined.png) even though the grid still showed two missing cells. |
| Crafting actions | Cooking and constructing hid both buttons. [Place Recipe and Max](evidence/enabled.png) used the displayed manual alternative. Place Recipe returned the copper to main and placed one gold ingot and two sticks. The other alternative used one copper. With a [shortage](evidence/missing.png), Place Recipe opened Inventory with [all virtual inputs](evidence/virtual.png) or [one real ingot and two virtual sticks](evidence/partial.png). Neither produced a preview or enabled Max. A [blocked return](evidence/blocked.png) disabled both buttons, including [when ingredients were also missing](evidence/both.png). Uses still worked. |
| Availability and stale submissions | Main-only and grid edits updated the buttons. The probe submitted mixed fields, removed supplies between render and click, then replayed the old marker for both book actions and Inventory Max. All three kept the tab, selection and grid intact with zero additional moves. |
| Ordinary replenishment | A normal click produced two gears and replenished one operation. One Shift-click completed three operations, delivered six gears and left one gold and one stick in a partial refill. [The bucket recipe](evidence/placed-12.png) returned one empty bucket and prepared the next water bucket and sand. Clear, recipe replacement, switching to Max and disconnect each neutralized the pending refill. |
| Finite Max | Both paths prepared [three crafts](evidence/batch.png) from three gold and six sticks. After taking one, extra supplies in main did not increase the two remaining crafts. Adding one extra set directly to the grid and Shift-clicking yielded four gears and [left that extra set in free crafting](evidence/leftovers.png). A fresh book batch completed all three by Shift-click. A one-craft batch ended after a normal click. |

The server log records craft 12 with the empty bucket already in the grid and the result list empty. Both refill moves saw the blank in the native result list. During development, replacing the formspec while the result was held could lose the first destination click. Automatic Inventory redraw now waits for the result to leave the cursor and allows 120 ms for the mouse gesture to finish. The driver asserts delivery after one destination click.

## INV-11 · Session reset

Closing and reopening Inventory kept the selection and two remaining crafts. Disconnecting from Crafting and reconnecting as the same player opened Inventory with no working selection, book, catalog selection or search text. A second batch with two remaining crafts survived a clean server restart only as real items. Both joins preserved main and craft slot for slot, showed the native two-gear preview and disabled Max. The test mod alone saved expected stacks for comparison.

## Reproduction and scope

Run `tests/inventory/completion/run.sh` from the repository root with the [workspace prerequisites](../workspace/README.md) and loopback port 32757 available. The [driver](run.py) starts four client sessions against one disposable SQLite world, restarting the server after the second. Look for `PASS first`, `PASS reconnect`, `PASS restart`, `PASS cancelled` and the final `COMPLETE`.

XTest sent the actual clicks, Shift-clicks, searches and close/reopen keys. The [server probe](inv10_probe/init.lua) registered test recipes, supplied stacks, sampled live lists and submitted the stale fields through the server handlers. For phases 20–23 it delayed the next session job by 650 ms or 2 seconds to make interruptions repeatable. It invoked the production grid transactions for Clear, replacement and Max. The fourth interruption disconnected a real client and checked the grid again after the deadline. The normal craft checks used the production timing.

No abrupt crash, touch input, additional resolutions or Russian visuals for the new controls were exercised.

## Regressions

- [Planner](evidence/planner.txt) passed 3,821 plans across base and Offhand configurations.
- [Grid](evidence/grid.txt) passed including permission vetoes, write rollback, Clear, free crafting and reconnect.
- [Guided crafting](evidence/guided.txt) passed the large English scenario with automatic refill, recipe preference and book hit areas.
- [Recipe book](evidence/book.txt) passed the English scenario. The server [rendered 773 recipes](evidence/book-render.txt).

Offline checks passed for Lua parsing, Python compilation, shell syntax, English and Russian gettext catalogs, local document links and whitespace. Regenerating all 30 panel textures in a temporary directory reproduced the installed PNGs byte for byte.
