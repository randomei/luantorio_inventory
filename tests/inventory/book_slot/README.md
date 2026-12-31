# INV-01 · Book shortcut on a native crafting slot

[Approved interaction](../../../docs/architecture/inventory-concept.md#24-selecting-a-manual-recipe) · [Client driver](run.py) · [Fixture mod](inv01_probe/init.lua)

## Scope and layout

The disposable fixture selects the Minetest Game torch recipe. One coal lump is in `craft[2]` and five sticks are in `main[1]`. The missing stick in `craft[5]` is a visual prompt. This setup deliberately leaves the sticks in the hotbar so the player can exercise native placement. A small acquisition view shows one wood block producing four sticks. Back returns to the torch grid.

The form uses version 12, size 10.5 × 7.5. The 3 × 3 grid starts at (0.45, 1.80), with 1 × 1 slots at 1.25 spacing. The result is on the right, with a status label alongside and the native hotbar below.

**Proposed geometry for INV-09** — Draw the pink background and passive item image first, the native crafting list next, then a borderless book image button last. In slot-local units the button starts at (0.60, 0) and measures 0.40 × 0.40. This reserves 16% of the nominal area for navigation and leaves 84% for native interaction. Keep the missing-item tooltip on the slot and the “View recipe” tooltip on the button. Remove the button as soon as the slot fills. The unavailable result has no button.

During setup, coal alone produced a real four-unit black dye preview. The fixture's prediction callback suppresses outputs other than the selected torch. A pink overlay alone would leave an unintended native craft available. INV-09 still needs full recipe matching, including different recipes with identical output names.

## Verification

**Passed on 2026-12-27.** Across four configurations, 24 clicks on the book produced exactly 24 correct recipe openings and zero transfers. All 16 native placements and 16 corresponding removals succeeded without navigation. Eight unavailable-output clicks produced zero crafts. The Bash, Python, Lua and both gettext catalog checks passed.

Stock Luanti 5.18.1 Linux client and dedicated server, LuaJIT, Minetest Game release 38214, English client, software rendering on private KWin/Xwayland displays. The runner sends XTest pointer and keyboard events to the real client. Server snapshots include every nonempty slot in `main`, `craft`, `craftpreview` and `craftresult`, the working selection, current view and action counts. The [input transcript](evidence/results.txt) pairs click coordinates with the resulting checks. Each configuration uses a fresh player.

| Client window | GUI scale | Visible book square | Hover capture |
| --- | --- | --- | --- |
| 900 × 640 | 1.00 | 21 × 21 px | [View recipe](evidence/900x640-100.png) |
| 900 × 640 | 1.25 | 26 × 26 px | [View recipe](evidence/900x640-125.png) |
| 1200 × 820 | 1.00 | 21 × 21 px | [View recipe](evidence/1200x820-100.png) |
| 1200 × 820 | 1.25 | 26 × 26 px | [View recipe](evidence/1200x820-125.png) |

### Per-window input sequence

The driver measures the cyan button backing from a client capture. Inside points are the center, one pixel inward from the leftmost colored pixel and one pixel above the bottommost colored pixel. Outside points are the slot center, two pixels left of the backing and two pixels below it. These samples bracket the shared edges. They do not establish exact ownership of every rasterized border pixel.

| Input | Sticks in main / grid before → after | Observed behavior |
| --- | --- | --- |
| Hover the pink slot, then the book | 5 / 0 → 5 / 0 | [Missing 1 Stick](evidence/missing.png) changes to View recipe. |
| Click each inside point with an empty cursor and again with [five sticks held](evidence/held.png) | 5 / 0 → 5 / 0 | Six clicks, six [Stick views](evidence/book.png). Back leaves the torch selected. No inventory move fires. |
| Click outside with an empty cursor | 5 / 0 → 5 / 0 | No navigation and no stack to collect. |
| Pick up five sticks and left-click the center, left or lower outside point in separate trials | 5 / 0 → 0 / 5 | [Full stack placed](evidence/stack.png). No navigation. |
| Pick up five sticks and right-click the slot center | 5 / 0 → 4 / 1 | [One stick placed](evidence/single.png). No navigation. |
| Return the placed sticks to the source after each trial | 0 / 5 or 4 / 1 → 5 / 0 | [Pink slot and book restored](evidence/restored.png). |
| Click the unavailable output before and after the sequence | 5 / 0 → 5 / 0 | No craft, no result and no consumption. |

While a real stick is present, the button disappears and the native preview shows four torches. The coal count stays at one. The preview never becomes an owned output during these tests.

### Scope limits

Use the measured geometry as the starting point for the integrated screen. The held stack can visually obscure the small book. The tooltip still identifies the action. The button navigates even while holding a stack. Use the rest of the slot for placement. The driver closes and reopens the inventory after each occupied-cursor return, so retaining the client's transient cursor selection across views is outside this check.

Only the four combinations above are covered. Repeat the boundary checks when the final two-panel layout, artwork or scaling changes. Touch input, continuous drag across the icon, other display densities, Russian client layout, arbitrary recipes and live provider combinations remain untested here. This fixture has no catalog, toolbar, automatic recipe planner or production inventory replacement.

## Reproduce

From the repository root, use Bash, Luanti and luantiserver 5.18.1, Minetest Game, Python 3 with Pillow and python-xlib, and either Xvfb or KWin with Xwayland and dbus-run-session. The fixture replaces the test player's stacks and requires a disposable world. Run the wrapper only.

```sh
tests/inventory/book_slot/run.sh
```

Set `MTG_PATH` if Minetest Game is outside `~/.minetest/games/minetest_game`. Set `LUANTI_TEST_PORT` to an unused loopback port if 32745 is busy. The wrapper prints the fresh output directory with the world, server log, client logs, per-window PNGs and results. Expect four PASS lines and COMPLETE. The driver checks stack contents, view names, actions and presence of the button backing. Review the saved hover text and acquisition images visually. Color detection assumes the fixture palette and software renderer.

Offline checks from the same directory:

```sh
bash -n tests/inventory/book_slot/run.sh
python3 -m py_compile tests/inventory/book_slot/run.py
luac -p tests/inventory/book_slot/inv01_probe/init.lua
for catalog in tests/inventory/book_slot/inv01_probe/locale/*.po; do
    msgfmt --check -o /dev/null "$catalog"
done
```
