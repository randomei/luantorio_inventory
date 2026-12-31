# INV-16 · Catalog filter and sort

Passed on Luanti 5.18.1 with Minetest Game release 38214, Luantorio, the inventory add-on and [a disposable fixture](inv16_probe/init.lua). The stock clients ran at 1920 × 1080 with GUI scale 1.0 in English and Russian. A local dedicated server hosted a fresh SQLite world with 616 catalog items and 775 indexed recipes.

## Reproduce

Run from the repository root with LuaJIT, Luanti, Minetest Game, Python 3, Pillow, Python Xlib and a private display supported by [display.sh](../display.sh). Set `MTG_PATH` if Minetest Game lives outside `~/.minetest/games/minetest_game`.

```sh
luajit tests/inventory/options/verify.lua
tests/inventory/options/run.sh
```

The [client driver](run.py) uses native mouse and keyboard events. A second connected client holds different supplies. The server probe selects its filter via receive-fields callbacks, sets up inventory changes and submits invalid actions. The runner prints its temporary folder for logs and captures.

## Results

| Check | Observed result |
| --- | --- |
| Menu | All three availability modes, Name, Mod, Category, reverse order, Reset, Done and close worked. The server rejected hidden item and pager clicks, an invalid mode and a collapsed sort choice. |
| Ordering | The probe checked the full ordered list, including the craftable partition in reverse order. The same three search results appeared as Alpha, Beta, Gamma in English and Абрикос, Ёлка, Яблоко in Russian. |
| Ingredient counts | Two red units split between main and the grid, one with metadata, satisfied repeated inputs. A shapeless recipe with an exact input and two overlapping groups succeeded. Two red and two blue could not cover three red requirements plus one flexible input. The second manual alternative qualified. Cooking, machine processing and recipes requiring an intermediate that had yet to be made stayed out. |
| Placement | A full main inventory prevented returning the old grid. The filter still counted available ingredients while the physical planner reported `return_space`. |
| Live updates | Supplies changed directly on Settings. The filtered catalog expanded from 17 to 129 items and clamped page two to page one when it shrank back to 17. Selection survived. Category and search combined correctly. Trash and dropping an ingredient removed matches. |
| Native crafting | Clicking a torch moved supplies to the grid and kept the match. Taking four torches consumed the ingredients and removed the match. |
| Privileges and sessions | Creative used actual supplies and received a stack of 99 on Inventory. Crafting opened the book. Players kept separate results. Reopening kept the options and query. Reconnecting restored defaults. |
| Offline matching | [34,568 comparisons](evidence/allocation.txt) with independent allocation by trial passed, including overlapping groups. |

[Client results](evidence/options.txt) · [Server observations](evidence/server.txt) · [Offline test](verify.lua)

## Server timings

The probe warmed the recipe index, then alternated between two live inventories. The mean per player was **54.3 µs** for a fresh availability calculation over 50 pairs and **10.0 µs** for unchanged totals over 100 pairs. All items skips this check.

| Operation, 100 trials each | Original path | With reuse |
| --- | ---: | ---: |
| Find the second of two alternatives | 192.7 µs | 137.8 µs |
| Check Place Recipe and Max when ingredients are missing | 147.8 µs | 106.4 µs |

The first optimization rechecks totals and runs the exact grid planner on the candidate. The second shares a shortage only during button rendering. These measurements cover the specific server operations in the fixture. They exclude client rendering, network latency and whole-form refresh time.

## Screenshots and regressions

[Craftable only](evidence/only.png) · [Sort choices](evidence/sorting.png) · [Filtered results](evidence/filtered.png) · [Empty category](evidence/empty.png) · [After crafting](evidence/crafted.png) · [Russian menu](evidence/menu-ru.png) · [Russian results](evidence/localized.png)

[Guided crafting](evidence/guided.txt), [privileged clicks](evidence/give.txt) and [completion, reconnect and restart](evidence/completion.txt) passed with temporary 1920 × 1080, scale 1.0 scenario settings. The [catalog](evidence/catalog.txt) and [font](evidence/fonts.txt) runs preceded the final optimizations and shorter Russian labels. The final menu review covered 1920 × 1080 at scale 1.0. The earlier label overlap at 900 × 640 has not been rechecked at that size.
