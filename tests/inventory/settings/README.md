# INV-14 · Settings through SFINV

[Inventory routing](../../../docs/architecture/inventory.md#sfinv-provider-pages) · [MTG preference API](https://github.com/randomei/luantorio/blob/main/docs/architecture/character.md#first-person-body-preference) · [Client transcript](evidence/settings.txt) · [Server samples](evidence/server.txt)

Passed on 2026-12-29 with stock Luanti 5.18.1 Linux clients and dedicated servers, LuaJIT and Minetest Game release 38214. The settings fixture used four disposable SQLite worlds on loopback and a private software-rendered KWin/Xwayland display. Character checks used 1200 × 820 at GUI scale 1.25.

## Character and settings

| Check | Observed result |
| --- | --- |
| Navigation | [Inventory, Crafting and Settings](evidence/inventory.png) divide the left panel equally. [Settings](evidence/directory.png) groups SFINV pages. The former Mods directory retains its internal ID. No fourth tab appears. |
| Shared page | Character Tools registered one page. Both [stock SFINV](evidence/sfinv.png) and Luantorio Inventory in [English](evidence/on.png) and [Russian](evidence/character-ru.png) showed the checkbox with no player inventory rows. The embedded page kept the catalog. |
| Visibility | After a native checkbox click, the [checked page](evidence/on.png) matched the [visible body](evidence/visible.png). The command handler changed it to [unchecked](evidence/off.png) and the [hidden body with native wield](evidence/hidden.png). Each sample checked the MTG getter, requested Core visibility and the first-person flags on the torso and both legs. |
| Synchronization and validation | Both directions worked through the checkbox and the registered `/mtgbodyfp` handler. Invalid boolean input, a submission with quit and a stale checkbox replay left the preference intact. A read-only formspec inspection left the displayed control usable. |
| Persistence | The same player [reconnected with the saved choice](evidence/rejoin.png) in both interfaces. A second player started with the server default. The [Offhand dropdown](evidence/shortcut.png) retained Disabled after reconnect. |
| Isolation | The initial nine torches, coal, stick and native four-torch preview survived all samples. Searching on Character and using Return [preserved the query and grid](evidence/preserved.png). |
| Absent providers | Without the [MTG pack](evidence/no-pack.png) or [Character Tools](evidence/no-adapter.png), Character was absent from SFINV and Settings. Offhand remained available. |

The [driver](run.py) used native XTest clicks for tabs, Return and checkbox changes. The [probe](inv14_probe/init.lua) invoked the registered chat command handler on Down, checked malformed events directly and sent the six Offhand choices through the receive-fields chain. The provider regression separately exercised the actual dropdown. The settings fixture tested reconnects within a running server. It did not restart that server or enter commands through the chat editor.

## Regression checks

- [Workspace](evidence/workspace.txt) passed five configurations with native crafting, Trash, navigation and an empty Settings directory.
- [Provider pages](evidence/providers.txt) passed with Offhand, 3d Armor and a multi-page fixture, including standalone Return and isolation from catalog fields.
- [Catalog](evidence/catalog.txt) passed English and Russian search, category, page and selection checks across the three tabs and reconnect.
- [Recipe book](evidence/book.txt) passed English, Russian and 4K scenarios, including Settings routing and history.
- [Startup](evidence/startup.txt) passed conflict checks, two clients, rejoin and a restart without the inventory add-on.

Lua syntax, Python compilation, shell syntax, English and Russian gettext catalogs and the offline Character Tools pose verifier passed. An offline Lua stub checked that the adapter loads without SFINV and registers the page with SFINV when specialized tools are disabled.

## Reproduction

Run [run.sh](run.sh) from the repository root with the [workspace dependencies](../workspace/README.md#reproduce). The settings runner uses loopback port 32761 by default and prints its temporary output directory. Set `INV14_CASE` to `sfinv`, `inventory`, `no-pack` or `no-adapter` to isolate a world. Run the sibling workspace, providers, catalog, book and startup scripts separately for the regressions.
