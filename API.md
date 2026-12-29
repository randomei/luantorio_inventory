# Luantorio Inventory public API

[Player guide](README.md) · Luanti 5.18.1 · Minetest Game with SFINV

Inventory indexes native crafting, cooking and node drops automatically. The functions below describe other ways to obtain and use items in the Crafting tab. Your mod owns machine operation, resource checks and player permissions. Guide registrations never enable Place Recipe, Max, manual replenishment or the Craftable filter.

## Getting started

Declare `depends = luantorio_inventory` in your provider’s `mod.conf`, or use `optional_depends = luantorio_inventory` and guard the integration. Register filters and classifiers during mod initialization. Register types, fluids and recipes directly during initialization or through one deferred provider. Definitions are copied. The index is built once on the first scheduled server step after all mods-loaded callbacks. Restart to pick up later changes.

This example uses existing MTG items and a furnace as the machine. Replace the sample definitions with your real process and provide English and Russian translations in your own mod.

```lua
if not core.get_modpath("luantorio_inventory") then return end
local guide = luantorio_inventory
local S = core.get_translator("my_mod")

guide.register_craft_type("my_mod:press", {
    description = S("Press"),
    machine = "default:furnace",
    energy_unit = "EU",
})
guide.register_fluid("my_mod:water", {
    description = S("Water"),
    icon = "default_water.png",
})
guide.register_craft({
    type = "my_mod:press",
    id = "my_mod:paper",
    inputs = {"group:wood 2", "default:stick"},
    fluid_input = {fluid_id = "my_mod:water", amount = 5},
    outputs = {"default:paper 3", {stack = "default:stick", role = "byproduct"}},
    energy = 120,
    time = 3,
})
```

## Info pages

Info pages appear above Uses in the Crafting tab. Natural generation comes first, then other Info pages in registration order, then recipes. Existing links to a specific recipe open it directly. Info pages have their own index and never qualify for Craftable, Place Recipe or Max.

Declare a dependency on `luantorio_inventory` and register during initialization. The inventory copies the definitions and resolves item references when it builds the recipe index. Duplicate IDs, invalid definitions, missing items and late registrations raise errors. Use the provider's translator for all displayed text.

### `register_info_page(item_name, def)`

```lua
local S = core.get_translator("my_mod")
luantorio_inventory.register_info_page("my_mod:crystal", {
    id = "my_mod:crystal_harvest",
    title = S("Harvesting"),
    image = "my_mod:crystal",
    rows = {
        {label = S("Source"), item = "my_mod:crystal_cluster"},
        {label = S("Season"), text = S("Winter"), tooltip = S("Collect after snowfall.")},
    },
    note = S("Look for fully grown clusters."),
})
```

Use a globally unique `id` with letters, digits, underscores, colons or hyphens, a translated `title` and one to four consecutive `rows`. Each row has a short `label`, either a linked `item` name or a short `text` value, and an optional `tooltip`. The optional `image` is a registered item name and defaults to the subject. Keep the optional `note` to one line.

### `register_ore_info(node_name[, options])`

```lua
luantorio_inventory.register_ore_info("my_mod:stone_with_copper")
```

The node name is the default page ID. Optional fields are `id`, a translated `note` and `minimum_tool` (a registered item name). Use the tool override for custom digging rules. Otherwise the inventory checks the registered wooden, stone, bronze, steel, Mese and diamond pickaxes in that order using `core.get_dig_params`. The drop row links to the first indexed drop and lists the others on hover. Nodes that drop themselves show their own item.

The inventory reads the ore definitions active in this world after mods load. It omits automatic pages for absent deposits, disabled ore generation, singlenode and ranges outside the world's mapgen limit. Overlapping and adjacent Y bands merge for display. Underground bands read from shallow to deep. The tooltip retains individual bands and scatter parameters. These are configured generation ranges. Host rock, biome and terrain still determine actual placement. Providers using their own mapgen callbacks can register a generic Info page for the applicable world instead.

### `get_info_pages(item_name)`

After `luantorio_inventory.recipes.ready()`, returns copies of the resolved pages in display order, or an empty array. Each has an ID, title, image, rows and optional note.

## Node drops

Set the normal Luanti `drop` field on a diggable node visible in the item catalog. For example, `drop = "my_mod:copper_lump 2"` shows two lumps in the book and links back from the ore’s Uses list. The inventory reads registered definitions after mods load. It skips empty drops, unregistered outputs and single copies of the source node. Callback-only rewards are outside this index.

A `digging` record has one source node in `inputs` and one declared stack in `outputs`. Each stack in a drop table has its own entry. The count applies to that entry. Multiple entries may succeed together. The pickaxe icon represents digging. Read `possible` for conditional drops, `requires_tool` for tool restrictions and optional `rarity` for a one-in-N roll reached regardless of earlier rolls. The book respects ordered `max_items` limits and omits entries past a guaranteed cutoff. Tool-dependent and fallback entries use a conditional label because their overall odds depend on the tool or earlier rolls.

## Registration

### `register_craft_type(id, def)`

Use a unique ID such as `my_mod:press`. The built-in types `manual`, `cooking` and `digging` are reserved. Type, fluid and provider IDs accept letters, digits, underscore, colon and hyphen. Prefer a mod prefix to avoid conflicts.

| Field | Meaning |
| --- | --- |
| `machine` | Registered item or node name. Its picture links to that item's recipes and Uses. |
| `description` | Translated process title. Defaults to the machine’s short description. |
| `icon` | Texture shown when the type has no machine item. In this case supply both icon and description. |
| `energy_unit` | Optional unit text. Defaults to FE. |

### `register_fluid(id, def)`

Provide a translated `description` and an `icon` texture. Fluid IDs have a separate lookup space from item names. Register each once. Every recipe referring to a fluid uses the same presentation. This API has no tank or transfer behavior.

### `register_craft(def)`

| Field | Meaning |
| --- | --- |
| `type` | Required registered craft type ID. |
| `id`, `label` | Optional source identifier and display metadata. The index exposes the former as `source_id`. Multiple concrete alternatives may share a source ID. |
| `inputs` | Dense ordered array of item names with optional counts, such as `"default:stone 2"`, or tables such as `{name="group:wood,flammable", count=2}`. Count defaults to one. Group names joined by commas must all match. |
| `outputs` | Dense ordered array of itemstrings or `{stack="default:paper 3", role="product"}`. Every solid output is indexed. The first role defaults to `product`, subsequent roles to `byproduct`. Custom role names are allowed. |
| `fluid_input`, `fluid_output` | Optional single fluid per side, each with a registered `fluid_id` and a positive integer `amount` in liters. |
| `energy`, `energy_unit` | Optional positive cost and unit override. The diagram and hover preview show both energy and time when given. |
| `time` | Optional positive duration in seconds. |
| `allow_custom_input`, `allow_worn_input` | Optional Boolean annotations describing the provider’s acceptance policy. |

Include at least one entry on each side. The diagram adapts to one through nine entries per side, including fluid. Solid counts range from 1 to 65535. To describe a fluid as the primary output alongside a solid residue, give the residue the explicit role `byproduct`. The reverse tile represents the first product, then the fluid, then the first solid as a fallback. Selecting it opens that exact recipe. For alternatives with different ordered inputs, register one recipe per valid combination.

### `register_recipe_provider(id, callback)`

Use this when the machine registry resolves groups or receives recipes from other mods after initialization. Register the callback during mod initialization. It runs once after native enumeration, before the custom records are indexed. Providers run in registration order. Register types, recipes and fluids in the callback, keeping filters and classifiers in initialization. Providers cannot nest. References resolve after all callbacks complete.

```lua
luantorio_inventory.register_recipe_provider("my_mod", function(guide)
    local S = core.get_translator("my_mod")
    guide.register_craft_type("my_mod:wash", {
        icon = "default_water.png",
        description = S("Wash"),
    })
    -- Uses the fluid registered in the first example.
    guide.register_craft({
        type = "my_mod:wash",
        inputs = {"default:ice"},
        fluid_output = {fluid_id = "my_mod:water", amount = 10},
    })
end)
```

Registration errors raise Lua errors. Invalid definitions, duplicate type, provider or fluid IDs, missing item/type/fluid references, empty group matches and late writes stop registration. A failed provider or unresolved reference identifies the source. Fix the registration and restart the world. Repeated recipe rows are permitted and receive separate occurrence IDs.

## Item list filters

### `register_filter(id, def)` and `register_classifier(id, callback)`

A filter adds a button to the right panel. A classifier assigns one primary filter for category sorting. Add a `matches` predicate for a filter that crosses primary categories. Matching either way includes an item once. Use read-only functions of `name, def`, independent of the player. They run when the catalog first indexes visible registered items. Empty filters are hidden. Search and Craftable settings operate inside the selected filter.

```lua
local guide = luantorio_inventory
local S = core.get_translator("my_mod")

guide.register_filter("my_mod:parts", {
    title = S("Parts"),
    icon = "my_mod_parts.png",
    order = 35,
})
guide.register_classifier("my_mod:parts", function(name, def)
    if name:match("^my_mod:") and (def.groups.part or 0) > 0 then
        return "my_mod:parts"
    end
end)

guide.register_filter("my_mod:wood", {
    title = S("Wood"),
    icon = "my_mod_wood.png",
    matches = function(name, def)
        return (def.groups.wood or 0) > 0
    end,
})
```

Use unique lowercase IDs with digits, underscores or colons. Filter and classifier IDs have separate namespaces. Filters require a translated `title` and an `icon` texture. Use a transparent silhouette for tinting. Optional `order` is a positive number, default 1000. Lower numbers appear first and ties retain registration order. All stays first. With more than twelve visible filters the final button cycles through groups of eleven. The older `register_category` name remains available as an alias.

Classifiers run in registration order. Return a registered filter ID other than `all`, or nil to let the next classifier decide. If none claims the item, MTG classification applies. The built-in IDs and order are `blocks` 10, `resources` 20, `logistics` 50, `tools` 70, `equipment` 80, `food` 90 and `other` 100. Luantorio supplies `components` 30, `machines` 40 and `energy` 60 through the same public functions.

## Read-only queries

Use `local index = luantorio_inventory.recipes` once `index.ready()` is true. Returned tables are copies.

| Query | Result |
| --- | --- |
| `ids()` | Recipe IDs in index order. |
| `get(id)` | Recipe record or nil. The record includes `id`, `family` (type), ordered inputs and outputs, and applicable machine, cost and fluid fields. |
| `acquisitions(name)`, `uses(name)` | Ordered ID lists for a canonical item name. Includes byproducts and concrete members of groups. |
| `fluid_acquisitions(id)`, `fluid_uses(id)` | Corresponding ID lists for a fluid. |
| `get_fluid(id)` | Fluid description and icon, or nil. |
| `members(selector)` | Sorted item names for an indexed group selector. |

List queries return empty arrays when there is no match. A record appears once per lookup even when a slot repeats. Treat the generated ID as opaque. It identifies the indexed recipe, independently of its translated title.

## Quick access

Call `luantorio_inventory.register_quick_access(id, def)` during mod initialization. Each visible action adds an icon under the Inventory hotbar. The toolbar follows registration order and provides a More button when needed. Use a unique lowercase ID with letters, digits, underscores or colons.

```lua
local S = core.get_translator("my_mod")
luantorio_inventory.register_quick_access("my_mod:markers", {
    icon = "my_mod_markers.png",
    privs = {interact=true},
    active = function(player)
        return player:get_meta():get_int("my_mod:markers") == 1
    end,
    tooltip = function(player, active)
        return active and S("Hide markers") or S("Show markers")
    end,
    on_click = function(player, active)
        player:get_meta():set_int("my_mod:markers", active and 0 or 1)
    end,
})
```

| Field | Contract |
| --- | --- |
| `icon` | Required transparent silhouette texture. Inventory applies the normal or amber tint. |
| `tooltip` | Required translated string or function of `(player, active)` returning a translated string. |
| `privs` | Optional table of required privileges, each set to true. |
| `visible(player)` | Optional additional condition for displaying and using the button. |
| `active(player)` | Optional Boolean state for highlighting a toggle. Defaults to false. |
| `on_click(player, active)` | Required callback. Receives the checked state before the click. The provider owns any changes and authorization for its operation. |

Keep visibility, state and tooltip callbacks read-only. The inventory rechecks privileges, visibility and toggle state before dispatching one action. It refreshes after a click or a privilege change affecting the toolbar. For other external changes call `sfinv.set_player_inventory_formspec(player)`.

## Settings pages

Use `sfinv.register_page` with a namespaced page ID. Use `sfinv.make_formspec(player, context, content, false)` for controls only and pass true to include the player inventory. Handle provider fields through the page’s own callback, validate input and refresh with `sfinv.set_player_inventory_formspec`. Avoid the reserved `luantorio_inventory_` field prefix. Compatible pages embed in Settings. Custom-size forms open separately with Return.
