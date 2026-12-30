local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local inventory = "sfinv:crafting"
local prefix = "luantorio_inventory_prepare_"
local preparation = {}

local function reason(plan)
    local lines, counts, order = {}, {}, {}
    if plan.reason == "return_space" or plan.reason == "conflict" then
        lines[1] = S("Clear the crafting grid on Inventory")
    end
    for i = 1, 9 do
        local missing = plan.missing[i]
        if missing then
            local name = missing.name
            if not counts[name] then order[#order + 1] = name end
            counts[name] = (counts[name] or 0) + missing.count
        end
    end
    for _, name in ipairs(order) do
        local title = name
        if name:sub(1, 6) ~= "group:" then
            local description = ItemStack(name):get_short_description()
            if description ~= "" then title = description end
        end
        lines[#lines + 1] = S("Missing @1 × @2", title, counts[name])
    end
    if not lines[1] then return S("Cannot prepare this recipe") end
    return table.concat(lines, "\n")
end

function preparation.render(player, context, page)
    local working = context.luantorio_inventory_working
    local book = context.luantorio_inventory_book
    local entry = page ~= inventory and book and book.current
    local recipe = entry and entry.recipe or (page == inventory and working and working.recipe)
    local row = recipe and luantorio_inventory.recipes.get(recipe)
    local manual = row and row.family == "manual"
    context.luantorio_inventory_preparation = nil
    if page ~= inventory and not manual then return "" end
    local state = {working = working, recipe = recipe, entry = entry, actions = {}}
    context.luantorio_inventory_preparation = state
    local inv = player:get_inventory()
    local t, shortage = {}, nil
    local function button(action, x, y, w, text)
        local operation = action == "place" and "select" or action
        local plan, tooltip
        if manual then
            -- If even one craft lacks ingredients, Max has the same
            -- shortage. Never reuse this render-time result for a commit.
            plan = shortage or luantorio_inventory.plan(inv, {
                action = operation, recipe = recipe, selected = working and working.recipe,
            })
            if action == "place" and plan.ok and next(plan.missing) then shortage = plan end
            state.before = plan.before
        end
        local partial = operation == "select" and plan and plan.ok and next(plan.missing) ~= nil
        local enabled = plan and plan.ok and (partial or plan.crafts > 0)
        if enabled and not partial then
            local result = core.get_craft_result({method = "normal", width = 3, items = plan.after.craft})
            enabled = result.item:equals(ItemStack(row.outputs[1].stack))
        end
        local key = prefix .. action
        local color = enabled and (action == "max" and "#654d30" or "#365852") or "#2a3845"
        t[#t + 1] = ("image[%g,%g;%g,0.67;luantorio_inventory_bg_%s.png^[multiply:%s]"):format(x, y, w, action, color)
        if enabled then
            state.actions[key] = operation
            local ink = action == "max" and "#ffca72" or "#a1efdb"
            t[#t + 1] = ("style[%s;font=normal;font_size=*1;textcolor=%s]button[%g,%g;%g,0.67;%s;%s]"):
                format(key, ink, x, y, w, key, F(text))
            tooltip = action == "max" and S("Batch size · @1", plan.crafts) or S("Prepare one craft and replenish")
            if partial then tooltip = tooltip .. "\n" .. reason(plan) end
            t[#t + 1] = ("tooltip[%s;%s]"):format(key, F(tooltip))
        else
            tooltip = plan and reason(plan) or S("Select a manual recipe first")
            t[#t + 1] = ("style_type[label;halign=center;textcolor=#a8b9c9]label[%g,%g;%g,0.67;%s]" ..
                "tooltip[%g,%g;%g,0.67;%s]"):format(x, y, w, F(text), x, y, w, F(tooltip))
        end
    end
    if page == inventory then
        button("max", 6.51, 4.98, 1.43, S("Max"))
    else
        button("place", 5.57, 5.69, 2.92, S("Place Recipe"))
        button("max", 8.62, 5.69, 1.43, S("Max"))
    end
    return table.concat(t)
end

function preparation.changed(player, view)
    local state = view.preparation
    if not state then return false end
    if state.working ~= view.context.luantorio_inventory_working then return true end
    if not state.before then return false end
    local inv = player:get_inventory()
    for list, old in pairs(state.before) do
        local now = inv:get_list(list)
        if not now or #now ~= #old then return true end
        for i, stack in ipairs(old) do
            if not stack:equals(now[i]) then return true end
        end
    end
    return false
end

function preparation.receive(player, view, key)
    local state = view.preparation
    local action = state and state.actions[key]
    if not action then return end
    local context = view.context
    if state.entry then
        local book = context.luantorio_inventory_book
        if not book or state.entry ~= book.current or state.recipe ~= book.current.recipe then return end
    elseif not state.working or state.working.recipe ~= state.recipe then
        return
    end
    if not preparation.changed(player, view) then
        local commit = luantorio_inventory.stage(player, action, state.recipe)
        if commit and commit() then
            context.luantorio_inventory_notice = nil
            if state.entry then return sfinv.set_page(player, inventory) end
        end
    end
    sfinv.set_player_inventory_formspec(player, context)
end

return preparation
