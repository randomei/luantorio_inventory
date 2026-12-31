# Ore Info pages

[API](../../../API.md#info-pages) · [Architecture](../../../docs/architecture/inventory.md) · [Probe](invinfo_probe/init.lua) · [Client driver](run.py) · [Transcript](evidence/results.txt)

Stock Luanti 5.18.1 Linux clients and dedicated servers, MTG release 38214, private displays at 1920 × 1080 and GUI scale 1.0. Run `tests/inventory/info/run.sh` from the Luantorio root with the [inventory test prerequisites](../release/README.md). Each scenario uses a separate disposable world.

| World | Verified in the client and on the server |
| --- | --- |
| v7, English, Luantorio | Eight MTG and eight Luantorio deposits. [Iron Ore](evidence/iron.png) spans Y −128 to −31000. [Individual bands](evidence/depth.png) start at −128 and −256. [Lead Ore](evidence/lead.png) spans −16 to −2048. |
| v6, Russian, standalone | Eight MTG deposits. [Iron Ore](evidence/iron-v6.png) spans Y 0 to −31000. The [tooltip](evidence/depth-v6.png) also shows the overlapping band from −64 to −31000. Both generators show the separate Y 1025 to 31000 band. |
| v7 with noores, Luantorio | Zero automatic ore pages. The catalog still opens Iron Ore. |
| Singlenode, standalone | Zero automatic ore pages despite MTG registering its standard deposits. |

The probe checked the host, depth details, minimum tool and drop links for every enabled deposit, plus duplicate, invalid and late registration, missing deposit handling and copy isolation. The client followed Stone, [Stone Pickaxe](evidence/tools.png) and Iron Lump, navigated Back and Forward, and returned through the digging diagram. Mese Block opened Natural generation first. The arrows visited an independent provider's Info page, the manual recipe and the provider page again. The grid stayed empty and Info pages had no preparation controls.

The test checks registered generation settings and displayed values. It does not sample generated ore density. The v6 server logged missing biome warnings for grassland, deciduous forest and savanna. All four scenarios completed.
