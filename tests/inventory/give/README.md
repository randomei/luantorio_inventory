# Inventory catalog privileges

[Architecture](../../../docs/architecture/inventory.md#shared-catalog) · [Client transcript](evidence/results.txt) · [Server samples and grants](evidence/server.txt)

Passed on 2026-12-29 with a stock Luanti 5.18.1 Linux client and dedicated server, LuaJIT, Minetest Game release 38214 and Luantorio Offhand. The English client ran at 1200 × 820 with GUI scale 1.25 on a private KWin/Xwayland display.

| Scenario | Observed result |
|---|---|
| Neither privilege | A click on Torch moved the coal and stick into the grid and produced the native four-torch preview. |
| Live grant of `give` | On the same published view, clicking Torch added 99 torches. A cooking-only fixture item with a custom limit added 17. Both clicks stayed on Inventory. |
| Live revocation of `give` | The same cooking item opened Crafting on the next click. The view marker had not changed between rendering Inventory and revocation. |
| `creative` alone | An Iron Pickaxe click [added one tool](evidence/granted.png). |
| Crafting | With each privilege separately, catalog clicks selected the requested entry in the book and left stack totals unchanged. |
| Both privileges | With 31 full stone stacks and space for one torch, the click [showed a message](evidence/full.png) and left the count at 98. With 11 torches in Offhand and main empty, a click filled Offhand to 99 and put 11 in main. A second click brought main to 110. |
| Grid and validation | After initial preparation, every sample retained the same working selection, nine exact crafting stacks and four-torch preview. The server rejected a stale replay, unknown item index and mixed tab and catalog action. |

The [guided crafting regression](evidence/guided.txt) passed the large English scenario, including ordinary recipe selection, manual moves and collection. The [provider regression](evidence/providers.txt) passed in English and Russian, including the English creative player's catalog click from Mods into Crafting. The new capacity message was inspected in English. Both translation catalogs passed `msgfmt --check`. Lua, shell and Python syntax checks passed.

Run [run.sh](run.sh) with the [shared client driver](../stock_client.py) dependencies. It creates a disposable SQLite world on loopback. The [probe](invgive_probe/init.lua) seeds supplies, changes privileges and capacity on Down, samples on Up and submits the invalid actions directly to the receive-fields chain. The [driver](run.py) uses native client clicks for all successful actions. These checks cover stock inventory insertion with Offhand enabled. They do not simulate third-party overrides that accept only part of a stack after reporting enough room.
