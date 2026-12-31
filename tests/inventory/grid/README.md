# INV-08 · Grid commits, Clear and replacement

[Contract](../../../docs/architecture/inventory.md#grid-commits) · [Server probe](inv08_probe/init.lua) · [Client driver](run.py) · [Transcript](evidence/results.txt) · [Server events](evidence/server.txt)

The [INV-09 regression](../guided/evidence/grid.txt) uses the production prediction guard. The original run below used a probe callback.

Tested 2026-12-28 on stock Luanti 5.18.1 Linux clients and dedicated servers with LuaJIT, Minetest Game release 38214, Luantorio and Inventory. Both disposable SQLite worlds passed all 12 checks each. The first used the English client. The second used Russian and the real Luantorio Offhand add-on. Both used a private KWin/Xwayland display at 1200 × 820 and GUI scale 1.0.

## Acceptance results

| Criterion | Expected and observed |
| --- | --- |
| Guarded transactions | Passed. Stale metadata, view, recipe, mode, same-name reconnect, mixed fields, replay, nested commits and an unexpected native output were rejected. A callback's independent input change survived the rejection. A partial allowance and an exception stopped the batch. The second write threw before storing, threw after storing or silently skipped the write. Each case restored both lists, retained the selection and sent no observer events. A fresh attempt succeeded. |
| Clear | Passed. With [full main and five coal](evidence/full.png), Clear cancelled the selection, [kept all five and restored the dye preview](evidence/full-cleared.png). With space for two, [three stayed in the grid](evidence/partial-cleared.png). No drops appeared. [Native collection](evidence/collected.png) consumed one coal and delivered four dye. In free mode a veto retired the old marker. A [fresh click](evidence/free.png) returned the two remaining coal and emptied the grid. |
| Replacement and reuse | Passed. Space for four of five old coal blocked replacement even with all new supplies available. The old selection, mode, missing tool and exact lists survived. With space for five a veto still blocked replacement. A permitted retry returned all five and prepared one Factory Wrench. Same-recipe reuse preserved compatible inputs without redundant moves. |
| Exact conservation | Passed. Verified each successful preparation by matching real units across main and craft, including a pick with wear 1234 and custom serials A and B on coal. No craft callback fired during preparation and the result list stayed empty. With [Offhand routing enabled](evidence/partial-offhand-ru.png), the wrapped room check saw hand capacity even when main was full. The hand retained exactly three coal. |

The Max test committed four moves of two items each. The first observer saw the completed grid and new selection, then threw once. Later notifications still matched the four permissions. The two warnings per world in the server log are deliberate permission and observer faults.

## Scope and reproduction

Run `tests/inventory/grid/run.sh` from the repository root with the [workspace prerequisites](../workspace/README.md). The runner uses loopback port 32755 and prints its temporary output directory. Both worlds must reach `COMPLETE` after disconnect and reconnect.

The server probe calls the production staging and commit functions for selection, refill, replacement, placement and Max. It injects write faults synchronously in the disposable world and restores the original setter. Only the probe hides the unrelated dye preview while the partial test recipe is selected. Prediction can occur before SFINV establishes a context on rejoin. The stock client clicks the actual Clear button and collects the restored native result. Guided selection, overlay rendering and completion controls remain INV-09 and INV-10 work.

The [workspace regression](evidence/workspace.txt) passed all five configurations with `tests/inventory/workspace/run.sh`. The [planner regression](evidence/planner.txt) passed 3,821 plans with `tests/inventory/planner/run.sh`. Lua parsing, both gettext catalogs, Python compilation and shell syntax checks passed. No process crash or simultaneous failure of the rollback writer was simulated.
