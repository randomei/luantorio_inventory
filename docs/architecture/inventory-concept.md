# Luantorio Inventory and Crafting Interface

**Status:** Approved UI/UX concept\
**Revision:** 1.5<br>
**Date:** 2026-12-29<br>
**Scope:** Interface layout, interaction rules and integration requirements.

This document records the approved interface and interaction decisions. See the [implementation](inventory.md) and [integrated verification](../../tests/inventory/release/README.md). It does not specify the backend architecture, Lua APIs, storage formats, formspec implementation, graphical assets or detailed visual styling.

## 1. Overview

The inventory runs independently on Minetest Game with SFINV. It combines player inventory, manual crafting, a recipe browser and third-party pages. Enabling Luantorio adds its machine recipes and industrial filters. Other mods may contribute their own recipes and filters. The requirements here take precedence over the first mockup.

Custom processes can show one to nine entries on each side, including fluid, with machine artwork, duration and the supplied energy unit. Players can browse these recipes and follow Uses links. Only manual crafting supports grid preparation and Max.

The interface consists of two panels:

- **Left panel (approximately 60% of the width):** the content of the active tab.
- **Right panel (approximately 40% of the width):** a shared item catalog with category filters, search and pagination.

Three equal tabs appear above the left panel in the following order.

1. Inventory
2. Crafting
3. Settings

The item catalog remains available in the same position on all three tabs. Switching tabs should not reset its search query, active category, page or selected item.

The Inventory tab is the workspace for real items and manual crafting. Browsing the Crafting tab is read-only. Only **Place Recipe** and **Max** on that tab move real ingredients into the working grid.

## 2. Inventory tab

### 2.1 Layout

```text
+--------------------------------------+--------------------------+
| Inventory    Crafting    Settings    | Category filter icons    |
+--------------------------------------+--------------------------+
| Armor | Character | 3 x 3 crafting   | Search                   |
| slots | preview   | grid -> Result   +--------------------------+
|       |           |         Trash    |                          |
|       | Offhand   | < >  Max  Clear  |                          |
+--------------------------------------+                          |
| Main inventory: 8 columns x 4 rows   | Item catalog             |
| [ ][ ][ ][ ][ ][ ][ ][ ]  Hotbar     |                          |
| [ ][ ][ ][ ][ ][ ][ ][ ]             |                          |
| [ ][ ][ ][ ][ ][ ][ ][ ]             |                          |
| [ ][ ][ ][ ][ ][ ][ ][ ]             |                          |
+--------------------------------------+--------------------------+
| Quick-access buttons                 | Previous | Page | Next   |
+--------------------------------------+--------------------------+
```

The top section contains a character preview, armor slots arranged vertically to its left, an offhand slot near its lower-right side, and a working crafting grid to its right. The result slot is to the right of the 3 x 3 grid. Place the previous and next recipe controls, **Max** and **Clear** beside the grid.

Place a **Trash** slot directly below the result on Inventory only. Any player can drop a stack or a split portion there to delete it permanently. Warn players in the tooltip. Keep Trash out of Shift-click transfers.

The player inventory has four rows of eight slots. The first row contains hotbar slots 1–8, outlined in amber. The next three rows contain slots 9–32. Quick access sits below the inventory.

### 2.2 Character and equipment

The preview represents the player's current character and, when supported, equipped items. The preview is not dependent on the optional armor or offhand mods.

Armor and offhand slots are always visible, including when their respective providers are absent. They do not disappear or cause the layout to shift.

| Slot or group | Required provider |
| --- | --- |
| Armor (helmet, chestplate, leggings, boots; additional provider-supported slots as applicable) | `3d_armor` |
| Offhand (left hand) | `luantorio_offhand` |

When a required provider is absent, its slots are disabled and cannot receive or return items. Hovering over a disabled slot displays a tooltip identifying the required mod. When the provider is available, the slots represent its actual equipment and follow its existing rules. The interface does not introduce a separate equipment system.

### 2.3 Working crafting grid

The working grid has two modes:

- **Free crafting:** the player places and removes real items manually and collects the result using ordinary crafting interactions.
- **Selected-recipe mode:** the grid follows a manual recipe. Ordinary preparation replenishes ingredients one craft at a time. **Max** prepares a finite batch.

The grid remains on Inventory in both modes. Choosing a recipe prepares ingredients. Crafting takes place when the player collects a valid result.

### 2.4 Selecting a manual recipe

On the Inventory tab, players with `give` or `creative` receive one full stack when they left-click a catalog item. This takes precedence over recipe selection. If the stack will not fit, show a message and add nothing. Both outcomes preserve the working grid and recipe. These players can still use **Place Recipe** on Crafting.

For everyone else, left-clicking a catalog item on Inventory selects its manual crafting recipe, if one exists, and attempts to prepare the grid for one craft operation.

Available ingredients are transferred from the player inventory into the appropriate working slots. Missing ingredients are represented by virtual item icons on a pink background. Unused positions remain empty. Shaped recipes retain the required arrangement; shapeless recipes are represented in the grid as well.

The expected output and its quantity are shown even when the recipe cannot currently be crafted. In that case, the output is a virtual preview and cannot be collected. The pink background distinguishes the unavailable preview from a real, collectable result.

| Grid state | Interaction |
| --- | --- |
| Empty slot | Ordinary empty crafting position. |
| Real ingredient | A real inventory item; normal item interactions are available. |
| Missing ingredient | Virtual icon on a pink background; cannot be picked up or moved. |
| Available result | Can be collected to perform the craft. |
| Unavailable result | Virtual preview; cannot be collected. |

Hovering over a virtual item shows its item tooltip, including the missing quantity where relevant. Each pink missing ingredient has a small **book icon in the upper-right corner**. Hovering over the icon shows “View recipe”. Left-clicking the icon opens the ingredient’s acquisition recipes in Crafting while preserving the working recipe, preparation mode and grid contents. The rest of the slot accepts ordinary item placement. The unavailable output has no book icon.

Show **Refresh recipe** next to the top-right grid cell whenever a pink ingredient is visible. Match the Quick Access button size and style. On click, fill missing slots from current supplies for the selected alternative. Leave any remaining hints visible. Hide the button when no hints remain.

When the player supplies a missing ingredient, its virtual representation is replaced by the real item. Removing a required real ingredient restores its missing-item representation while selected-recipe mode remains active.

If a player puts an incompatible item in a required slot or fills a position that must be empty, keep the recipe selected and highlight the conflicting slots. Allow the player to remove or replace those items normally. Suppress any other crafting result, including one that happens to match a partially filled grid. Restore the selected result when the grid matches again.

### 2.5 Max and bulk preparation

Keep **Max** visible next to the Inventory crafting grid. Enable it only when all of the following hold.

- A valid manual recipe is selected. A valid result in free crafting alone does not count as a selection.
- The grid has no conflicting items and can safely accommodate the recipe.
- The real ingredients in the grid and main inventory together cover at least one complete craft. Virtual icons never count.

Recheck these conditions whenever the selection or available stacks change and again on activation. A disabled button explains the reason on hover. If any condition fails, leave the grid, inventory, selection and preparation mode unchanged.

**Max** prepares the greatest number of complete crafts that fit the recipe proportions, available quantities and per-slot stack limits. Reuse matching ingredients already in the grid, count each available item only once and leave unnecessary surplus in the inventory. Never discard an existing stack or prepare a partial batch. The Crafting tab's **Max** action uses the same calculation for the displayed recipe after checking safe placement.

Preparing a batch creates no output. The player collects results through ordinary crafting interactions. Keep the remaining batch in the grid between collections. Do not replenish it, even if the player acquires more ingredients. After the last prepared craft, clear the selection and virtual indicators and return to free crafting. Any remaining real items stay in the grid.

### 2.6 Automatic replenishment

After an ordinary single-craft preparation, collecting a valid result automatically prepares the next craft. Reuse valid ingredients in the grid and draw only the missing amounts from the inventory. If supplies run short, show the missing components and unavailable result as virtual previews.

Replenishment stops when the selection is cancelled, replaced or switched to **Max**. Never refill a batch automatically.

### 2.7 Clear grid and cancel recipe

A clear-grid button is located next to the working grid, not in the quick-access toolbar.

Activating it cancels selected-recipe mode, removes all virtual ingredients and the virtual recipe-result preview, and returns real ingredients to the inventory as far as space permits. Items that cannot be returned remain in the working grid, including any unreturned part of a stack.

The grid then operates in free-crafting mode. No items are automatically destroyed or dropped. A valid ordinary crafting result may still appear if the remaining real items form a recipe.

### 2.8 Replacing a selected recipe

When the player selects a different manual recipe from the catalog, the previous grid contents must be safely accommodated before replacement.

If the previous real ingredients can be returned to the inventory, the grid is prepared for the new recipe. If they cannot all be returned, open the Crafting tab and display the requested recipe in the recipe book instead.

In the latter case, the previous working grid, its real and virtual items, its selected recipe and its preparation mode remain unchanged. Do not partially clear the grid as a side effect of a failed recipe replacement.

Provide controls for selecting alternative recipes next to the working grid. Selecting a machine recipe opens the Crafting tab instead of populating the working grid.

### 2.9 Quick-access toolbar

The toolbar is located below the main inventory and belongs to the Inventory tab. Possible actions include inventory sorting, combining partial stacks, home-point management, teleporting home and actions provided by additional mods. Unavailable actions are not displayed.

Show a gift icon to players with `privs`. It grants or revokes the player's own `give` privilege. Use the catalog filter highlight when active and describe the next action on hover. Show a sun icon to players with `settime`. It sets the world clock to 06:00 (6000). Additional mods can register icon buttons with tooltips. Keep Clear and Max next to the crafting grid.

## 3. Crafting tab (recipe book)

### 3.1 Layout and purpose

```text
+--------------------------------------+--------------------------+
| Inventory    Crafting    Settings    | Category filter icons    |
+--------------------------------------+--------------------------+
| Selected item / Recipe navigation    | Search                   |
| Acquisition recipe                   +--------------------------+
| Virtual inputs -> Process -> Outputs |                          |
| Previous / Next recipe               | Item catalog             |
| [Place Recipe] [Max] [Uses]          |                          |
+--------------------------------------+                          |
| Usage recipes / Reverse recipes      |                          |
| [ ][ ][ ][ ][ ][ ][ ][ ]             |                          |
| [ ][ ][ ][ ][ ][ ][ ][ ]             |                          |
| Usage pagination as needed           |                          |
+--------------------------------------+--------------------------+
|                                      | Previous | Page | Next   |
+--------------------------------------+--------------------------+
```

The Crafting tab is a dedicated reference interface, similar in purpose to the Unified Inventory recipe guide. It does not display the character preview, armor, offhand, working crafting grid, main inventory or quick-access toolbar.

Keep the selected item’s name in the player’s language. Hovering that heading shows the English name and registered ID, such as `default:stone`, on separate lines.

The upper part displays ways to obtain the selected item. The lower part replaces the main inventory with reverse recipes (ways to use the selected item as an ingredient).

### 3.2 Acquisition recipes

For manual crafting, display a virtual crafting grid with ingredients and the expected output. For machine processing, show the required machine, input items and quantities, output items and quantities, and applicable information such as fluids, byproducts, processing time and energy cost.

Support ordinary furnace cooking and the machine recipe families available in Luantorio and its add-ons. The recipe book must accommodate recipes with multiple outputs and relevant fluid inputs or outputs; it is not restricted to a 3 x 3 manual recipe format.

Provide controls to browse alternative recipes. If an item has no known acquisition recipe, display an appropriate message while keeping its usage recipes available.

### 3.3 Virtual items and navigation

All ingredients and results on this tab are virtual, regardless of inventory contents. Viewing a recipe never moves, consumes or creates real items. Virtual items cannot be picked up, dragged or used as working inventory slots.

Hovering displays the normal item tooltip. Left-clicking an ingredient, machine or result opens its acquisition recipes. A separate **Uses** button beside a recipe-book item opens its usage recipes. The **Uses** button by the displayed recipe targets the selected item and remains available for machine and cooking recipes and items with no known acquisition recipe.

The recipe book describes ingredients independently of the player's supplies. Reserve pink missing-item backgrounds for the working grid. The **Place Recipe** and **Max** controls indicate whether a manual recipe can be prepared.

### 3.4 Reverse recipes (usage recipes)

The lower area lists the recipes that use the selected item as an ingredient, including both manual and machine recipes. Each entry is represented by its resulting item. Distinct alternative recipes using the selected item have separate entries, even if they produce the same item.

Hovering over an entry displays a recipe preview in a tooltip, not merely the output item's name. The tooltip shows the actual recipe associated with the entry: its input arrangement or machine, ingredient quantities, results and applicable production parameters. Hovering does not navigate away or change the selected item.

Left-clicking a usage entry opens that specific recipe in the upper area. Its **Uses** button opens the usages of its resulting item. Both areas update to the new selection, with **Uses** bringing the lower area into focus. Show an empty state when there are no known uses.

### 3.5 Place Recipe and Max

For a manual recipe, show **Place Recipe** and **Max** beside the virtual grid. Hide both for machine and cooking recipes. These actions target the exact recipe on display, independently of the working selection.

Enable Place Recipe whenever the grid can be safely prepared, even with no ingredients. Max also requires at least one complete craft. Reuse matching grid contents for the same recipe. For a different recipe, apply the safe replacement rules in section 2.8. Recheck availability when the recipe or real stacks change and again on activation.

| Action | Behavior |
| --- | --- |
| Place Recipe | Open Inventory and prepare one craft with virtual hints for shortages and automatic replenishment. |
| Max | Open Inventory and prepare the largest complete batch under section 2.5. Return to free crafting after the batch. |
| Hover either disabled button | List missing ingredients and additional quantities, explain if the grid needs clearing on Inventory, or show both reasons. |
| Activate either button while unavailable | Keep the current tab, inventory, grid and working selection unchanged. |

Place Recipe moves available ingredients and shows missing ones as virtual hints, just like Inventory catalog selection. The hints do not supply real items or enable crafting.

## 4. Shared item catalog

The right panel contains, from top to bottom, category-filter buttons, a search field, a grid of item icons and page navigation.

Category filters are icon-only buttons with monochrome icons. Hovering shows the category name. The selected filter is distinguishable from inactive filters.

The default categories are All, Blocks, Resources, Logistics, Tools, Equipment, Food and Other. With Luantorio enabled, insert Components and Machines after Resources and Energy after Logistics. Providers can add primary and overlapping filters. Hide filters without catalog members. Keep visible filters stable as the player searches or toggles Craftable.

Hovering over a catalog item displays its normal item tooltip. The selected item is highlighted. Search, filtering and pagination remain available on every tab.

Each catalog item has one left-click target. Keep the item image free of action icons, including **Uses**, **Max** and the missing-ingredient book shortcut. No catalog or recipe-book action requires right-click, Shift or Aux1. Ordinary inventory slots retain their native controls.

### 4.1 Filter and sort

Place the sliders button after the search button. Open a menu over the item grid. Keep the categories, search and match count visible. Disable item and page actions underneath the menu. Highlight the sliders in amber when the menu is open or any option differs from its default.

| Control | Behavior |
| --- | --- |
| All items | Default. Keep every search and category match. |
| Craftable first | Keep every match and put items with enough ingredients first. |
| Craftable only | Keep only items with enough ingredients. |
| Sort by | Name in the player's interface language by default. Mod and Category group items before sorting them by name. |
| Reverse order | Reverse within each availability group. Default off. |
| Reset | Restore these options while preserving the category and query. |
| Done, × or sliders | Close the menu. Changes already apply immediately. |

An item qualifies if any manual recipe fits the 3 × 3 grid and there are enough actual units in main and craft for one operation. Handle repeated and overlapping groups without counting a unit twice. Ignore temporary grid conflicts and return capacity. Do not include machine-only or cooking-only products or assume that intermediate crafts have already happened. Apply these rules equally to ordinary and privileged players. Keep the existing click actions.

Filter and sort before pagination. Explicit option changes return to page one. Recheck availability when supplies change and clamp the current page when necessary. Retain the selected item even if filtered out.

## 5. Tab routing and preserved state

| Active tab | Catalog left-click | Result |
| --- | --- | --- |
| Inventory with `give` or `creative` | Any item | Give one full stack if it fits. Stay on Inventory and preserve the grid. |
| Inventory | Manual recipe | Select it and prepare one craft, showing any missing ingredients. |
| Inventory | Manual recipe but existing grid cannot be safely replaced | Open Crafting and preserve the working grid. |
| Inventory | Machine or cooking recipe | Open Crafting and display the acquisition recipe. |
| Inventory | No known recipe | Show that no acquisition recipe exists without populating the working grid. |
| Crafting | Any item | Remain in Crafting and display acquisition recipes. |
| Settings | Any item | Open Crafting and display acquisition recipes. |

If an item has both manual and machine acquisition recipes, prefer a manual recipe when initiating a craft from the Inventory tab. When choosing between manual recipes from the catalog, prefer one that can be prepared from the current grid and main inventory. If none is complete, prefer the safe arrangement with the highest proportion of filled ingredient slots. Keep recipe order for ties. The same preference applies to catalog clicks when browsing Crafting. Other recipes remain accessible through alternative-recipe navigation.

The Crafting tab never automatically switches to Inventory merely because the currently viewed recipe is manual. Successful **Place Recipe** and **Max** actions open Inventory. The player can also switch tabs manually at any time.

When leaving the Inventory tab, preserve the working grid, real items, virtual recipe placeholders, selected working recipe and preparation mode. Returning to Inventory restores that working context, with availability and the result reflecting the actual current contents. Recipe-book navigation is independent of the working recipe.

Provide Back and Forward navigation for previously viewed recipe-book items and recipes. Restoring a historical view does not move real items or overwrite the working crafting grid.

### 5.1 Closing the inventory and reconnecting

| State | Lifetime |
| --- | --- |
| Real crafting ingredients | Remain in the native player inventory across sessions. |
| Working recipe and preparation mode | Preserve while closing and reopening the form on the same connection. On disconnect or server restart, discard the selection, preparation mode, pending replenishment and batch count. Start in free crafting with the real grid unchanged. |
| Active tab, catalog category, query, availability, sort order, page, selected catalog item and recipe-book history | Preserve across tab changes and reopening during the current connection. Reset on reconnect. |
| User settings | Persist through their owning providers. |

## 6. Settings tab and mod pages

The Settings tab groups existing SFINV pages, including Luantorio settings and third-party inventory pages.

Within the left panel, show a list of mods that provide inventory pages and a subpanel containing the selected mod's original interface. If a mod provides multiple pages, expose those pages within its subpanel.

The compatibility target is the standard Minetest Game (MTG) inventory page system, `sfinv`. Existing mods that register pages for the standard MTG inventory should have their pages made available through the Luantorio inventory without requiring changes specific to Luantorio.

Preserve original page functionality, controls and inventory interactions. Show player inventory slots only when the page requests them. Omit providers with no eligible pages. Hide MTG’s built-in crafting and Recipes pages and the Creative All, Nodes, Tools and Items lists. Keep other provider pages eligible even when they include a filter control.

Keep `sfinv` enabled. Luantorio may override its presentation and navigation functions while preserving page registration, context, entry and exit callbacks, field handling and provider-requested refreshes. The shared catalog remains available alongside embedded pages. Selecting a catalog item opens Crafting without changing the working grid.

If a page cannot be embedded safely, open it in a standalone view with a **Return** button. Return restores the Settings tab, selected provider, catalog state and working context. The standalone view may temporarily occupy the catalog area.

### 6.1 Inventory provider conflicts

If another inventory replacement such as Unified Inventory or i3 is enabled alongside Luantorio Inventory, refuse to start. Identify the conflicting providers and explain that only one inventory replacement can be enabled. Standard `sfinv` and mods that contribute pages are compatible providers of page content.

## 7. Player preferences

Providers register their controls through SFINV. Each provider owns its labels, input validation, saved choices and refreshes. The same pages work in stock SFINV and in Luantorio Inventory.

| Page | Setting | Control | Provider |
| --- | --- | --- | --- |
| Offhand | Swap-hands shortcut | Dropdown | `luantorio_offhand` |
| Character | Show body in first person | Checkbox | `luantorio_character_luantorio` using `luantorio_character_mtg` |

The offhand shortcut selector should expose the existing choices: Sneak + Aux1, Sneak + Zoom, Aux1 + Zoom, Zoom, Aux1 and Disabled. The first-person body toggle should control the same preference as the existing `/mtgbodyfp on` and `/mtgbodyfp off` commands. Do not create conflicting copies of these preferences.

The Character page is available when both Character add-ons are enabled with SFINV. It has no player slots. A change updates the active character and persists for the next connection. The separate `/mtgbody` command still controls the entire character for this connection. The page remains available when specialized drill visuals are disabled.

## 8. Interface invariants and acceptance scenarios

The [acceptance report](../../tests/inventory/release/README.md#acceptance-matrix) follows the row order below.

| Scenario | Expected behavior |
| --- | --- |
| Both equipment mods are absent | Armor and offhand slots remain visible, disabled and explain their required mods on hover. |
| Manual recipe with some missing ingredients is selected from Inventory | Available ingredients move into the grid; missing ones and the unavailable output are virtual; nothing can be crafted prematurely. |
| Player clicks the book icon on a missing ingredient | Crafting opens for that ingredient. The working recipe, mode and real items remain intact. |
| Player places a real ingredient beside the icon in the same slot | Placement succeeds without navigation. The placeholder and icon disappear. |
| A partial or conflicting grid matches another recipe | The selection remains active, conflicting slots are highlighted and the unrelated output cannot be collected. |
| No valid selection, a conflicting grid or insufficient ingredients | Inventory Max is disabled. Clicking it moves nothing. |
| Grid and inventory together contain exactly one complete craft | Inventory Max is available, even if neither source alone covers the recipe. |
| Max is activated with enough ingredients for several crafts | Prepare proportional stacks up to slot limits. No result is produced on activation. |
| Player collects part of a batch, then finishes it | No automatic refill occurs. The last craft returns the grid to free crafting. |
| A result is collected after ordinary preparation | Replenish the selected recipe as far as available ingredients allow. |
| Grid is cleared while the inventory is full | Virtual items disappear; real items are returned only as space permits; any remainder stays in the grid. |
| A different recipe is selected but previous ingredients cannot be returned | Crafting opens with the new recipe; the previous working context remains intact. |
| A manual recipe is viewed while Crafting is active | It remains a virtual recipe; no real items are moved. |
| A reverse recipe is hovered | A complete preview of that specific recipe appears without navigation. |
| Player selects Uses beside a recipe-book item | Both areas show that item with emphasis on its usage recipes. The working grid is unchanged. |
| Place Recipe or recipe-book Max is disabled | Hover explains shortages, unavailable grid state, or both. Clicking changes nothing. |
| A book action successfully prepares a manual recipe | Place Recipe starts single-craft replenishment. Max prepares a finite batch. |
| A player browses Settings or Crafting with a filled working grid | The working grid remains preserved when the player returns to Inventory. |
| An MTG mod registers its own inventory page | Embed a compatible page with working controls. Otherwise provide a standalone view with Return. |
| A second inventory replacement is enabled | Startup fails with a message identifying the conflict. |
| Player reconnects during a batch or the server restarts | Reset the selection, preparation mode, catalog and book history. Keep real ingredients in their native slots and resume free crafting. |

## 9. Implementation boundary and repository references

This document defines the approved interaction design. The visual theme, exact icon artwork, dimensions and scaling remain open.

Before release, verify the book icon and native slot hit areas together on the target Luanti client. Check that placing an ingredient outside the icon still works at supported interface scales. Verify recipe tooltips, character preview, bulk completion, reconnects and third-party page compatibility in the integrated interface.

Relevant repository references follow.

- [Workspace rules](https://github.com/randomei/luantorio/blob/main/AGENTS.md)
- [Architecture index](https://github.com/randomei/luantorio/blob/main/docs/architecture/README.md)
- [Machine and recipe architecture](https://github.com/randomei/luantorio/blob/main/docs/architecture/machines.md#luantorio-inventory-recipe-guide) and [core adapter](https://github.com/randomei/luantorio/blob/main/luantorio_inventory.lua)
- [Inventory provider API](../../API.md) and [standalone verification](../../tests/inventory/standalone/README.md)
- [Existing Unified Inventory integration](https://github.com/randomei/luantorio/blob/main/unified_inventory.lua)
- [Manual crafting registrations](https://github.com/randomei/luantorio/blob/main/crafts.lua)
- [Offhand architecture](https://github.com/randomei/luantorio/blob/main/docs/architecture/offhand.md) and [existing controls](https://github.com/randomei/luantorio/blob/main/addons/luantorio_offhand/controls.lua)
- [Character architecture](https://github.com/randomei/luantorio/blob/main/docs/architecture/character.md), [Character page](https://github.com/randomei/luantorio/blob/main/addons/luantorio_character_luantorio/settings.lua) and [MTG preference API](https://github.com/randomei/luantorio/blob/main/addons/luantorio_character_mtg/init.lua)

See the [inventory architecture](inventory.md) for implementation details and [integrated verification](../../tests/inventory/release/README.md) for test results.
