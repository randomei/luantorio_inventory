# Inventory quick access

[Public API](../../../API.md#quick-access) · [Architecture](../../../docs/architecture/inventory.md#quick-access) · [Runner](run.py) · [Server probe](invquick_probe/init.lua) · [Results](evidence/results.txt)

Stock Luanti 5.18.1 clients and dedicated server with MTG, standalone inventory, disposable world, English and Russian at 1920 × 1080 and GUI scale 1.0. Time progression was frozen for exact clock assertions.

- Both clients exercised neither permission, each permission individually and both together. The server changed privileges while the form was open. The buttons followed the new privileges and only appeared on Inventory.
- The [gift](evidence/grant.png) granted `give` and [turned amber](evidence/active.png). Clicking again revoked it. The tooltip switched to revoke in [English](evidence/revoke.png) and [Russian](evidence/revoke-ru.png).
- The sun changed the world clock from 12000 to 6000. See the [English](evidence/morning.png) and [Russian](evidence/morning-ru.png) tooltips.
- An independent button registered through the public API ran once. A second set of 13 buttons exercised More, the last shortcut and wrapping back to the first page. A stale toggle after an external grant preserved the newly granted privilege. Duplicate, incomplete and late definitions were rejected. The server probe submitted hidden, mixed, replayed and permission-revoked actions through the receive-fields handlers. The craft grid stayed empty and players retained interact.
- The [privileged catalog regression](evidence/give.txt) covered give and creative, grid preservation, Crafting navigation and inventory capacity.

Run `tests/inventory/quick/run.sh` and `tests/inventory/give/run.sh` from the Luantorio root with the [client prerequisites](../release/README.md).
