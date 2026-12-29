-- Only the engine consumes items and produces results. It calls on_craft
-- once per operation, before placing output and distributing replacements.
local function replacements(old, inv)
    local expected = {}
    local grid = inv:get_list("craft")
    for i, stack in ipairs(grid) do
        if not stack:is_empty() and not stack:peek_item():equals(old[i]:peek_item()) then
            local _, after = core.get_craft_result({method = "normal", width = 3, items = old})
            for slot, item in ipairs(after.items) do
                if not item:is_empty() and not item:peek_item():equals(old[slot]:peek_item())
                    and item:equals(grid[slot]) then
                    expected[slot] = item
                end
            end
            break
        end
    end
    return expected
end

return function(current, stage)
    core.register_on_craft(function(_, player, old, inv)
        local session = current(player)
        if not session or not session.view or session.grid_busy then return end
        local context = session.view.context
        local working = context.luantorio_inventory_working
        if not working then return end
        local location = inv:get_location()
        if location.type ~= "player" or location.name ~= player:get_player_name() then return end

        local mode, recipe = working.mode, working.recipe
        if mode == "max" then
            if working.remaining <= 0 then return end
            working.remaining = working.remaining - 1
            if working.remaining > 0 then return end
        elseif mode == "ordinary" then
            -- The last callback in a repeated craft has the final grid.
            working.replacements = replacements(old, inv)
        else
            return
        end
        if working.pending then return end
        working.pending = luantorio_inventory.after(player, 0, function(live)
            working.pending = nil
            if session.view.context ~= context or context.luantorio_inventory_working ~= working
                or working.mode ~= mode or working.recipe ~= recipe then return end
            if mode == "max" then
                -- Retire the selection without Clear's return-to-main moves.
                context.luantorio_inventory_working = nil
                session.grid_revision = (session.grid_revision or 0) + 1
                local inventory = live:get_inventory()
                inventory:set_list("craft", inventory:get_list("craft"))
            else
                local commit = stage(current, live, "refill", recipe, working.replacements)
                working.replacements = nil
                if commit then commit() end
            end
        end)
    end)
end
