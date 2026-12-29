local allocation = dofile(core.get_modpath("luantorio_inventory") .. "/allocation.lua")
local actions = {select = true, place = true, refill = true, max = true, clear = true}

local function copy(list)
    local result = {}
    for i, stack in ipairs(list) do result[i] = ItemStack(stack) end
    return result
end

-- Merge exact stacks before opening empty main slots. InvRef:add_item and
-- room_for_item can route through Offhand, so neither belongs in a plan.
local function insert(main, stack)
    if stack:is_empty() then return end
    local unit = stack:peek_item()
    for pass = 1, 2 do
        for _, dst in ipairs(main) do
            if (pass == 1 and dst:peek_item():equals(unit)) or (pass == 2 and dst:is_empty()) then
                stack:replace(dst:add_item(stack))
                if stack:is_empty() then return end
            end
        end
    end
end

local function clear(before)
    local after = {main = copy(before.main), craft = copy(before.craft)}
    local returns = {fits = true, moved = {}, remaining = {}}
    for i, stack in ipairs(after.craft) do
        insert(after.main, stack)
        returns.moved[i] = before.craft[i]:get_count() - stack:get_count()
        if not stack:is_empty() then
            returns.fits = false
            returns.remaining[i] = ItemStack(stack)
        end
    end
    return after, returns
end

local function draw(destination, source, quantity)
    if quantity <= 0 or source:is_empty() then return end
    local count = math.min(quantity, source:get_count())
    local leftover = destination:add_item(source:take_item(count))
    assert(leftover:is_empty(), "Invalid inventory allocation")
end

-- The matching selector for an existing shapeless cell can change once the
-- other ingredients are known. Swap the requirements, not the real stacks.
local function align(grid, by_slot, plan)
    for i, stack in ipairs(grid) do
        if not stack:is_empty() then
            local unit = stack:peek_item()
            if not by_slot[i] or not unit:equals(by_slot[i].unit) then
                for j = 1, 9 do
                    if by_slot[j] and unit:equals(by_slot[j].unit) and not unit:equals(grid[j]:peek_item()) then
                        by_slot[i], by_slot[j] = by_slot[j], by_slot[i]
                        plan.required[i], plan.required[j] = plan.required[j], plan.required[i]
                        plan.missing[i], plan.missing[j] = plan.missing[j], plan.missing[i]
                        break
                    end
                end
            end
        end
    end
end

local function prepare(lists, choice, plan, shapeless)
    local grid = copy(lists.craft)
    local after = {main = copy(lists.main), craft = {}}
    local batch = choice.batch
    local by_slot = {}
    while choice.pool do
        for i = 1, 9 do
            if bit.band(choice.assigned, 2^(i - 1)) ~= 0 then by_slot[i] = choice.pool end
        end
        choice = choice.prev
    end
    if shapeless then align(grid, by_slot, plan) end

    -- Reserve matching cells before moving spare units between repeated slots.
    for i = 1, 9 do
        after.craft[i] = ItemStack()
        local pool = by_slot[i]
        if pool and pool.unit:equals(grid[i]:peek_item()) then draw(after.craft[i], grid[i], batch) end
    end
    for i, dst in ipairs(after.craft) do
        local pool = by_slot[i]
        if pool and dst:get_count() < batch then
            for _, src in ipairs(grid) do
                if pool.unit:equals(src:peek_item()) then draw(dst, src, batch - dst:get_count()) end
            end
            for _, slot in ipairs(pool.main) do
                draw(dst, after.main[slot], batch - dst:get_count())
            end
            assert(dst:get_count() == batch, "Incomplete inventory allocation")
        end
    end
    for i, rest in ipairs(grid) do
        if plan.action ~= "max" and not rest:is_empty() then
            -- A normal placement only tops up missing ingredients. Leave any
            -- compatible surplus where the player put it.
            if rest:peek_item():equals(after.craft[i]:peek_item()) then
                draw(after.craft[i], rest, after.craft[i]:get_free_space())
            end
        end
        insert(after.main, rest)
        if not rest:is_empty() then return end
    end
    return after
end

local function blocked(plan, reason)
    plan.reason = reason
    return plan
end

-- request.selected is the working recipe ID, independent of book navigation.
-- Only ok plans have an after-image. No part of this module commits it.
return function(inv, request)
    local action, recipe = request.action, request.recipe
    local plan = {ok = false, action = action, recipe = recipe, selected = request.selected,
        conflicts = {}, missing = {}, crafts = 0}
    if not actions[action] then return blocked(plan, "invalid_action") end
    local before = {main = inv:get_list("main"), craft = inv:get_list("craft")}
    if not before.main or not before.craft or #before.craft ~= 9 then return blocked(plan, "invalid_lists") end
    plan.before = before
    local cleared, returns = clear(before)
    plan.returns = returns
    if action == "clear" then
        plan.ok, plan.after = true, cleared
        return plan
    end

    local row = luantorio_inventory.recipes.get(recipe)
    if not row or row.family ~= "manual" or #row.inputs < 1 or #row.inputs > 9 or row.width > 3 then
        return blocked(plan, "invalid_recipe")
    end
    local replacing = request.selected ~= recipe
    if action == "refill" and replacing then return blocked(plan, "stale_refill") end
    plan.replacing = replacing
    local lists = replacing and cleared or before
    -- A blocked replacement still needs an independent shortage report.
    -- Count all ingredients as potentially returned, with no old grid layout.
    local grid = lists.craft
    if replacing and not returns.fits then
        grid = {}
        for i = 1, 9 do grid[i] = ItemStack() end
    end
    plan.required = allocation.layout(row, grid, plan.conflicts)
    if not plan.required then return blocked(plan, "invalid_recipe") end
    -- A native craft can leave a container in the consumed ingredient's
    -- slot. Return only verified replacements, in the same commit as refill.
    if action == "refill" and request.replacements and next(plan.conflicts) then
        lists = {main = copy(before.main), craft = copy(before.craft)}
        for i = 1, 9 do
            if plan.conflicts[i] then
                local expected = request.replacements[i]
                local stack = lists.craft[i]
                if not expected or not stack:equals(expected) then return blocked(plan, "conflict") end
                insert(lists.main, stack)
                if not stack:is_empty() then return blocked(plan, "return_space") end
            end
        end
        plan.conflicts = {}
        plan.required = allocation.layout(row, lists.craft, plan.conflicts)
    end
    local choice, missing = allocation.allocate(lists, plan.required, plan.conflicts, action == "max")
    plan.missing = missing
    if replacing and not returns.fits then return blocked(plan, "return_space") end
    if next(plan.conflicts) then return blocked(plan, "conflict") end
    if not choice then return blocked(plan, "return_space") end
    if next(missing) and (action == "max" or action == "place") then return blocked(plan, "missing") end
    local after = prepare(lists, choice, plan, row.width == 0)
    if not after then return blocked(plan, "return_space") end
    plan.ok, plan.after = true, after
    if not next(missing) then plan.crafts = choice.batch end
    return plan
end
