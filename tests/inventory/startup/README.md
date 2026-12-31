# INV-02 · Startup, ownership and sessions

[Architecture](../../../docs/architecture/inventory.md) · [Runner](run.py) · [Page provider](inv02_pages/init.lua) · [Test output](evidence/results.txt) · [Server events](evidence/server.txt)

**Passed on 2026-12-27.** Stock Linux Luanti 5.18.1 clients and dedicated server with LuaJIT, Minetest Game release 38214, Luantorio, English at 1100 × 780 and GUI scale 1.0, private KWin/Xwayland with software rendering. All worlds were disposable and used SQLite.

| Acceptance criterion | Evidence |
| --- | --- |
| Startup and rollback | MTG, Luantorio, the inventory add-on and a test page provider started without armor, offhand or character mods. After disconnect and a full server restart with the inventory add-on removed, SFINV still rendered the provider. Five sticks, a pickaxe with wear 1234 and custom metadata, and coal in the crafting grid survived. A native move preserved the exact pickaxe in slot 3. [Disabled run](evidence/disabled.png) |
| Conflicting providers | Separate worlds loaded the actual Unified Inventory release 38359 and i3 release 38626 alongside the add-on. Each server exited nonzero with both inventory names and a one-provider remedy. Standard SFINV retained its crafting page, MTG recipe guide and both test pages. |
| Single dispatch and rejection | While enabled, five real Count clicks produced five increments. Three enters, one leave and one close were observed. Provider refreshes retained context. Server-side submissions with invalid, hidden or remapped targets, missing, wrong or mixed markers, previous renders, closed views and another player's marker were rejected. A cross-player context could not replace the displayed form. |
| Connection isolation | [Owner reopened A at Count 1](evidence/reopened.png) and reached 2 while [Guest changed B to 1](evidence/guest.png). Owner switched to B and reached 3. After scheduling a six-second job, Owner disconnected and [rejoined at the default page](evidence/rejoined.png) about one second later. The previous submission was rejected. The old callback never ran, live callbacks ran once per join and Guest continued to 2. |

## Test boundaries

The A and B pages are test fixtures. Native tab, button, Escape, reopen, reconnect and stack-move events use XTest on real client windows. The provider also submits malformed and replayed fields directly through the registered server callback chain with real connected players. The checks compare page, context counters and published formspec before and after each rejection. These negative cases are server integration checks. No external packets were generated for them.

This run covers SFINV's normal publication path. It does not claim compatibility with arbitrary page layouts or direct inventory replacements. These original captures predate INV-03. The current runner reaches the fixture pages via Mods when enabled. The [workspace report](../workspace/README.md) includes the regression run. The [INV-13 runner](../providers/README.md) covers the embedded pages. The startup driver now clicks the grouped page rows and provider arrows when enabled.

## Reproduce

From the repository root, use Bash, Luanti and luantiserver 5.18.1, MTG, Python 3, Pillow, python-xlib and Xvfb or KWin/Xwayland with dbus-run-session. The conflict matrix uses the installed mods. Override `UNIFIED_INVENTORY_PATH` and `I3_PATH` if they are outside the sibling mods directory. Set `MTG_PATH` for a non-default game path and `LUANTI_TEST_PORT` to change the loopback port from 32747.

```sh
tests/inventory/startup/run.sh
```

The runner prints the disposable directory containing the worlds, logs and screenshots. Expect both named conflicts, the session and restoration passes, and COMPLETE. The test provider seeds inventories only in the enabled fixture. Never install it in a real world.

Offline checks passed for the launchers, driver, Lua files and English and Russian catalogs. The shared display launcher also passed the full [INV-01 regression matrix](../book_slot/README.md).

```sh
for f in tests/inventory/{display,book_slot/run,startup/run}.sh; do bash -n "$f"; done
python3 -m py_compile tests/inventory/startup/run.py
for path in . tests/inventory/startup/inv02_pages; do
    luac -p "$path/init.lua"
    for po in "$path"/locale/*.po; do msgfmt --check -o /dev/null "$po"; done
done
```
