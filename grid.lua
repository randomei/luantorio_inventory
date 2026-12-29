-- Only server-created plans can reach the writer. Both lists belong to the
-- same player. Never route a return through InvRef:add_item (Offhand).
local lists = {"main", "craft"}

local function equal(a, b)
    if not a or #a ~= #b then return false end
    for i, stack in ipairs(a) do
        if not stack:equals(b[i]) then return false end
    end
    return true
end

local function matches(inv, snapshot)
    for _, list in ipairs(lists) do
        if not equal(inv:get_list(list), snapshot[list]) then return false end
    end
    return true
end

-- Reserve unchanged units in place, then pair each debit with an exact
-- credit. This describes real moves even when a replacement reuses items
-- that the planner temporarily returned to main on its private copies.
local function moves_for(plan)
    local sources, targets, moves = {}, {}, {}
    for _, list in ipairs(lists) do
        for i, before in ipairs(plan.before[list]) do
            local after = plan.after[list][i]
            if not before:equals(after) then
                local from, to = before:get_count(), after:get_count()
                if before:peek_item():equals(after:peek_item()) then
                    local kept = math.min(from, to)
                    from, to = from - kept, to - kept
                end
                if from > 0 then
                    sources[#sources + 1] = {list = list, index = i, unit = before:peek_item(), count = from}
                end
                if to > 0 then
                    if after:get_count() > after:get_stack_max() then return end
                    targets[#targets + 1] = {list = list, index = i, unit = after:peek_item(), count = to}
                end
            end
        end
    end
    for _, source in ipairs(sources) do
        for _, target in ipairs(targets) do
            if target.count > 0 and source.unit:equals(target.unit) then
                local count = math.min(source.count, target.count)
                moves[#moves + 1] = {
                    from_list = source.list, from_index = source.index,
                    to_list = target.list, to_index = target.index, count = count,
                }
                source.count, target.count = source.count - count, target.count - count
                if source.count == 0 then break end
            end
        end
        if source.count > 0 then return end
    end
    for _, target in ipairs(targets) do
        if target.count > 0 then return end
    end
    return moves
end

local function allowed(player, inv, moves)
    for _, move in ipairs(moves) do
        for _, callback in ipairs(core.registered_allow_player_inventory_actions) do
            local ok, limit = pcall(callback, player, "move", inv, table.copy(move))
            if not ok then
                core.log("warning", "[luantorio_inventory] Inventory permission failed: " .. tostring(limit))
                return false
            end
            if limit ~= nil and not (type(limit) == "number" and limit >= move.count) then return false end
        end
    end
    return true
end

local function notify(player, inv, moves)
    for _, move in ipairs(moves) do
        for _, callback in ipairs(core.registered_on_player_inventory_actions) do
            local ok, err = pcall(callback, player, "move", inv, table.copy(move))
            if not ok then
                core.log("warning", "[luantorio_inventory] Inventory observer failed: " .. tostring(err))
            end
        end
    end
end

-- No callbacks between writes. Check readback even if a setter reports
-- success. Include the failing write itself in case it threw after storing.
local function write(inv, plan)
    local attempted = {}
    local selection_changed = plan.action == "clear" and plan.selected ~= nil
        or plan.action ~= "clear" and plan.selected ~= plan.recipe
    local ok = pcall(function()
        for _, list in ipairs(lists) do
            -- Changing the selection can change prediction even with identical real stacks.
            if not equal(plan.before[list], plan.after[list])
                or (list == "craft" and selection_changed) then
                attempted[#attempted + 1] = list
                assert(inv:set_list(list, plan.after[list]) ~= false)
                assert(equal(inv:get_list(list), plan.after[list]))
            end
        end
    end)
    if ok then return true end
    for i = #attempted, 1, -1 do
        local list = attempted[i]
        for index, stack in ipairs(plan.before[list]) do
            if not inv:get_stack(list, index):equals(stack) then
                pcall(inv.set_stack, inv, list, index, stack)
            end
        end
    end
    if not matches(inv, plan.before) then
        core.log("error", "[luantorio_inventory] Grid rollback failed for " .. inv:get_location().name)
        return false, "rollback_failed"
    end
    return false, "write_failed"
end

local function selection(plan)
    if plan.action == "clear" then return nil end
    local batch = plan.action == "max"
    return {
        recipe = plan.recipe, mode = batch and "max" or "ordinary",
        remaining = batch and plan.crafts or nil, virtual = plan.missing,
    }
end

local function live(player, session, view)
    if not player:is_player() or player:get_hp() <= 0 or session.view ~= view then return false end
    local name = player:get_player_name()
    return core.get_player_by_name(name) == player and sfinv.contexts[name] == view.context
        and view.context.page == view.page
end

-- Bind one attempt to this connection, render and working selection. The
-- caller gets a one-shot function, never writable authority over the plan.
return function(current, player, action, recipe, replacements)
    local session = current(player)
    if not session or not session.view or not live(player, session, session.view) then return nil, "stale" end
    if session.grid_busy then return nil, "busy" end
    local view, revision = session.view, session.grid_revision
    local context = view.context
    local working = context.luantorio_inventory_working
    local selected, mode = working and working.recipe, working and working.mode
    if action == "refill" and mode ~= "ordinary" then return nil, "stale_refill" end

    local inv = player:get_inventory()
    local request = {action = action, recipe = recipe, selected = selected, replacements = replacements}
    local plan = luantorio_inventory.plan(inv, request)
    if not plan.ok then return nil, plan.reason end
    local moves = moves_for(plan)
    if not moves then return nil, "invalid_transfer" end

    local function valid()
        if current(player) ~= session or not live(player, session, view)
            or session.grid_revision ~= revision or context.luantorio_inventory_working ~= working
            or (working and (working.recipe ~= selected or working.mode ~= mode)) then return false end
        local location = inv:get_location()
        return location.type == "player" and location.name == player:get_player_name() and matches(inv, plan.before)
    end

    local function commit()
        if not valid() then return false, "stale" end
        if not allowed(player, inv, moves) then return false, "denied" end
        -- A permission callback can change the inventory, page or selection.
        if not valid() then return false, "stale" end
        local check = luantorio_inventory.plan(inv, request)
        if not check.ok or check.crafts ~= plan.crafts or not equal(check.after.main, plan.after.main)
            or not equal(check.after.craft, plan.after.craft) then return false, "stale" end
        if check.crafts > 0 then
            local row = luantorio_inventory.recipes.get(recipe)
            local result = core.get_craft_result({method = "normal", width = 3, items = check.after.craft})
            if not result.item:equals(ItemStack(row.outputs[1].stack)) then return false, "recipe_changed" end
        end
        local ok, reason = write(inv, check)
        if not ok then return false, reason end
        context.luantorio_inventory_working = selection(check)
        session.grid_revision = (revision or 0) + 1
        notify(player, inv, moves)
        return true
    end

    local used = false
    return function()
        if used then return false, "stale" end
        used = true
        if session.grid_busy then return false, "busy" end
        session.grid_busy = true
        local ok, success, reason = pcall(commit)
        session.grid_busy = nil
        if not ok then
            core.log("error", "[luantorio_inventory] Grid commit failed: " .. tostring(success))
            return false, "commit_failed"
        end
        return success, reason
    end
end
