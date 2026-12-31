local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local path = core.get_modpath("luantorio_inventory")
local layout = dofile(path .. "/allocation.lua").layout
local display = dofile(path .. "/recipe_display.lua")
local glyph = dofile(path .. "/glyph.lua")
local inventory = "sfinv:crafting"
local prefix = "luantorio_inventory_grid_"
local guided = {}

-- Check the actual cells, never a new allocation from main. A partial grid
-- can itself be another valid recipe, even one yielding the same item.
local function inspect(working, grid)
    local row = luantorio_inventory.recipes.get(working.recipe)
    if not row or row.family ~= "manual" or not grid or #grid ~= 9 then return end
    local conflicts, missing = {}, {}
    local required = layout(row, grid, conflicts)
    if not required then return end
    for i, selector in pairs(required) do
        if grid[i]:is_empty() then missing[i] = {name = selector, count = 1} end
    end
    return {output = row.outputs[1], conflicts = conflicts, missing = missing}
end

local function ready(state, stack)
    return state ~= nil and not next(state.missing) and not next(state.conflicts)
        and stack:get_name() == state.output.name and stack:get_count() == state.output.count
end

-- Luanti calls prediction before consuming inputs, including between
-- iterations of a repeated craft. Preserve native provider metadata and vetoes.
core.register_on_mods_loaded(function()
    core.register_craft_predict(function(stack, player, grid, inv)
        if not player or not player:is_player() then return end
        local name = player:get_player_name()
        local context = sfinv.contexts[name]
        local working = context and context.luantorio_inventory_working
        if not working then return end
        local location = inv:get_location()
        if location.type ~= "player" or location.name ~= name then return end
        -- Inspect the new preview on the next step, after Luanti publishes it.
        context.luantorio_inventory_check = true
        -- A single native action can ask to craft again before the deferred
        -- end of a batch. Extra real ingredients must survive that action.
        if working.remaining == 0 then return ItemStack() end
        if not ready(inspect(working, grid), stack) then return ItemStack() end
    end)
end)

local function position(i)
    return 4.65 + (i - 1) % 3 * 1.25, 1.25 + math.floor((i - 1) / 3) * 1.25
end

local function ghost(t, x, y, item, output)
    local tip = output and S("Unavailable result · @1 × @2", item.title, item.count)
        or S("Missing @1 × @2", item.title, item.count)
    if item.group then tip = tip .. "\n" .. item.group end
    t[#t + 1] = ("image[%g,%g;1,1;luantorio_inventory_bg_missing.png]tooltip[%g,%g;1,1;%s]"):
        format(x, y, x, y, F(tip))
    if item.stack then
        t[#t + 1] = ("item_image[%g,%g;0.84,0.84;%s]"):format(x + .04, y + .09, F(item.stack))
    else
        t[#t + 1] = ("image[%g,%g;0.8,0.8;%s]"):format(x + .1, y + .1, F(item.icon))
    end
    if item.count == 1 then
        t[#t + 1] = ("style_type[label;textcolor=#fff1f5]label[%g,%g;0.28,0.4;1]"):format(x + .69, y + .59)
    end
end

function guided.render(player, context)
    local working = context.luantorio_inventory_working
    local inv = player:get_inventory()
    local grid = working and inv:get_list("craft")
    local state = working and inspect(working, grid)
    local view = {actions = {}, working = working}
    context.luantorio_inventory_guide = view
    local t = {}
    local alternatives, index = {}, 0
    if state then
        -- Native moves bypass preparation. Keep the same selection and update
        -- its visual shortages from the real grid each time it is displayed.
        for i = 1, 9 do working.virtual[i] = state.missing[i] end
        alternatives = luantorio_inventory.recipes.acquisitions(state.output.name)
        index = table.indexof(alternatives, working.recipe)
        view.preview = inv:get_stack("craftpreview", 1)
        view.available = ready(state, view.preview)
        for i in pairs(state.conflicts) do
            local x, y = position(i)
            t[#t + 1] = ("image[%g,%g;1.14,1.14;luantorio_inventory_bg_conflict.png]"):format(x - .07, y - .07)
        end
    end
    t[#t + 1] = [[
list[current_player;craft;4.65,1.25;3,3;]
image[8.34,2.74;0.52,0.52;luantorio_inventory_arrow.png]
]]
    if not state or view.available then
        t[#t + 1] = "image[8.98,2.43;1.14,1.14;luantorio_inventory_bg_preview.png]"
    end
    t[#t + 1] = "list[current_player;craftpreview;9.05,2.5;1,1;]"
    if state then
        if next(state.missing) then
            local key = prefix .. "refresh"
            view.actions[key] = {refresh = true, recipe = working.recipe}
            t[#t + 1] = ("image[8.23,1.25;.74,.60;%s]image[8.37,1.32;.46,.46;%s]" ..
                "button[8.23,1.25;.74,.60;%s;]tooltip[%s;%s]"):format(
                glyph("bg_category"), F(glyph("refresh") .. "^[multiply:#b7c8d8"),
                key, key, F(S("Refresh recipe")))
        end
        for i, input in pairs(state.missing) do
            local x, y = position(i)
            local item = display.ingredient(input)
            ghost(t, x, y, item, false)
            if item.name then
                local key = prefix .. "book_" .. i
                view.actions[key] = {slot = i, selector = input.name, name = item.name}
                t[#t + 1] = ("image_button[%g,%g;0.4,0.4;%s;%s;;false;false;%s]tooltip[%s;%s]"):
                    format(x + .6, y, glyph("book"), key, glyph("book"), key, F(S("View recipe")))
            end
        end
        if not view.available then
            local product = state.output
            ghost(t, 9.05, 2.5, display.item(product.name, nil, product.count, product.stack), true)
        end
        t[#t + 1] = "style_type[label;textcolor=#a8b9c9]"
    end
    local function step(x, icon, id, title)
        local bg = glyph(id and "bg_enabled" or "bg_step")
        local arrow = glyph(icon) .. (id and "" or "^[opacity:165")
        t[#t + 1] = ("image[%g,4.98;0.8,0.67;%s]image[%g,5.125;0.38,0.38;%s]"):format(x, bg, x + .21, F(arrow))
        if id then
            local key = prefix .. icon
            view.actions[key] = {name = state.output.name, recipe = id}
            t[#t + 1] = ("button[%g,4.98;0.8,0.67;%s;]tooltip[%s;%s]"):format(x, key, key, F(title))
        end
    end
    step(4.65, "prev", alternatives[index - 1], S("Previous"))
    step(5.58, "next", alternatives[index + 1], S("Next"))
    return table.concat(t)
end

-- Only catalog clicks choose a default. Explicit arrows and book links keep
-- their exact IDs. Planning alternatives never moves stacks or runs callbacks.
local function preferred_recipe(player, context, name, catalog)
    local recipes = luantorio_inventory.recipes
    local ids = recipes.acquisitions(name)
    if #ids < 2 then return ids[1] end

    local working = context.luantorio_inventory_working
    local inv = player:get_inventory()
    local function plan_for(id)
        return luantorio_inventory.plan(inv, {
            action = "select", recipe = id, selected = working and working.recipe,
        })
    end
    -- A complete ingredient set can still be blocked by grid conflicts
    -- or return space. Only skip earlier partial recipes after a real plan.
    local candidate = catalog.candidate(inv, context, name)
    local checked = candidate and plan_for(candidate)
    if checked and checked.crafts > 0 then return candidate end
    local first, best, best_fraction, best_ok
    for _, id in ipairs(ids) do
        local row = recipes.get(id)
        if row.family == "manual" then
            first = first or id
            local plan = id == candidate and checked or plan_for(id)
            if plan.crafts > 0 then return id end
            -- A blocked replacement can still identify the best book entry.
            -- Prefer a safe placement whenever one exists. Keep index order on ties.
            if plan.ok or plan.reason == "return_space" then
                local missing = 0
                for _ in pairs(plan.missing) do missing = missing + 1 end
                local fraction = missing / #row.inputs
                if not best or (plan.ok and not best_ok) or (plan.ok == best_ok and fraction < best_fraction) then
                    best, best_fraction, best_ok = id, fraction, plan.ok
                end
            end
        end
    end
    -- In the read-only book, keep the normal acquisition order (including
    -- cooking) when no manual alternative has any matching supplies.
    if context.page ~= inventory and (not best or best_fraction == 1) then return ids[1] end
    return best or first or ids[1]
end

-- The catalog has already resolved this click against the visible page.
-- Recheck privileges here so a rendered inventory never confers authority.
local function give_stack(player, context, name)
    local stack = ItemStack(name)
    if not stack:is_known() or stack:is_empty() or name == "ignore" or name == "unknown" then return end
    stack:set_count(stack:get_stack_max())
    local inv = player:get_inventory()
    if not inv:room_for_item("main", stack) then
        context.luantorio_inventory_notice = S("Not enough room for a full stack")
        return
    end
    local remaining = inv:add_item("main", stack)
    local added = stack:get_count() - remaining:get_count()
    if not remaining:is_empty() then
        context.luantorio_inventory_notice = S("Added @1 of @2", added, stack:get_count())
    end
    core.log("action", ("[luantorio_inventory] %s took %s %d from the catalog"):
        format(player:get_player_name(), name, added))
end

return function(book, catalog)
    local function choose(player, context, name, id)
        local row = luantorio_inventory.recipes.get(id)
        if not row then
            context.luantorio_inventory_notice = S("No known acquisition recipe")
        elseif row.family ~= "manual" then
            return book.pick(player, context, name, id)
        else
            local commit, reason = luantorio_inventory.stage(player, "select", id)
            if not commit and reason == "return_space" then return book.pick(player, context, name, id) end
            if not commit or not commit() then
                context.luantorio_inventory_notice = S("Cannot prepare this recipe")
            end
        end
        sfinv.set_player_inventory_formspec(player, context)
    end

    function guided.pick(player, view, name)
        if view.page == inventory then
            local privs = core.get_player_privs(player:get_player_name())
            if privs.give or privs.creative then
                give_stack(player, view.context, name)
                return sfinv.set_player_inventory_formspec(player, view.context)
            end
        end
        -- Privileged give and Inventory's manual preparation retain priority.
        if luantorio_inventory.get_info_pages(name)[1] and
                (view.page ~= inventory or #luantorio_inventory.recipes.acquisitions(name) == 0) then
            return book.pick(player, view.context, name)
        end
        local id = preferred_recipe(player, view.context, name, catalog)
        if view.page ~= inventory then return book.pick(player, view.context, name, id) end
        choose(player, view.context, name, id)
    end

    function guided.receive(player, view, key)
        local guide = view.guide
        local action = guide and guide.actions[key]
        local context = view.context
        if not action or guide.working ~= context.luantorio_inventory_working then return end
        if action.refresh then
            -- Native moves can change the grid between rendering and clicking.
            local state = inspect(guide.working, player:get_inventory():get_list("craft"))
            if not state or not next(state.missing) or action.recipe ~= guide.working.recipe
                    or guide.working.pending then return end
            local commit = luantorio_inventory.stage(player, "select", action.recipe)
            context.luantorio_inventory_notice = nil
            if not commit or not commit() then
                context.luantorio_inventory_notice = S("Cannot prepare this recipe")
            end
            sfinv.set_player_inventory_formspec(player, context)
        elseif action.slot then
            local state = inspect(guide.working, player:get_inventory():get_list("craft"))
            local input = state and state.missing[action.slot]
            if input and input.name == action.selector then book.pick(player, context, action.name) end
        else
            context.luantorio_inventory_notice = nil
            choose(player, context, action.name, action.recipe)
        end
    end
    return guided
end
