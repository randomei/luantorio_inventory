-- Compile the recipe index once. Each bit is one occupied input, regardless
-- of the slot's current position in the player's physical crafting grid.
local covers = dofile(core.get_modpath("luantorio_inventory") .. "/allocation.lua").covers
local manual

local function compile(index)
    local result, selectors = {}, {}
    for _, id in ipairs(index.ids()) do
        local row = index.get(id)
        if row.family == "manual" then
            local n, width = #row.inputs, row.width
            if n > 0 and n <= 9 and width <= 3 and (width == 0 or row.inputs[n].slot <= width * 3) then
                local masks = {}
                for i, input in ipairs(row.inputs) do
                    local key = input.name
                    if not selectors[key] then
                        selectors[key] = key:sub(1, 6) == "group:" and index.members(key) or {key}
                    end
                    for _, name in ipairs(selectors[key]) do
                        masks[name] = (masks[name] or 0) + 2^(i - 1)
                    end
                end
                result[#result + 1] = {id = id, name = row.outputs[1].name, masks = masks, full = 2^n - 1}
            end
        end
    end
    return result
end

local function same(a, b)
    if not b then return false end
    for name, n in pairs(a) do if b[name] ~= n then return false end end
    for name in pairs(b) do if not a[name] then return false end end
    return true
end

-- Cache per connection. Moving ingredients between the grid and main,
-- splitting stacks and changing wear don't change these totals.
return function(inv, context)
    local index = luantorio_inventory.recipes
    if not index.ready() then return nil end
    manual = manual or compile(index)
    local counts = {}
    for _, list in ipairs({"main", "craft"}) do
        for _, stack in ipairs(inv:get_list(list) or {}) do
            if not stack:is_empty() then
                local name = stack:get_name()
                counts[name] = (counts[name] or 0) + stack:get_count()
            end
        end
    end
    local old = context.luantorio_inventory_availability
    if old and same(counts, old.counts) then return old.available end
    local available = {}
    for _, recipe in ipairs(manual) do
        if not available[recipe.name] and covers(recipe.masks, recipe.full, counts) then
            -- Same order as acquisitions(). Keep the first complete manual
            -- recipe so a catalog click can try it before planning alternatives.
            available[recipe.name] = recipe.id
        end
    end
    if old and same(available, old.available) then available = old.available end
    context.luantorio_inventory_availability = {counts = counts, available = available}
    return available
end
