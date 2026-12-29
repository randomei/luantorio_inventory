# Luantorio Inventory public API

[Player guide](README.md) · Luanti 5.18.1 · Minetest Game with SFINV

Inventory indexes native crafting and cooking automatically. The functions below describe other ways to obtain and use items in the Crafting tab. Your mod owns machine operation, resource checks and player permissions. Guide registrations never enable Place Recipe, Max, manual replenishment or the Craftable filter.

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

## Registration

### `register_craft_type(id, def)`

Use a unique ID such as `my_mod:press`. The built-in types `manual` and `cooking` are reserved. Type, fluid and provider IDs accept letters, digits, underscore, colon and hyphen. Prefer a mod prefix to avoid conflicts.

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

## Settings pages

Use `sfinv.register_page` with a namespaced page ID. Use `sfinv.make_formspec(player, context, content, false)` for controls only and pass true to include the player inventory. Handle provider fields through the page’s own callback, validate input and refresh with `sfinv.set_player_inventory_formspec`. Avoid the reserved `luantorio_inventory_` field prefix. Compatible pages embed in Settings. Custom-size forms open separately with Return.
