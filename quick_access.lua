local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local glyph = dofile(core.get_modpath("luantorio_inventory") .. "/glyph.lua")
local buttons, registered = {}, {}
local sealed = false
local quick = {}

function quick.register(id, def)
    assert(not sealed, "Register quick access buttons during initialization")
    assert(type(id) == "string" and id:match("^[a-z0-9_:]+$") and not registered[id],
        "Invalid or duplicate quick access ID " .. tostring(id))
    assert(type(def) == "table" and type(def.icon) == "string" and def.icon ~= ""
        and (type(def.tooltip) == "function" or (type(def.tooltip) == "string" and def.tooltip ~= ""))
        and type(def.on_click) == "function", id .. ": expected icon, tooltip and on_click")
    for _, key in ipairs({"visible", "active"}) do
        assert(def[key] == nil or type(def[key]) == "function", id .. ": invalid " .. key)
    end
    assert(def.privs == nil or type(def.privs) == "table", id .. ": expected privilege table")
    for priv, required in pairs(def.privs or {}) do
        assert(type(priv) == "string" and required == true, id .. ": expected required privileges")
    end
    registered[id] = true
    buttons[#buttons + 1] = table.copy(def)
end

core.register_on_mods_loaded(function() sealed = true end)

local function allowed(player, def)
    return (not def.privs or core.check_player_privs(player, def.privs))
        and (not def.visible or def.visible(player))
end

local function active(player, def)
    return def.active and not not def.active(player) or false
end

local function build(player, context)
    local visible, actions, parts = {}, {}, {}
    for i, def in ipairs(buttons) do
        if allowed(player, def) then visible[#visible + 1] = i end
    end
    local notice = context.luantorio_inventory_notice
    local slots = notice and 4 or 12
    local size = #visible > slots and slots - 1 or slots
    local pages = math.max(1, math.ceil(#visible / size))
    local page = (context.luantorio_inventory_quick_page or 0) % pages
    local function draw(slot, id, icon, tooltip, selected)
        local x = .3 + (slot - 1) * .82
        local key = "luantorio_inventory_quick_" .. id
        local color = selected and "#ffca72" or "#b7c8d8"
        parts[#parts + 1] = ("image[%g,11;.74,.60;%s]image[%g,11.07;.46,.46;%s]" ..
            "button[%g,11;.74,.60;%s;]tooltip[%s;%s]"):format(
            x, glyph(selected and "bg_active" or "bg_category"), x + .14,
            F(icon .. "^[screen:#ffffff^[multiply:" .. color), x, key, key, F(tooltip))
        return key
    end
    for slot = 1, size do
        local id = visible[page * size + slot]
        if not id then break end
        local def = buttons[id]
        local selected = active(player, def)
        local tip = def.tooltip
        if type(tip) == "function" then tip = tip(player, selected) end
        local key = draw(slot, id, def.icon, tip, selected)
        actions[key] = {def=def, active=selected}
    end
    if pages > 1 then
        local key = draw(slots, "more", glyph("more"), S("More shortcuts"))
        actions[key] = {page=(page + 1) % pages}
    end
    if notice then
        local x = #visible > 0 and .3 + math.min(slots, #visible) * .82 or 0
        parts[#parts + 1] = ("label[%g,10.95;%g,0.7;%s]"):format(x, 10.35 - x, F(notice))
    end
    return table.concat(parts), actions
end

function quick.render(player, context)
    local form, actions = build(player, context)
    context.luantorio_inventory_quick = {form=form, actions=actions}
    return form
end

function quick.changed(player, view)
    if not view.quick_dirty then return false end
    view.quick_dirty = nil
    return view.quick and view.quick.form ~= build(player, view.context)
end

function quick.receive(player, view, key)
    local action = view.quick and view.quick.actions[key]
    if not action then return false end
    view.quick = nil
    if action.page then
        view.context.luantorio_inventory_quick_page = action.page
    elseif allowed(player, action.def) and active(player, action.def) == action.active then
        view.context.luantorio_inventory_notice = nil
        action.def.on_click(player, action.active)
    end
    return true
end

quick.register("luantorio_inventory:give", {
    icon = glyph("gift"), privs = {privs=true},
    active = function(player) return core.check_player_privs(player, {give=true}) end,
    tooltip = function(_, selected)
        return selected and S("Revoke your give privilege") or S("Grant yourself the give privilege")
    end,
    on_click = function(player, selected)
        core.change_player_privs(player:get_player_name(), {give=not selected})
    end,
})

quick.register("luantorio_inventory:morning", {
    icon = glyph("sun"), privs = {settime=true},
    tooltip = S("Set world time to 06:00 (6000)"),
    on_click = function() core.set_timeofday(6000 / 24000) end,
})

if core.get_modpath("sethome") then
    quick.register("luantorio_inventory:home", dofile(core.get_modpath("luantorio_inventory") .. "/home.lua"))
end

return quick
