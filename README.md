# Luantorio Inventory

## Installation and conflicts

Place this directory in the Luanti mods folder as `luantorio_inventory`. Enable it for a Minetest Game world on Luanti 5.18.1 with MTG’s `sfinv` enabled. Restart the world. The inventory works on its own. Luantorio, armor, Offhand and Character are optional.

Enable only one inventory replacement. If `unified_inventory` or `i3` is enabled alongside this mod, startup stops and names the conflict. Disable the competing replacement or disable this mod, then restart. Returning to SFINV keeps your real main inventory and crafting stacks.

When Luantorio is enabled it adds its machine recipes and three filters, **Components**, **Machines** and **Energy**. Other mods may contribute their own entries through the [public API](API.md).

## Inventory and equipment

Open Inventory to move stacks and craft manually using the native grid. The first row is the hotbar. Shift-click moves stacks between the main inventory and the grid. Switching tabs and closing the form leave the grid in place. Click **Clear** beside the grid to cancel the selected recipe and return ingredients to your main inventory. If space runs out, the rest stays in the grid.

Drop a stack or a split portion onto **Trash** below the crafting result to delete it permanently. There is no confirmation or undo. Shift-click never sends items to Trash.

Equip armor in the four slots to the left of the character or the two armor slots at the upper right. 3d Armor decides what fits. Each piece moves to its matching position on screen. The hand at the lower right holds your Offhand stack. Shift-click equipment to return it to your main inventory. Hover a disabled slot to see which mod it needs.

The preview shows your skin and supported armor, including shields. Items attached separately in the world, such as a torch in your left hand, appear in their slot only.

## Quick access

Look below the four inventory rows on Inventory. With `privs`, click the gift to grant yourself the `give` privilege. An amber gift means you have it. Click again to revoke it. This changes your actual privilege and persists across reconnects. Players with `creative` can still take catalog stacks independently.

With `settime`, click the sun to set the world clock to 06:00 (6000) for everyone. Hover over each icon to see its action.

## Catalog and search

The catalog is shared across all three tabs. Hover a category icon for its name. Search for part of an English or Russian item name or an item ID (such as `steel_ingot` or `default:steel_ingot`) and press Enter or click the magnifier. The × button clears the search. Use the arrows to change pages. Left-click an item to highlight it. Your category, submitted search, page and selection last until disconnect.

Click the **sliders** beside the magnifier to open **Filter & Sort**. Choose **Craftable first** to keep every match and put ready items at the top, or **Craftable only** to hide everything else. **All items** turns off the availability check. The filter counts ingredients in your main inventory and crafting grid for one manual craft. It ignores cooking, machines and intermediate items you could make later. A full inventory or a blocked grid can still prevent placement.

Sort by **Name**, **Mod** or **Category**. Names follow the interface language. **Reverse order** keeps the craftable group first. Options apply immediately. **Done** closes the menu and **Reset** restores the defaults while keeping your category and search. An amber sliders button indicates an open menu or non-default options. Your choices reset on disconnect. The filter never moves your items.

When an item has several manual recipes, the catalog prefers one you can make with the ingredients in your inventory and crafting grid. If none is complete, it prefers the one with the highest proportion of filled slots. Ties follow the usual recipe order.

On **Inventory**, if you have the `give` or `creative` privilege, left-click a catalog item to receive one full stack. For tools this is usually one item. If the stack won’t fit, you’ll see a message and receive nothing. Your crafting grid stays intact. To prepare a recipe, use **Place Recipe** on Crafting.

See the [architecture](docs/architecture/inventory.md), [interface concept](docs/architecture/inventory-concept.md) and [verification reports](tests/inventory).

## Guided crafting and recipe book

Without either privilege, click a catalog item on Inventory to prepare one craft with the ingredients you have. Pink slots show what’s missing. Click **Refresh recipe** at the top right of the grid to fill them from your inventory without switching recipes. Click the small book to look up an ingredient or place a stack anywhere else in its slot. Remove items outlined in red. Collect the result once the pink preview disappears.

Use the arrows below the grid to change recipes. Digging, cooking and machine recipes open in Crafting. If your inventory cannot hold all the ingredients from the previous recipe, the new recipe opens in Crafting and your grid stays intact. Ordinary recipes automatically replenish one craft after collection. If you run short, the grid shows the missing ingredients.

Choose an item from the catalog on Crafting or Settings to open the recipe book. The top diagram shows how to obtain the item. The arrows beside its heading switch recipes. The lower tiles show what you can make with it. Hover a tile for its recipe preview or click to open that exact recipe.

Hover the item name at the top of **Crafting** to see its English name and registered ID, such as **Stone** and `default:stone`. This works in the Russian interface too.

Select an ore in **Crafting** to open its **Info page**. Natural generation shows the host rock, Y range, minimum pickaxe and drops for the current world. Underground ranges read from shallow to deep. Hover over the depth for individual bands and cluster details, or over the pickaxe for suitable tools. Click an item in the page to open its entry. The arrows cycle through Info pages and recipes.

Select a lump to see which ore drops it. The pickaxe marks a **Digging** recipe. The heading shows known drop chances, such as a 1 in 16 chance of flint from gravel. Click the ore to explore its other uses.

Click an ingredient, machine or product to see how to get it. The branching arrows beside the icons show uses. The **Uses** button does this for the item in the title. Back and Forward at the upper left restore earlier diagrams and usage pages. Browsing leaves the Inventory grid untouched.

In Crafting, **Place Recipe** prepares the displayed manual recipe and opens Inventory. Available ingredients move into the grid. Missing ingredients appear as virtual hints, even when you have none of the ingredients. **Max** on either tab prepares the largest complete batch your ingredients and stack limits allow. Hover a disabled button to see what’s missing or blocking the grid. Collect the results normally or Shift-click to craft several at once. Batches never refill automatically. Finishing the batch returns you to free crafting and leaves any extra items in their slots.

Closing and reopening Inventory keeps the current recipe and batch. Reconnecting or restarting the server returns you to free crafting with the real stacks still in place.

## Settings

Open **Settings** to find inventory pages grouped by mod. Use the arrows to switch between pages from the same mod. Pages show player inventory slots only when the mod requests them. On embedded pages you can still search the catalog or open Crafting. Larger or incompatible pages open separately. **Return** takes you back to Settings with the last page highlighted.

Choose **Character** to show or hide your body in first person. This uses the same saved preference as `/mtgbodyfp on` and `/mtgbodyfp off`. Enable Character Tools (`luantorio_character_luantorio`) and the MTG reference pack (`luantorio_character_mtg`) alongside Character Core for this page. Choose **Offhand** to change the swap shortcut when that add-on is enabled.

Settings omits MTG’s Recipes and Creative All, Nodes, Tools and Items pages.

## For mod authors

See the [public API and examples](API.md) for machine types, custom recipes, fluids, item filters, classification and inventory pages. SFINV remains the page registration API.
