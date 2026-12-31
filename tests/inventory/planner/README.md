# INV-07 · Ingredient allocation and capacity

[Planner API](../../../docs/architecture/inventory.md#ingredient-planning) · [Runner](run.py) · [Server probe](inv07_probe/init.lua) · [Transcript](evidence/results.txt) · [Server events](evidence/server.txt)

## Acceptance results

Tested 2026-12-28 on Linux with stock Luanti 5.18.1 client and dedicated server, LuaJIT, Minetest Game release 38214, Luantorio, Inventory and the probe. The second world also enabled Luantorio Offhand. All 1,910 base plans and 1,911 Offhand plans passed.

| Criterion | Expected and observed |
| --- | --- |
| One read-only calculation | Passed. Selection and refill allowed partial coverage. Place and Max rejected shortages. Clear merged two of five and left three in the grid. Replacement required a full return and reported shortages even when blocked. Conflicts, stale refill and invalid recipes were rejected. No call changed the live lists or working selection. |
| Shaped, shapeless and overlapping inputs | Passed. Checked every indexed manual layout and its empty-supply shortages, including fixture recipes, 501 in base and 502 with Offhand. For each shape, Max and shortage counts matched independent enumeration for all 343 combinations of three supplies from zero through six. Broad and multi-group inputs left the only exact match available. Shapeless inputs already in cells 5 and 9 stayed there. |
| Stack identity, capacity and exclusions | Passed. Distinct serials stayed separate. Equal stacks combined. Worn tools retained wear and capped the batch at one. With full main, one recipe allowed six by quantity but only four with space to return displaced stock. Armor, virtual and offhand supplies never counted. With Offhand, the wrapped room check accepted a gear and a separate control insert reached the hand. The planner still returned zero gears to full main and blocked replacement. |
| Factory Wrench | Passed. One rod in cell 4 plus seven rods and three gears in main allowed two crafts. The proposal put two rods each in cells 4, 5 and 8 and two gears in cell 2. Main retained two rods and one gear. Also verified zero, one, redistribution from seven rods in a single cell, and a 99-craft cap with supplies for 100. |

## Reproduce

From the repository root run `tests/inventory/planner/run.sh`. The [display helper](../display.sh) and [stock client driver](../stock_client.py) create two successive disposable worlds on loopback port 32754. The runner prints the temporary output directory. Both runs should end with `PASS` for the world and `COMPLETE`.

The stock client joins and sends Up in the inventory form. The dedicated server probe seeds the real player lists between cases, checks all lists and a working selection sentinel around every call, and checks exact stack conservation and limits for each successful proposal. It compares each complete proposed grid's native `core.get_craft_result` with the indexed output. No native inventory action or craft callback fired.

Armor and virtual lists and the future guided selection were stand-ins. Offhand used the actual add-on. INV-07 adds no visible controls. These tests cover proposals only. Mutation, rollback and guided UI interactions belong to subsequent tasks.
