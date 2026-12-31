# INV-15 · Integrated inventory acceptance

[Player guide](../../../README.md) · [Architecture](../../../docs/architecture/inventory.md) · [Concept §8](../../../docs/architecture/inventory-concept.md#8-interface-invariants-and-acceptance-scenarios)

## Environment

Tested 2026-12-29 with stock Linux Luanti 5.18.1 clients and dedicated servers, LuaJIT 2.1.1795877850 and Minetest Game release 38214. The tests used loopback networking, disposable SQLite worlds, private KWin/Xwayland displays, software rendering and XTest keyboard and mouse events. These are fresh integration runs. The scenario-specific worlds vary the installed providers, recipes and supplies to exercise incompatible configurations and controlled failures.

The [combined driver](run.py) loads Luantorio, Inventory, Warfare, Offhand, Character Core, the MTG pack, Character Tools, the character armor adapter and 3d Armor release 37711 with `3d_armor`, `3d_armor_sfinv`, `armor_steel`, `armor_bronze` and `shields`. Its [probe](inv15_probe/init.lua) registers no extra items. Other drivers use small fixture mods, so totals differ. Conflict worlds use the installed i3 release 38626 and Unified Inventory release 38359 separately.

## Acceptance matrix

All 21 scenarios passed. Numbers follow concept revision 1.4. The runner links identify the exact test and the result links open the recorded transcripts. The [server events](evidence/server.txt) include callback, inventory, renderer and replay assertions.

| # | Scenario and runner | Observed result |
| ---: | --- | --- |
| 1 | [No equipment providers](../equipment/run.py) | Both [armor](evidence/requires-armor.png) and [Offhand](evidence/requires-hand.png) identified the required mod on hover. Attempts to place a pickaxe left it in main. [Results](evidence/equipment.txt) |
| 2 | [Partial recipe](../guided/run.py) | Coal moved to slot 1. The missing stick in slot 4 and the four torches were [virtual](evidence/partial.png). Clicking the output produced no craft. [Results](evidence/guided.txt) |
| 3 | [Book shortcut](../guided/run.py) | Six opens per configuration, with and without a held stack. Every open selected Stick and retained the torch recipe, ordinary mode and exact stacks. [Results](evidence/guided.txt) |
| 4 | [Adjacent native placement](../guided/run.py) | Center, left of the icon, below it and right-click single placement worked. The [real stack](evidence/stack.png) replaced the placeholder and icon. Removing it restored both. [Results](evidence/guided.txt) |
| 5 | [Conflicting recipe](../guided/run.py) | Coal alone matched four black dye but the selection suppressed collection. [Wrong inputs](evidence/incompatible.png) and occupied gaps were highlighted. Another recipe yielding the same gear also stayed blocked. [Results](evidence/guided.txt) |
| 6 | [Disabled Inventory Max](../completion/run.py) | Clicks without a selection, with a conflicting fourth cell and with missing sticks left stacks, mode and craft count unchanged. [Results](evidence/completion.txt) |
| 7 | [Exactly one craft](../completion/run.py) | One gold ingot in the grid and two sticks in main enabled Max with [batch size one](evidence/combined.png). [Results](evidence/completion.txt) |
| 8 | [Proportional preparation](../completion/run.py) | Three gold and six sticks prepared [three stacks of three](evidence/batch.png) without a new craft. The [planner](../planner/run.py) also checked a 99-unit cap and nonstackable tools. [Batch](evidence/completion.txt) · [Limits](evidence/planner.txt) |
| 9 | [Finite batch](../completion/run.py) | One collection left two crafts. Adding supplies caused no refill. Shift-collect stopped at the remaining count and returned to free mode with surplus intact. [Results](evidence/completion.txt) |
| 10 | [Ordinary collection](../completion/run.py) | The next complete set replenished. Repeated collection with limited supplies left a partial grid. A water bucket replacement returned to main. [Results](evidence/completion.txt) |
| 11 | [Clear with a full inventory](../grid/run.py) | With no space, all five coal stayed in the grid. With two free units, [three stayed](evidence/partial-cleared.png). Clear removed selection and restored native prediction. [Results](evidence/grid.txt) |
| 12 | [Blocked replacement](../guided/run.py) | Selecting Gear with full main opened its book entry. Returning showed the original coal, missing stick, mode and selection. [Results](evidence/guided.txt) |
| 13 | [Virtual manual recipe](../book/run.py) | Browsing preserved a real staged torch selection, all four native lists and wield index. The server rendered 773 acquisition diagrams in a separate context. [Results](evidence/book.txt) |
| 14 | [Reverse recipe hover](../book/run.py) | [Manual](evidence/hover-manual.png) and [Constructor](evidence/hover-constructing.png) routes to Gear showed distinct inputs, quantities and costs. Hover preserved state. Clicking opened the exact recipe ID. [Results](evidence/book.txt) |
| 15 | [Uses](../book/run.py) | Title, input and reverse-tile branches changed the selected item and usage focus. Back and Forward restored the recipe and usage page. Grid checks held throughout. [Results](evidence/book.txt) |
| 16 | [Disabled book actions](../completion/run.py) | [Shortage](evidence/missing.png), [blocked grid](evidence/blocked.png) and [both reasons](evidence/both.png) appeared on hover. Disabled clicks caused zero moves. The server also rejected stale supplies. [Results](evidence/completion.txt) |
| 17 | [Successful book actions](../completion/run.py) | Place Recipe returned to Inventory in ordinary mode and replenished. Book Max prepared three crafts and returned to free mode on exhaustion. [Results](evidence/completion.txt) |
| 18 | [Preserve working grid](../providers/run.py) | Both tabs, provider refreshes and Return preserved the working torch recipe, actual grid and four-torch preview. [Provider results](evidence/providers.txt) · [Book results](evidence/book.txt) |
| 19 | [SFINV compatibility](../providers/run.py) | Offhand and armor controls, grouped [embedded pages](evidence/embedded.png) and a [standalone form](evidence/standalone-ru.png) worked. Return restored the provider highlight and query. [Results](evidence/providers.txt) |
| 20 | [Inventory conflicts](../startup/run.py) | Both competing replacements independently stopped startup, named the conflict and requested one replacement. [Results](evidence/startup.txt) |
| 21 | [Reconnect and restart](../completion/run.py) | Both restored six real ingredients from a two-craft remainder. Selection, mode, book history and catalog selection reset. A queued refill did not run on the next connection. [Results](evidence/completion.txt) |

## Integration and lifecycle

- [Two clients and add-on removal](evidence/startup.txt) exercised separate page counters, cross-player form rejection, stale markers and a six-second delayed callback. The owner rejoined before its deadline. The old job never ran and the guest continued using the original page. After a restart without Inventory, [stock SFINV](evidence/sfinv.png) dispatched the provider action. A native move preserved a pickaxe with wear 1234 and custom metadata.
- [Equipment](evidence/equipment.txt) covered the combined setup, individual providers, character pack alone and no providers. [Settings](evidence/settings.txt) covered the Character toggle with stock SFINV and Inventory, persistence, missing dependencies and all six Offhand choices. [Grant tests](evidence/give.txt) checked privilege changes and insufficient space.
- [Native workspace](evidence/workspace.txt) covered Shift transfers, splitting, replacements and Trash including a veto. [Catalog](evidence/catalog.txt) covered bilingual search, the provider filter and reconnect. [Filter & Sort](evidence/options.txt) exercised two connected players, inventory changes, paging and isolation. [Recipe indexing](evidence/recipes.txt) returned the same IDs on two cold starts. The [offline allocator](../options/verify.lua) matched [34,568 independent cases](evidence/allocations.txt).
- The server fixtures set initial stocks and inject invalid submissions through registered callbacks. The completion fixture widens the scheduling window for interruption tests. Those checks verify server guards. Native clicks, key presses and pointer hover come from the client drivers.

## Visual review

The [combined client run](evidence/release.txt) exercised both languages in each row. Each session opened Filter & Sort, selected Category and Reverse, reset the menu, selected a partial torch recipe, opened its missing ingredient, inspected Settings, returned and placed a real stick beside the icon. The client saw a four-torch preview and the probe checked the original recipe ID. These observations supplement the input and state assertions above.

| Window | GUI scale | Visual observations |
| --- | ---: | --- |
| 900 × 640 | 1.25 | [English catalog](evidence/640-en.png) retained six columns and seven rows. The [Russian menu](evidence/640-ru.png) fits the title, close icon, sort selector and reverse label. Clear and the tabs have little spare space. The [hotbar](evidence/hotbar-ru.png) separates all eight stacks from the upper rows. |
| 1200 × 820 | 1.25 | The [book button](evidence/820-en.png) sits in the upper-right of the missing cell. The [Settings directory](evidence/820-ru.png) shows 3d Armor, Offhand and Character with the query intact. The [equipped model](evidence/equipped.png) displays armor and shield. Standalone Return is visible below the original list. |
| 1920 × 1080 | 1.00 | The item heading remains localized in [English](evidence/title-en.png) and [Russian](evidence/title-ru.png). Hover shows Stone and `default:stone` on separate lines, leaving Uses clear. The same check passed with a translated fixture item and no acquisition recipe. |
| 2560 × 1440 | 1.25 | The [placed stick and result](evidence/1440-en.png) use normal borders. The [Russian sort menu](evidence/1440-ru.png) has clear spacing around the controls. |
| 3840 × 2160 | 1.66 | [Full catalog](evidence/2160-en.png) and [Russian working grid](evidence/2160-ru.png) retain the three tabs and 42 catalog cells. The [manual preview](evidence/hover-4k.png) shows the shaped inputs and result. |

[Font measurements](evidence/fonts.txt) checked bright glyph bounds in both languages. Additional checks used 900 × 640 and 1200 × 820 at scale 1.0 for the [book hit areas](evidence/guided.txt), and 1500 × 1030 at 1.35 for English book navigation. The [Sawmill](evidence/hover-sawmill.png) and [Russian fermentation](evidence/hover-ru.png) previews show the machine and products over the upper diagram without covering the hovered usage tile.

## Measurements

The combined world had 630 visible items on 15 pages and 789 indexed recipes. One cold recipe build took **28.81 ms** on the first scheduled step. Building the bilingual catalog at first render took **12.13 ms**. The driver requires one log entry for each index across the whole run.

| Server action | Mean | 95th percentile |
| --- | ---: | ---: |
| Search, alternating `ingot` and `желез` | 399.5 µs | 540 µs |
| Next and Previous on the full catalog | 238.9 µs | 300 µs |
| Close and republish the cached form | 52.7 µs | 83 µs |

The [probe](inv15_probe/init.lua) timed 40 submissions per action through the registered server callbacks, including publication. It checked the new view marker and results after every submission. The client reopens its cached form locally. Over ten real 1920 × 1080 cycles, the median from key press to a visible frame change was **52.3 ms opening** and **38.1 ms closing**. The driver checked that exactly ten new markers were issued and that the 42 visible items stayed identical. [Samples and server results](evidence/release.txt)

Timings depend on the machine and workload. The client was limited to 40 FPS and the display was sampled roughly every 3 ms. Server timings exclude client rendering. These observations do not predict remote latency or throughput at higher player counts.

## Reproduction and limits

Use Bash, Luanti and luantiserver 5.18.1, LuaJIT, Python 3, Pillow, python-xlib, English and Russian UTF-8 locales, and Xvfb or KWin/Xwayland with dbus-run-session. The default game path is `~/.minetest/games/minetest_game`. The external mods default to sibling directories of this repository. Override with `MTG_PATH`, `ARMOR_PATH`, `I3_PATH` or `UNIFIED_INVENTORY_PATH`. Leave `INV12_CASE` and `INV14_CASE` unset for all provider combinations.

Run from the repository root. Start the combined test alone with `tests/inventory/release/run.sh`. The full sequence below prints temporary output folders with logs and screenshots. Each successful runner ends in `COMPLETE`.

```bash
set -e
luajit tests/inventory/options/verify.lua
for suite in startup workspace catalog recipes book planner grid guided completion equipment providers settings give fonts options release
do
    "tests/inventory/$suite/run.sh"
done
```

An interrupted preliminary run logged one `HUD: Unknown inventory list. name=luantorio_offhand` warning when a 1440p client joined. The warning did not recur in the complete ten-session run. Native Offhand transfers passed in the equipment and provider suites. The cause of the one-time warning remains unconfirmed.

The coverage is for desktop input, the listed providers and default fonts. Touch input, arbitrary custom fonts, other character rigs, direct formspec replacements and crash recovery were outside the run. The restart check uses a clean server shutdown. The release probe asserts that the SFINV context is gone on leave and that new jobs cannot be queued for the disconnected player. The reconnect tests wait past the old callback deadline. Neither check measures garbage collection.
