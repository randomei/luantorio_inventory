local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local categories = dofile(core.get_modpath("luantorio_inventory") .. "/categories.lua")
local glyph = dofile(core.get_modpath("luantorio_inventory") .. "/glyph.lua")
local columns, rows = 6, 7
local page_size = columns * rows
local filter_slots = 12
local bank_size = filter_slots - 1 -- Reserve the final button when filters overflow.
local prefix = "luantorio_inventory_catalog_"
local query_field = prefix .. "query"

local path = core.get_modpath("luantorio_inventory")
local availability = dofile(path .. "/availability.lua")
local options = dofile(path .. "/catalog_options.lua")

local function copy(state)
    local result = {}
    for key, value in pairs(state) do result[key] = value end
    return result
end

-- Never sort the shared category lists in place. Keep the localized order
-- when partitioning, including in reverse mode.
local function results(state)
    local needle = categories.fold(state.query)
    local by_id = needle:find(":", 1, true)
    local items = {}
    for _, item in ipairs(categories.list[state.category].items) do
        if needle == "" or item.search:find(needle, 1, true) or (by_id and item.name:find(needle, 1, true)) then
            items[#items + 1] = item
        end
    end
    local keys, order = state.keys, state.order
    table.sort(items, function(a, b)
        if state.reverse then a, b = b, a end
        if order ~= "name" and a[order] ~= b[order] then return a[order] < b[order] end
        if keys[a.id] ~= keys[b.id] then return keys[a.id] < keys[b.id] end
        return a.name < b.name
    end)
    return items
end

local function refresh(player, context, state)
    local ready = state.mode ~= "all" and availability(player:get_inventory(), context) or nil
    if state.items and state.available == ready then return state end
    local next_state = copy(state)
    local ordered = state.ordered or results(state)
    next_state.ordered, next_state.available = ordered, ready
    local items = ordered
    if state.mode ~= "all" then
        local rest = {}
        items = {}
        for _, item in ipairs(ordered) do
            if ready and ready[item.name] then items[#items + 1] = item
            elseif state.mode == "first" then rest[#rest + 1] = item end
        end
        for _, item in ipairs(rest) do items[#items + 1] = item end
    end
    next_state.items = items
    next_state.pages = math.max(1, math.ceil(#items / page_size))
    next_state.page = math.min(state.page, next_state.pages)
    return next_state
end

local function changed(inv, view)
    return view.catalog and view.catalog.mode ~= "all"
        and view.catalog.available ~= availability(inv, view.context)
end

local function candidate(inv, context, name)
    local state = context.luantorio_inventory_catalog
    if state.available and state.available[name] then
        -- Native inventory actions can precede the next catalog refresh.
        return availability(inv, context)[name]
    end
end

local function button(t, x, y, w, h, action, size, tip)
    local name = prefix .. action
    if size then
        t[#t + 1] = ("image[%g,%g;%g,%g;%s]"):format(
            x + (w - size) / 2, y + (h - size) / 2, size, size, F(glyph(action)))
    end
    t[#t + 1] = ("button[%g,%g;%g,%g;%s;]"):format(x, y, w, h, name)
    if tip then t[#t + 1] = "tooltip[" .. name .. ";" .. F(tip) .. "]" end
end

local function filters(t, state)
    local overflow = #categories.list > filter_slots
    local first = overflow and state.bank * bank_size or 0
    for slot = 1, filter_slots do
        local x = 10.61 + ((slot - 1) % 6) * 1.04
        local y = 0.1 + math.floor((slot - 1) / 6) * 0.87
        local i = first + slot
        local def = categories.list[i]
        if overflow and slot == filter_slots then
            t[#t + 1] = ("image[%g,%g;0.94,0.77;luantorio_inventory_bg_category.png]"):format(x, y)
            button(t, x, y, 0.94, 0.77, "more", 0.48, S("More categories"))
        elseif def then
            local active = state.category == i
            local color = active and "#ffca72" or "#b7c8d8"
            -- Flatten provider colors to white before tinting. Unlike colorize
            -- at 255, these two RGB operations retain the antialiased edge.
            t[#t + 1] = ("image[%g,%g;0.94,0.77;%s]image[%g,%g;0.58,0.58;%s]"):format(
                x, y, glyph(active and "bg_active" or "bg_category"), x + 0.18, y + 0.08,
                F(def.icon .. "^[screen:#ffffff^[multiply:" .. color))
            button(t, x, y, 0.94, 0.77, "filter_" .. i, nil, def.title)
        end
    end
end

local function render(player, context)
    categories.index()
    local state = context.luantorio_inventory_catalog or {
        category = 1, bank = 0, page = 1, query = "", mode = "all", order = "name", reverse = false,
        keys = categories.order(player),
    }
    if state.menu and state.menu ~= context.page then
        state = copy(state)
        state.menu, state.dropdown = nil, nil
    end
    state = refresh(player, context, state)
    context.luantorio_inventory_catalog = state
    local t = {}
    filters(t, state)
    t[#t + 1] = [[
style_type[field;border=false;textcolor=#f0f6ff]
image[10.61,1.94;3.54,0.7;luantorio_inventory_bg_query.png]
field[10.72,1.94;3.31,0.7;]] .. query_field .. ";;" .. F(state.query) .. "]" ..
        "field_close_on_enter[" .. query_field .. ";false]" ..
        "tooltip[" .. query_field .. ";" .. F(S("Search items")) .. "]" .. [[
image[14.24,1.94;0.73,0.7;luantorio_inventory_bg_reset.png]
image[15.06,1.94;0.79,0.7;luantorio_inventory_bg_search.png]
]]
    button(t, 14.24, 1.94, 0.73, 0.7, "clear", 0.41, S("Clear search"))
    button(t, 15.06, 1.94, 0.79, 0.7, "search", 0.48, S("Search items"))
    local active = state.menu or state.mode ~= "all" or state.order ~= "name" or state.reverse
    t[#t + 1] = ("image[15.94,1.94;0.81,0.7;%s]image[16.095,2.04;0.5,0.5;%s]"):format(
        glyph(active and "bg_active" or "bg_category"),
        F(glyph("options") .. "^[multiply:" .. (active and "#ffca72" or "#d5e0ea")))
    button(t, 15.94, 1.94, .81, .7, "options", nil, S("Filter & Sort"))
    t[#t + 1] = "label[10.61,2.68;6.14,0.56;" ..
        F(S("@1 (@2)", categories.list[state.category].title, #state.items)) .. "]"
    t[#t + 1] = "label[12,10.7;3.4,0.95;" .. state.page .. " / " .. state.pages .. "]"
    if state.menu then
        options.render(t, state)
        return table.concat(t)
    end
    t[#t + 1] = "style_type[item_image_button;border=false]"
    local start = (state.page - 1) * page_size
    for i = 1, page_size do
        local x = 10.61 + ((i - 1) % columns) * 1.04
        local y = 3.32 + math.floor((i - 1) / columns) * 1.04
        local item = state.items[start + i]
        if item and item.name == state.selected then
            t[#t + 1] = ("image[%g,%g;1,1;luantorio_inventory_bg_selected.png]"):format(x - 0.03, y - 0.03)
        else
            t[#t + 1] = ("image[%g,%g;0.94,0.94;%s]"):format(x, y,
                F(glyph("bg_tile") .. "^[multiply:" .. (item and "#334453" or "#222e3a")))
        end
        if item then
            t[#t + 1] = ("item_image_button[%g,%g;0.94,0.94;%s;%spick_%d;]"):
                format(x, y, F(item.name), prefix, item.id)
        end
    end
    if #state.items == 0 then
        t[#t + 1] = "box[10.61,6.42;6.14,1;#19232e]label[10.61,6.42;6.14,1;" .. F(S("No matches")) .. "]"
    end
    -- A stock tooltip in the lower-right corner can cover its own
    -- button and intercept repeated clicks. Keep the pager free of tooltips.
    if state.page > 1 then
        t[#t + 1] = "image[10.61,10.82;1.22,0.7;luantorio_inventory_bg_pager.png]"
        button(t, 10.61, 10.82, 1.22, 0.7, "prev", 0.41)
    end
    if state.page < state.pages then
        t[#t + 1] = "image[15.53,10.82;1.22,0.7;luantorio_inventory_bg_pager.png]"
        button(t, 15.53, 10.82, 1.22, 0.7, "next", 0.41)
    end
    return table.concat(t)
end

-- Keep the published result slice immutable. A pick identifies the indexed
-- item, never a button position supplied by the client.
local function apply(state, action, query, page)
    local next_state = copy(state)
    local filter = tonumber(action:match("^filter_([1-9]%d*)$"))
    if action == "search" or action == "clear" then
        if action == "clear" then query = "" end
        if type(query) ~= "string" or #query > 256 or query:find("%c") then return end
        next_state.query = query:trim()
        next_state.page, next_state.ordered, next_state.items = 1, nil, nil
    elseif filter and categories.list[filter] then
        if #categories.list > filter_slots and math.floor((filter - 1) / bank_size) ~= state.bank then return end
        next_state.category = filter
        next_state.page, next_state.ordered, next_state.items = 1, nil, nil
    elseif action == "options" then
        next_state.menu, next_state.dropdown = not state.menu and page or nil, nil
    elseif action == "more" and #categories.list > filter_slots then
        next_state.bank = (state.bank + 1) % math.ceil(#categories.list / bank_size)
    elseif state.menu then
        if not options.apply(next_state, action) then return end
        if state.order ~= next_state.order or state.reverse ~= next_state.reverse then next_state.ordered = nil end
        if not next_state.ordered or state.mode ~= next_state.mode then
            next_state.page, next_state.items = 1, nil
        end
    elseif action == "prev" and state.page > 1 then
        next_state.page = state.page - 1
    elseif action == "next" and state.page < state.pages then
        next_state.page = state.page + 1
    else
        local id = tonumber(action:match("^pick_([1-9]%d*)$"))
        if not id then return end
        local start = (state.page - 1) * page_size
        for i = start + 1, math.min(start + page_size, #state.items) do
            local item = state.items[i]
            if item.id == id then
                next_state.selected = item.name
                return next_state
            end
        end
        return
    end
    return next_state
end

local function receive(player, view, fields, navigating, pick)
    local state = view.catalog
    if not state then return false end
    local action
    if fields.key_enter_field == query_field then action = "search" end
    for key in pairs(fields) do
        if key:sub(1, #prefix) == prefix and key ~= query_field then
            if action then return true end
            action = key:sub(#prefix + 1)
        end
    end
    if not action then return false end
    if fields.quit or navigating or state ~= view.context.luantorio_inventory_catalog then return true end
    local updated = apply(state, action, fields[query_field], view.page)
    if updated then
        view.context.luantorio_inventory_catalog = updated
        view.context.luantorio_inventory_notice = nil
        if action:match("^pick_") then
            pick(player, view, updated.selected)
        else
            sfinv.set_player_inventory_formspec(player, view.context)
        end
    end
    return true
end

return {render = render, receive = receive, changed = changed, candidate = candidate,
    register_filter = categories.register, register_classifier = categories.classifier}
