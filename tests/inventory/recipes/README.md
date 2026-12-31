# INV-05 · Acquisition and usage indexes

[Recipe API](../../../docs/architecture/inventory.md#recipe-indexes) · [Server checks](inv05_probe/init.lua) · [Client checks](run.py) · [Transcript](evidence/results.txt) · [Server events](evidence/server.txt)

## Acceptance results

Tested 2026-12-27 on stock Luanti 5.18.1 Linux clients and dedicated servers with LuaJIT, Minetest Game release 38214, Luantorio, Warfare and the disposable fixture. Two fresh SQLite worlds each indexed **776 recipes**. Both runs produced the same digest of sorted recipe IDs. The totals include fixture registrations.

| Criterion | Result | Observed behavior |
| --- | --- | --- |
| Stable identity and native recipes | Passed | Three recipes producing two of the same item had distinct IDs. A width-three recipe retained slots 2, 4, 5 and 8, its replacement and aliased result. The other recipes used width two and a late shapeless registration. Repeated inputs and overlapping group membership produced one use per recipe. |
| Live registrations | Passed | All 13 industrial families matched counts derived from the registries. The probe checked the effective Crusher, Sawmill and Electric Smelter lookups and unique ordered alternatives for the two-input machines. Unified Inventory was absent. |
| Machines and products | Passed | The Sawmill converted one tree into six planks, sawdust and bark at 180 FE. One ID linked all three products. Warfare's Constructor entry matched one Brass Ingot for four Bullet Casings at 120 FE. The fixture Fermenter used three solids and 4 L Water to make only 2 L Ethanol at 320 FE. Both ingredient paths reached that record. |
| Reverse links and lifetime | Passed | For each record the probe checked a single reverse link from each concrete ingredient and each solid or fluid product. The raw fixture item had zero acquisitions and four uses. Mutating query results left the index intact. Source snapshots and IDs stayed unchanged during 15 client samples. Each server logged a single build. |

The cooking fixture registered a 4.5-second recipe producing three items. Luanti exposed 4 seconds in the recipe list and the Electric Smelter returned 160 FE. The test checks those live values. All seven Fluid Filler directions matched the machine's recipe callback, signed tank change, cost and saved work signature. River Water supported draining only.

| Source | Count | Source | Count | Source | Count |
| --- | ---: | --- | ---: | --- | ---: |
| Manual | 502 | Furnace cooking | 28 | Forging | 9 |
| Constructing | 36 | Crushing | 97 | Electric smelting | 33 |
| Sieving | 11 | Sawing | 10 | Coking | 1 |
| Alloying | 19 | Assembling | 14 | Refractory | 6 |
| Fermenting | 3 | Filling | 3 | Draining | 4 |

## Scope and reproduction

Run `tests/inventory/recipes/run.sh` from the repository root using the [catalog runner prerequisites](../catalog/README.md). The default loopback port is 32751. The runner prints its temporary directory. XTest drives a 1200 × 820 stock client on a private display. The first server receives two sessions under the same name. The second server receives a new session. In each session the client opens Inventory, browses to page two, switches to Crafting, advances to page three, closes and reopens the inventory. The probe compares native and industrial registries against the snapshot taken before indexing. Screens and machine execution are outside the index checks. Recipe-book presentation belongs to INV-06.

The [INV-04 catalog regression](../catalog/README.md) also passed in English and Russian, including reconnect, with 766 recipes in its separate world without Warfare. Lua parsing, Python compilation, shell syntax, English and Russian gettext checks and `git diff --check` passed.

## Digging recipes

The 2026-12-29 [Luanti 5.18.1 integration run](evidence/digging.txt) indexed 819 recipes including 43 digging records with Luantorio and Warfare. The fixture checked ore lumps, four clay lumps per clay node, flint at 1 in 16, acquisition and usage links, reconnect and stable IDs across cold starts. The original 776 recipes belong to the other families.

The [standalone runner](../standalone/run.py) indexed 32 digging recipes on MTG and rejected manual Max for Iron Lump. Its server probe also checked tool conditions, competing rolls, fallback, self-drops and the guaranteed cutoff in a synthetic drop table. The [book runner](../book/run.py) followed [Lead Lump](../book/evidence/digging.png) to Lead Ore and back through Uses, exercised hover previews and opened [Flint](../book/evidence/digging-chance.png) on stock clients at 1500 × 1030 and 3840 × 2160 in English and 900 × 640 in Russian.
