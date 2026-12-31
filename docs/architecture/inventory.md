# Inventory workspace, ownership and sessions

[Architecture index](https://github.com/randomei/luantorio/blob/main/docs/architecture/README.md) · [Installation and controls](../../README.md) · [Integrated verification](../../tests/inventory/release/README.md) · [Approved concept](inventory-concept.md) · [INV-02 verification](../../tests/inventory/startup/README.md) · [INV-03 verification](../../tests/inventory/workspace/README.md) · [INV-04 verification](../../tests/inventory/catalog/README.md)

## Startup and presentation

[luantorio_inventory](../../README.md) is a standalone Minetest Game mod installed alongside Luantorio in the mods directory. Its [only required dependency](../../mod.conf) is SFINV. During [initialization](../../init.lua) it checks for Unified Inventory and i3 and stops with a one-provider remedy on conflict. SFINV page providers remain supported.

Luantorio declares an optional dependency on the inventory and loads its [adapter](https://github.com/randomei/luantorio/blob/main/luantorio_inventory.lua) after machine and manual recipe registration. Either mod can run independently. Distribute the inventory directory with its own textures and catalogs. It is outside the Luantorio repository. The [public API](../../API.md) and [standalone verification](../../tests/inventory/standalone/README.md) cover independent providers.

SFINV owns the page registry, player contexts, current page and page lifecycle. INV-02 replaces only `sfinv.set_player_inventory_formspec`. The original SFINV join handler calls this function to publish the first view. It binds a session to the connected player and renders through `sfinv.get_formspec`. Subsequent refreshes must address the same live player and current SFINV context. Using `sfinv.get_formspec` just to inspect a page does not publish a view.

The native player inventory owns main, craft and Offhand stacks. 3d Armor owns its detached equipment list. Inventory displays these lists without resizing them. Its only detached inventory is an always-empty Trash slot. Disabling it on restart restores normal MTG publication.

The server logs elapsed microseconds and counts separately for the recipe index on the first scheduled step and the bilingual catalog at first render. Neither index is rebuilt on subsequent connections. [Release measurements](../../tests/inventory/release/README.md#measurements) include search, page changes and native reopening.

## Native workspace

[The workspace renderer](../../workspace.lua) keeps the SFINV home page ID `sfinv:crafting` for Inventory. Crafting and Settings are separate pages hidden from the original SFINV navigation. Settings retains the provider directory ID `luantorio_inventory:mods`. The old placeholder page `luantorio_inventory:settings` is retired. MTG's creative homepage redirects to Inventory. The [Settings directory](#sfinv-provider-pages) groups eligible pages by provider. A late join callback refreshes the Inventory page after MTG assigns the player mesh.

All three tabs share a 17 × 11.65 formspec. The left 10.35 units hold the active page. The remaining width belongs to the catalog. The [character preview and equipment](#character-preview-and-equipment) keep the same positions across provider configurations. Clear returns real ingredients and cancels the working selection. The arrows beside Max step through the selected product’s acquisition recipes. Max prepares a finite batch. The [quick-access toolbar](#quick-access) sits below the four inventory rows.

Tab buttons use 110% of the client's default font size. Clear, labels and catalog search use 100%. These styles are local to the workspace. See the [English and Russian font checks](../../tests/inventory/fonts/README.md) for measurements and 4K screenshots.

### Interface icons

The [vector sources and exporter](https://github.com/randomei/luantorio/blob/main/tools/generate_inventory_icons.sh) produce transparent 192 × 192 PNGs for catalog filters, equipment silhouettes and controls. The client loads the packaged textures directly. Screen with white and multiply by the selected tint to retain antialiased edges for built-in and provider filters. The original form buttons own the click targets and tooltips. Native inventory lists and catalog item buttons continue to draw the registered item artwork. See [client verification](../../tests/inventory/fonts/README.md#interface-icons).

### Rounded panels

[Generate the backgrounds](https://github.com/randomei/luantorio/blob/main/tools/generate_inventory_panels.sh) with librsvg after changing the vector masters. Ship the PNGs in the add-on. A single transparent frame clips the header, divider and catalog bands to the window outline. Each page positions its own active tab. Inventory adds the quick access footer. The recipe book pairs each linked item with a separate Uses button, rounding only the outside edges of the pair.

The frame radius is 0.26 formspec units. Standard cells use about 0.11 and buttons use 0.13. Native lists use transparent `listcolors` and distinct normal and hover `listimages`. The client draws real items and stack counts and handles the whole rectangular slot. The [guided ingredient shortcut](#guided-crafting) reserves only the upper-right corner of a missing cell. See the [rendering and interaction checks](../../tests/inventory/panels/README.md).

### Native lists

| Native list | Form position | Displayed Lua slots |
| --- | --- | --- |
| `main` | 8 × 1 at (0.30, 6.05) | 1–8, the hotbar |
| `main` | 8 × 3 at (0.30, 7.30) | 9–32 |
| `craft` | 3 × 3 at (4.65, 1.25) | 1–9 |
| `craftpreview` | 1 × 1 at (9.05, 2.50) | 1 |
| `detached:luantorio_inventory_trash`, list `main` | 1 × 1 at (9.05, 3.75) | 1, Trash |
| `detached:<player>_armor`, list `armor` | Four single cells left of the preview and two at upper right | 1–6, mapped by element |
| `luantorio_offhand` | 1 × 1 at (3.23, 4.65) | 1 |

[Luanti list offsets](https://github.com/luanti-org/luanti/blob/5.18.1/doc/lua_api.md#formspec) are zero-based. The first two entries of the explicit `listring` keep Shift-click routing between main and craft. Each enabled equipment list is preceded by another main entry, so Shift-clicking equipment returns it to main. [Luanti uses the first occurrence of each source list](https://github.com/luanti-org/luanti/blob/5.18.1/doc/lua_api.md#formspec). Native output collection handles recipe evaluation, replacements and callbacks. Switching tabs and closing the form leave the grid intact.

All players can discard a stack or part of it in Trash. The [detached inventory](../../init.lua) accepts puts only for a live Inventory view outside a grid transaction. Returning `-1` from [Luanti's allow_put callback](https://github.com/luanti-org/luanti/blob/5.18.1/doc/lua_api.md#detached-inventory-callbacks) leaves the destination empty. The engine applies the source inventory's permissions and removes the permitted amount. Trash denies takes and internal moves and has no `listring` entry. See the [native discard checks](../../tests/inventory/workspace/README.md#trash-slot).

### Character preview and equipment

[Equipment rendering](../../equipment.lua) uses native single-cell lists. Resolve providers when the form renders. Without an enabled provider and its live list the cell has only a background, silhouette and translated provider tooltip. The [Offhand](https://github.com/randomei/luantorio/blob/main/docs/architecture/offhand.md) provider owns its player slot, shield rules and attached visual. 3d Armor owns the player's detached list, callbacks, persistence and equipment restrictions. Inventory never copies stacks to a proxy or calls an equip hook.

3d Armor 37711 uses six interchangeable indices. Bind occupied head, torso, legs, feet and shield elements to their corresponding silhouettes, with a sixth position for other elements. Bind remaining indices to unused positions in inventory order. This changes only the displayed offsets. For example, boots in detached index 1 appear in the boots position and still use offset 0. Silhouettes are hints. The provider can accept a valid piece at any free index.

The [formspec model](https://github.com/luanti-org/luanti/blob/5.18.1/doc/lua_api.md#formspec) reads the player's mesh and texture layers. For the two known [MTG character pack](https://github.com/randomei/luantorio/blob/main/docs/architecture/character.md#3d-armor-adapter-ch-10) head meshes, draw the complete source model (`character.b3d` or `3d_armor_character.b3d`) with those same layers. A single model displays the armor texture and shield, but cannot include separate attached entities such as an Offhand torch. The native slot shows that stack. Preview rendering never sets player properties or spawns entities.

The existing Inventory refresh checks the rendered model, slot bindings and empty hints after native actions and on its 350 ms fallback for direct provider changes. The client handles native wear and count updates. Allow 120 ms for equipment gestures, including detached put and take, before automatic redraw. See [INV-12 verification](../../tests/inventory/equipment/README.md).

## Shared catalog

[Categories and indexing](../../categories.lua) build one server-wide index when the first workspace renders, after media and translations are available. Include described registered items with a nonempty ID and no nonzero `not_in_creative_inventory` group. Assign stable button IDs in English title order with registered ID ties. Display order is independent of those IDs.

All includes every indexed item. Each has one primary category. The inventory supplies Blocks, Resources, Logistics, Tools, Equipment, Food and Other. The Luantorio adapter supplies Components, Machines and Energy together with their icons, translations and classification rules. Filters can also overlap primary categories. Hide a filter when it has no members across the full catalog. Search and Craftable options only affect the current results.

[The catalog renderer](../../catalog.lua) shows six columns and seven rows. Search uses literal substrings of the first description line in English and Russian, folding ASCII and Russian uppercase including Ё. Every query also matches any part of an item ID, including the mod name. Enter and the magnifier apply the query. Reject control characters and input beyond 256 bytes. Changing category or submitting a search resets the page to one. Empty results show 1 / 1 with no item or page actions. Filtering out a selection hides its highlight until it is visible again.

The connection's SFINV context keeps the current category, submitted query, filtered list, page and selected item name. The published view holds the same state until an action replaces it. Each visible item has one native `item_image_button` with its standard tooltip and an index-specific key. After session and render validation, accept only a single action and resolve picks within the displayed slice. An old page's first cell cannot select a new occupant. The catalog highlight is independent of the working recipe.

On Inventory, [the click handler](../../guided.lua) reads the player's current privileges on each pick. With either `give` or `creative`, it creates one stack at the registered limit and checks capacity with `room_for_item` before calling `add_item` on `main`. Both calls respect matching Offhand stacks. If capacity is insufficient, show a notice and leave the stacks untouched. Refresh the view after either outcome, preserving the working recipe and grid. The world creative mode setting alone does not grant this action.

Other Inventory picks use [guided crafting](#guided-crafting). On Crafting and Settings a pick opens the recipe book regardless of privileges. See [privileged catalog checks](../../tests/inventory/give/README.md).

### Quick access

The [toolbar](../../quick_access.lua) uses the [public registration API](../../API.md#quick-access) for built-in actions. The gift requires `privs` and uses `core.change_player_privs` to toggle the caller’s own `give` privilege. Highlight the gift for `give` alone. The independent `creative` privilege also permits catalog grants. The sun requires `settime` and calls `core.set_timeofday(6000 / 24000)`.

With MTG `sethome`, players with the `home` privilege see a house shortcut and a Luantorio Inventory → Home page in Settings. Both Home actions save the current position when no home exists and teleport otherwise. Set Home explicitly replaces the saved position. [Home controls](../../home.lua) recheck privileges and use the same storage as /home and /sethome.

The published Inventory view binds each visible action to its rendered toggle state. Check the current form, page, single action, permissions, visibility and toggle state before dispatch. Refresh on relevant privilege changes after callbacks finish, deferring while a native result is on the cursor. The footer fits twelve buttons or four alongside a notice. Overflow uses the final slot for More. See [client and server verification](../../tests/inventory/quick/README.md).

### Filter and sort

[Catalog options](../../catalog_options.lua) replace the 42 item buttons and pager actions while open. Use explicit button events for the sort list so other formspec submissions cannot set the order. The current view validates the menu, expanded choices and available actions before dispatch. The settings belong to the connection. They survive tab changes and reopening, and expire on disconnect.

Build display keys from the first line of the translated description in the client’s language. Fold ASCII and Russian case, using е as the primary sort key for ё. Search still distinguishes those characters. Mod order uses the registering mod with the ID namespace as fallback. Category order uses the primary category’s position, even inside a contributed filter. Break ties by localized name and registered ID. Reverse the chosen ordering before separating available and unavailable items. Never mutate the shared index. Retain the ordered matches until category, query or sort changes.

[Availability](../../availability.lua) compiles manual recipes from the existing recipe index once on first use. Each concrete ingredient name has a bit mask of eligible input positions, including group expansions. Aggregate units in main and craft by name. One operation consumes one unit per position, so wear and metadata do not affect the count test. Resolve competing groups with the [allocation solver](../../allocation.lua). Leave physical layout, capacity, callbacks and exact stack validation to normal planning and commit.

**All items** skips availability work. For the other modes, native actions and the existing 350 ms fallback check the player’s cached totals on every tab with a catalog. Unchanged totals reuse the result. A change to the set of available products or their first complete recipes updates the partition and clamps the page. A native result waiting on the cursor defers redrawing.

The first complete recipe ID is a hint for multi-recipe clicks. Recheck counts at click time and run the physical planner before skipping earlier alternatives. Fall back to the full comparison when placement is blocked. On the book page, a missing-ingredients result for one Place Recipe request also disables Max with the same explanation. Both optimizations are read-only. See [INV-16 evidence and timings](../../tests/inventory/options/README.md).

### Category registration

Declare `depends = luantorio_inventory` or use an optional dependency and check for the add-on. Call `luantorio_inventory.register_filter(id, def)` in the provider's initialization before mods-loaded callbacks. For example, a mod supplying the transparent icon `my_mod_rails.png` can register a filter for rails.

```lua
local S = core.get_translator("my_mod")
luantorio_inventory.register_filter("my_mod_rails", {
    title = S("Rails"),
    icon = "my_mod_rails.png",
    matches = function(name, def)
        return name:match("^carts:.*rail$") ~= nil
    end,
})
```

- Use a unique lowercase ID with letters, digits, underscores or colons. Duplicate IDs, malformed definitions and late registrations raise errors. The earlier `register_category` name remains an alias.
- Supply a translated title and a texture string with a transparent background. The renderer tints the silhouette. Use a positive `order` (default 1000). Ties follow registration order. Above twelve visible filters the last control cycles through groups of eleven.
- Use `register_classifier(id, callback)` to assign a primary filter. The first callback returning a filter ID for `(name, def)` wins. Return nil to continue to later providers and finally MTG defaults.
- An optional `matches(name, def)` predicate includes additional items without changing their primary filter. Treat definitions as read-only. Membership is global and independent of players.
- The [fixture provider](../../tests/inventory/catalog/inv04_probe/init.lua) demonstrates an additional Stairs and Slabs filter without any changes to production code.

## Recipe indexes

[The index](../../recipes.lua) builds once on the first scheduled server step after all `on_mods_loaded` callbacks. Register native recipes by the end of those callbacks, observing Luantorio's earlier group finalization for Crusher and Sawmill definitions. Catalog filters and player connections have no effect on indexing.

The [registration module](../../api_recipes.lua) accepts `register_craft_type`, `register_fluid` and `register_craft` directly or through `register_recipe_provider(id, callback)`. Deferred providers run once in registration order after native enumeration. The inventory validates references after providers finish and closes registration. Definitions are copied. Failures report the offending provider. See the [provider contract](../../API.md) and [independent example](../../tests/inventory/standalone/inv17_demo/init.lua).

Custom diagrams and previews support one to nine entries per side, counting a fluid as one entry. A type can supply a machine item or a translated title with an icon. Only native manual recipes can qualify for Craftable, placement or Max.

Use `luantorio_inventory.recipes` once `ready()` returns true. All returned tables are copies.

| Query | Result |
| --- | --- |
| `ids()` | All recipe IDs in enumeration order |
| `get(id)` | One recipe record or nil |
| `acquisitions(name)`, `uses(name)` | Recipe IDs for a canonical item name, including byproducts and matched ingredient groups |
| `fluid_acquisitions(id)`, `fluid_uses(id)` | Recipe IDs for a fluid ID such as `ethanol` |
| `get_fluid(id)` | Registered fluid description and icon or nil |
| `members(selector)` | Sorted concrete item names for an indexed selector such as `group:wood,flammable` |

List queries return an empty array for missing paths. Each list links an ID once, even when a recipe uses the same item in several slots. A recipe's family and ordered content determine its ID. Display labels and translations are excluded. Identical duplicate registrations receive occurrence suffixes. Keep the ID when following a usage link because several alternatives can share a product.

Records carry `id`, `family`, ordered `inputs` and `outputs`, plus applicable `machine` node name, `source_id`, `label`, `time` in seconds, `energy` with `energy_unit` (default FE), `fluid_input` and `fluid_output` with `fluid_id` and positive `amount` in liters. Solid inputs carry one-based `slot`, `name` and `count`. Outputs carry `role`, `name`, `count` and the complete `stack` itemstring. Fluid-only products have zero solid outputs.

For `manual` recipes, `width` is the row width or zero for shapeless crafting. Use each input's original slot to reconstruct sparse rows. Keep conjunctive group selectors intact. Native `replacements` stay separate from the primary product. The `cooking` family uses the furnace and the time returned by Luanti.

[Digging](../../digging.lua) reads static drops from visible diggable nodes after crafting and cooking, before provider enumeration. Each declared output stack links to its source node through acquisition and Uses. The book displays a pickaxe and distinguishes unconditional drops, known one-in-N rolls, tool restrictions and conditional fallbacks. See the [API](../../API.md#node-drops) and [verification](../../tests/inventory/recipes/README.md#digging-recipes).

[Luantorio’s deferred provider](https://github.com/randomei/luantorio/blob/main/luantorio_inventory.lua) registers all 13 machine families. It reads the live [registry](https://github.com/randomei/luantorio/blob/main/api_recipes.lua) including add-ons, resolved group winners, effective Electric Smelter lookups and [container operations](https://github.com/randomei/luantorio/blob/main/docs/architecture/fluids.md#containers-and-fluid-filler). Each legal pair of ordered machine inputs gets its own ID. All co-products of one operation share an ID. The guide grants no authority to craft, transfer or resume processing.

[INV-05 verification](../../tests/inventory/recipes/README.md) covers both directions, provider integration and lifecycle checks.

## Recipe book

[Info pages](../../API.md#info-pages) share the upper book pager with recipes. The [registry](../../api_info.lua) copies provider definitions during initialization and resolves references after drop and machine indexing. The Crafting catalog opens the first Info page when available. Explicit Uses links still select their exact recipe. Only recipe IDs participate in placement, Max, Craftable and recipe queries.

[MTG](../../mtg.lua) registers seven mineral ores and the Mese Block. The [Luantorio adapter](https://github.com/randomei/luantorio/blob/main/luantorio_inventory.lua) registers its eight ore nodes. The [ore helper](../../ore_info.lua) uses the current world's registered deposits and mapgen limits. Skip absent deposits, singlenode and worlds with ore generation disabled. The main range merges adjacent or overlapping bands. The tooltip keeps the individual scatter parameters. Negative ranges run from shallow to deep. Tool links use the first suitable MTG pickaxe in progression order or an explicit provider override. See the [Info page checks](../../tests/inventory/info/README.md).

[Navigation](../../book.lua) stores a current entry and up to 64 earlier views in the connection's SFINV context. Each entry holds an item or fluid ID, Info page position or exact recipe ID, usage page, focus and optional concrete group example. Previous and next acquisition choices create history entries. Paging updates the current entry. Back and Forward restore both areas together. A new item or recipe after Back clears Forward. Closing or changing tabs retains the book. Disconnect discards it.

[Rendering](../../book_view.lua) binds actions to the published form. Its upper diagram and lower pages of 18 usage tiles use virtual images and buttons. The selected item's Uses button and the small branching controls emphasize the lower area. A usage tile carries its recipe ID, even when another tile has the same result. Multi-output entries lead to the primary product, or the fluid for fermentation. The upper diagram links every output, including byproducts. A fluid link uses the separate fluid index.

The selected item heading keeps its localized short description. A rectangular tooltip over the text resolves that description in English and displays the registered item ID on the next line. Both lines are escaped together for the formspec. The tooltip has no action binding. Fluid headings omit the item tooltip because their keys belong to a separate registry.

[Shared diagram data](../../recipe_display.lua) preserves shaped positions, shows shapeless inputs in order and resolves groups to a representative member. When following a usage link the matching ingredient takes precedence. The ingredient tooltip includes the original group selector. The [Luanti 5.18.1 hypertip](https://github.com/luanti-org/luanti/blob/5.18.1/doc/lua_api.md#formspec) for each visible usage is sent with the form. It draws item images, empty cells, quantities and applicable parameters on the client without sending a hover action.

The session checks the published marker and accepts one displayed action at a time. Browsing leaves all real lists and the selection untouched. The two explicit preparation buttons use a separate transaction handler. [INV-06 verification](../../tests/inventory/book/README.md) includes the stock-client captures and renderer checks.

## Ingredient planning

The [planner](../../planner.lua) reads only the player's `main` and nine-slot `craft` lists. It accepts a manual recipe ID from the index. Pass the working recipe ID as `selected`, independently of the recipe being browsed in the book. Omit it when there is no working selection.

```lua
local plan = luantorio_inventory.plan(player:get_inventory(), {
    action = "max", recipe = id, selected = working_id,
})
```

| Action | Proposed change |
| --- | --- |
| `select` | Fill as many positions as possible for one craft. |
| `refill` | Top up the selected recipe, allowing partial coverage. A different ID gives `stale_refill`. |
| `place` | Require one complete arrangement. Ordinary placements preserve compatible surplus in place when possible. |
| `max` | Find the largest complete batch with one stack per required cell and room in main for all surplus. |
| `clear` | Ignore the recipe. Merge into identical main stacks before filling empty slots. Keep exact remainders in their original grid cells. |

A new or different recipe first needs space to return the whole old grid, even if placing the new recipe would free space later. Reusing the same recipe can redistribute compatible stacks between repeated positions. A conflicting grid blocks reuse.

For valid lists, `before` holds detached snapshots and `returns` describes clearing the original grid. It contains `fits`, per-cell `moved` counts and any `remaining` stacks. Only an `ok` plan has proposed `after.main` and `after.craft` lists. A failed plan gives a `reason`. Check `crafts` for the number of complete crafts requested and covered, zero for partial or blocked plans and Clear. For recipe plans, `required[i]` is the selector at grid position i. Each shortage for one craft appears as `missing[i] = {name = selector, count = 1}`. A conflict is `extra` or `incompatible`. A blocked replacement still reports ingredient shortages separately from `return_space`.

The [allocator](../../allocation.lua) preserves shaped gaps and matches shapeless inputs to occupied positions. It groups supplies by equality of one-item stacks, including wear and metadata. For each identity it considers subsets of the nine positions, so a broad group can yield a scarce item to a stricter input. Assigning k positions limits the batch to the smaller of the stack limit and the whole units available per position. When surplus cannot fit, Max tries alternative assignments and smaller feasible batches, accounting for slots freed by consumption. Simulating inserts on copies avoids [Offhand routing](https://github.com/randomei/luantorio/blob/main/docs/architecture/offhand.md) through `InvRef:room_for_item` and `InvRef:add_item`.

Planning leaves inventories, selections and outputs untouched. See [INV-07 verification](../../tests/inventory/planner/README.md).

## Grid commits

[Grid transactions](../../grid.lua) accept server-selected actions and manual recipe IDs. The server stages the request using the live player's inventory and working selection. A caller cannot submit an edited planner result.

```lua
local commit, reason = luantorio_inventory.stage(player, "place", recipe_id)
if not commit then return false, reason end
return commit()
```

Staging returns a single-use function or `nil, reason`. Calling it returns `true` or `false, reason`. Only the caller publishes a new form or navigates. Bind the recipe to a validated action on the displayed view before staging. The function expires on disconnect, a fresh render, another successful grid transaction or a change to the working selection, recipe, mode or exact real stacks. Refill requires the same ordinary selection. Nested transactions for the player are blocked through observer dispatch.

1. Reserve identical units already in each slot. Match remaining debits to credits by exact stack identity. Reject unbalanced transfers. Report only net moves, including redistribution within the grid.
2. Check the live session, SFINV context, page, player health, inventory owner and both lists. Follow [Luanti's own-inventory access rule](https://github.com/luanti-org/luanti/blob/5.18.1/src/network/serverpackethandler.cpp#L574-L591). Give each [inventory permission callback](https://github.com/luanti-org/luanti/blob/5.18.1/doc/lua_api.md#global-callbacks) a fresh copy of the proposed move. A smaller allowance, invalid answer or exception blocks the whole operation. Clear can be partial because of capacity. A permission veto never causes partial execution.
3. Revalidate after permission callbacks and recompute the plan. Require the same exact proposed lists and craft count. For complete recipes check the native craft result against the indexed output. No output is inserted. Reject stale inputs without undoing a provider's independent edits.
4. Write and verify only the affected player lists without invoking callbacks between writes. On a failed write, restore original slots in reverse list order, including the failing list, and verify both lists. A failed restoration reports `rollback_failed` and logs the player. This protects synchronous changes and cannot provide crash atomicity or undo arbitrary third-party side effects.
5. On success replace `context.luantorio_inventory_working` and increment the session grid revision before notifying inventory observers. Each sees the final state and a private copy of one move. Log observer exceptions and continue. No observer runs for an unchanged slot or a rejected transaction.

The working selection is absent in free mode. Otherwise it holds `recipe`, `mode` (ordinary or max), `virtual` (per-cell shortages updated on Inventory render) and `remaining` for a finite batch. Clear removes the selection, including all virtual state. When main is full, marking the unchanged craft list dirty lets the engine predict the ordinary result again. Real leftovers stay in their exact cells. See [INV-08 verification](../../tests/inventory/grid/README.md).

## Guided crafting

[The grid controller](../../guided.lua) uses the planner to compare manual recipes on a catalog click. It considers the current working selection and the real contents of main and craft. It picks the first safely preparable complete recipe. For partial recipes, it prefers safe placements and then the smallest fraction of missing positions. Equal coverage keeps index order. If all replacements are blocked, the shortage estimates still identify the best recipe to show in Crafting.

Only the chosen Inventory recipe is staged for one operation and revalidated at commit. Catalog clicks on other tabs open the preferred book entry without touching real stacks. If no manual ingredients match, these tabs keep the first indexed acquisition, including cooking. A first visit to an empty book uses the working recipe if it makes the highlighted item. The previous and next controls bind adjacent acquisition IDs from the index. A non-manual choice or a replacement blocked by return capacity opens that exact recipe in Crafting. An unknown acquisition displays a message in the Inventory footer. These paths preserve the working selection and stacks.

The Inventory refresh button appears only for empty required cells. Its action binds the exact working recipe ID. On click, inspect the live grid again and stage `select` for that ID, bypassing catalog ranking and privileged item grants. This explicitly prepares one ordinary craft, just like reselecting a recipe. Conflicts block the commit. The button disappears once all required cells are filled.

The controller matches the nine real craft slots against the selected recipe with the planner’s [layout matcher](../../allocation.lua). Shaped positions include required gaps. Shapeless matches use distinct inputs and respect groups. Main supplies play no part in this check. Conflicts get red outlines behind native slots. Missing cells and unavailable output use a 21% pink tint over the native slot, a muted rose border and a short underline like the active catalog filter. The green result frame returns when the selected recipe becomes available. Item images, counts and tooltips remain fully opaque. A missing ingredient uses the book’s group representative when needed. Its 0.40 × 0.40 book button starts at slot-local (0.60, 0). Opening it rechecks the live missing selector and navigates to the displayed item. Returning to Inventory recomputes the overlays from native stacks.

[Luanti 5.18.1 predicts before consuming inputs and between repeated crafts](https://github.com/luanti-org/luanti/blob/5.18.1/src/inventorymanager.cpp#L864-L903). The add-on registers a prediction callback at mods loaded. It acts only on a selected recipe in the crafting player’s own inventory, even while another tab is open. Missing inputs, conflicts or an unexpected output name or count yield an empty prediction. Valid predictions keep provider metadata and prior vetoes. A later callback replacing an empty prediction would need a separate compatibility check.

Changing the selected recipe invalidates prediction even if the real grid is identical. A changed grid or availability schedules one session-bound refresh on Inventory after the engine updates its preview. Refreshes never move stacks. See [INV-09 client verification](../../tests/inventory/guided/README.md).

## Preparation controls and craft completion

[Preparation controls](../../preparation.lua) bind Inventory Max to the working selection and the two manual book controls to the displayed acquisition ID. Place Recipe uses the same `select` operation as Inventory catalog selection, targeting the displayed recipe even when all ingredients are missing. Only real stacks move. Empty required cells show virtual hints. The public `place` operation still requires complete inputs. Max requires a complete native result. Disabled controls are passive labels with area tooltips. Shortages aggregate repeated selectors across grid positions. A blocked return or conflicting cell adds a grid warning. Free crafting keeps Max disabled even with a valid native preview. Uses remains independent.

Each published action carries the server’s snapshot of main and craft. Validate the session, marker, page, grid revision, working selection, displayed book entry and exact stacks. Reject mixed fields and changed snapshots. Stage and commit only an enabled action, using the same planner as catalog selection. Only a successful book commit navigates to Inventory.

Native moves and predictions request a check on the next server step. [Luanti checks for craft list changes before predicting](https://github.com/luanti-org/luanti/blob/5.18.1/src/server.cpp#L3019-L3040), so a 350 ms fallback compares snapshots for direct writes such as a pickup into main. Automatic Inventory refresh waits for the native result to leave the cursor and allows 120 ms after a move from craftresult for the mouse gesture to finish. Rebuilding the form with an item in craftresult can swallow the first destination click on 5.18.1. The underlying transaction and native preview still update immediately.

[Completion](../../completion.lua) listens on the player’s own native crafting inventory. [The engine calls on_craft once per operation after decrementing the grid, before inserting its output and processing all replacements](https://github.com/luanti-org/luanti/blob/5.18.1/src/inventorymanager.cpp#L868-L923). Leave output delivery to the engine.

- Ordinary mode coalesces callbacks into one session job after the native action. It checks the original working object, mode and recipe before staging a partial or complete refill. A conflicting container can return to main only when it matches the native decremented recipe and still occupies that slot. Returns and placement use one guarded commit. A blocked return leaves the replacement in the grid.
- Max decrements the finite count once per operation. At zero, prediction blocks further iterations of the same native action, even when extra stacks were added to the grid. After the engine finishes, retire the selection and request a new free preview while leaving the grid intact. This path never invokes Clear or refill.

See [INV-10 and INV-11 verification](../../tests/inventory/completion/README.md).

## SFINV provider pages

[The Settings directory](../../providers.lua) groups the visible SFINV navigation snapshot by the namespace before the colon in the page ID. This groups bridge pages such as `3d_armor:armor` with their provider. Keep first appearance order and each provider’s translated page titles. Hide the workspace, `sfinv:crafting`, `mtg_craftguide:craftguide` and MTG’s four Creative item lists (`all`, `nodes`, `tools`, `craftitems`). The directory filter leaves SFINV registration and the underlying navigation indices intact. It grants no creative items. Providers with no eligible entries have no rows.

SFINV is the settings registration API. Call `sfinv.register_page` with a translated title, a renderer and the provider’s own field handler. The [Character page](https://github.com/randomei/luantorio/blob/main/addons/luantorio_character_luantorio/settings.lua) registers as `luantorio:character` and uses the [MTG preference API](https://github.com/randomei/luantorio/blob/main/docs/architecture/character.md#first-person-body-preference) for the checkbox. The [Offhand page](https://github.com/randomei/luantorio/blob/main/addons/luantorio_offhand/controls.lua) owns the six shortcut choices. Neither page requires Luantorio Inventory. See [INV-14 verification](../../tests/inventory/settings/README.md).

For a controls-only page, declare `depends = sfinv` in the provider’s `mod.conf`. This example counts clicks for the current connection. Replace `my_mod` with the provider ID and include its strings in the provider’s catalogs.

```lua
local S = core.get_translator("my_mod")
sfinv.register_page("my_mod:counter", {
    title = S("Counter"),
    get = function(_, player, context)
        local text = S("Count @1", context.my_mod_count or 0)
        local body = "button[0.3,1;3,1;my_mod_count;" .. core.formspec_escape(text) .. "]"
        return sfinv.make_formspec(player, context, body, false)
    end,
    on_player_receive_fields = function(_, player, context, fields)
        if fields.quit or not fields.my_mod_count then return end
        context.my_mod_count = (context.my_mod_count or 0) + 1
        sfinv.set_player_inventory_formspec(player, context)
        return true
    end,
})
```

See the [multi-page fixture](../../tests/inventory/providers/inv13_probe/init.lua) for a visibility guard, navigation callbacks, an inventory-backed page and a custom-size standalone page.

The original SFINV page remains active. `sfinv.get_formspec` builds navigation and invokes the page once. During publication, [the adapter](../../provider_form.lua) recognizes the default MTG `size[8,9.1]` and the generated navigation header. It converts the supported legacy controls into the left panel, retaining field names, escaped values, list locations, offsets and rings. Lists have a horizontal pitch of 1.25 units and a vertical pitch of 1 unit. It adds no player slots. A provider requests the standard rows via `sfinv.make_formspec(player, context, content, true)` or supplies its own lists. Passing false or omitting the fourth argument leaves a controls-only page free of inventory rows.

For a custom size, modern version, incompatible element or out-of-bounds control, keep the page standalone in its own coordinate system. Extend the declared height for a **Return** footer. Standalone pages omit the catalog. Both paths remember the page ID on the connection. Return selects Settings and highlights that page, scrolling the row into view when necessary. Refreshes from provider code use the same publication path and keep the context, working selection and catalog.

Use ordinary SFINV page IDs and fields outside the reserved `luantorio_inventory_` namespace. The adapter targets well-formed MTG pages. Arbitrary custom window placement, controls extending beyond the declared form and code replacing the inventory formspec directly need separate integration checks. See [INV-13 verification](../../tests/inventory/providers/README.md).

## Input routing

Every published form has a fresh serial in a reserved `luantorio_inventory_view_` field name. An off-screen, single-frame `animated_image` submits frame 1 without becoming a text input or taking focus. The server associates the marker with the live session, page, context and a copy of the displayed navigation order. This correlates submissions with a render. Providers still own validation and authorization of their actions.

The [Luanti 5.18.1 fields callback](https://github.com/luanti-org/luanti/blob/5.18.1/doc/lua_api.md#global-callbacks) runs newest registrations first. The add-on registers its guard on mods loaded, ahead of handlers registered during ordinary initialization.

- Named forms pass through unchanged. For inventory submissions, reject mismatched sessions, views and contexts, then remove the private field before forwarding.
- Accept Clear, grid arrows and ingredient shortcuts only on the current Inventory view with the matching grid revision. Apart from the automatically submitted catalog query, reject mixed actions. Stage from the current real stacks at click time because manual moves can happen without a rerender. Retire the marker even after a veto.
- Accept one displayed workspace tab, directory link, provider arrow or Return button. Reject mixed navigation, unrendered links and native SFINV tab indices. Validate provider links against the published order, current mapping and live visibility. Invoke `sfinv.set_page` once and consume the navigation event, including any accompanying input values. This retains SFINV's leave and enter callbacks.
- Consume catalog actions before the provider can act on accompanying dropdown or button fields. Reject catalog actions on standalone views. Remove the automatic search field from ordinary provider events and check live page visibility. Other valid events continue down the existing chain. SFINV dispatches them to the active page. The guard never independently calls the page's field handler.
- [Escape sends only quit](https://github.com/luanti-org/luanti/blob/5.18.1/src/gui/guiFormSpecMenu.cpp#L4007-L4014). Allow this single field without a marker. A close carrying actions still requires the current marker. Reissue the cached form with a new marker on close, preserving the selected page and context without another enter. The original handler receives the close.

The marker changes on publication and close. Multiple valid clicks on an unchanged page are separate events. Actions that change the meaning of controls should publish a fresh view. Mods bypassing SFINV publication or consuming fields before the guard need separate compatibility checks.

## Lifetime

`luantorio_inventory.after(player, delay, callback)` queues session-scoped work, returning true on scheduling and false for an absent session or invalid callback. A live callback receives the original player. The session can span page changes, so work tied to a specific page or recipe must revalidate that state separately.

On disconnect, remove the session and view and cancel outstanding jobs. Execution also checks session identity. SFINV discards its context independently. Closing the form keeps the working recipe, mode and batch count for that connection. Reconnecting or restarting the server starts in free mode. Luanti persists the native real stacks. No recipe, mode, remaining count, virtual cells, queued refill, catalog state or book history is restored.
