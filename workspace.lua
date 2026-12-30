local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape

local inventory = "sfinv:crafting"
local path = core.get_modpath("luantorio_inventory")
local book = dofile(path .. "/book.lua")
local catalog = dofile(path .. "/catalog.lua")
local guided = dofile(path .. "/guided.lua")(book, catalog)
local preparation = dofile(path .. "/preparation.lua")
local quick = dofile(path .. "/quick_access.lua")
local crafting = book.page
-- Retain the existing SFINV directory ID for provider links and Return.
local settings = "luantorio_inventory:mods"
local tabs = {inventory, crafting, settings}
local titles = {
    [inventory] = S("Inventory"), [crafting] = S("Crafting"),
    [settings] = S("Settings"),
}

local equipment = dofile(path .. "/equipment.lua")

local header = [[formspec_version[12]size[17,11.65]no_prepend[]
bgcolor[#08111bbb;true]
image[0,0;17,11.65;luantorio_inventory_bg_frame.png]
style_type[button;border=false;font=bold;font_size=*1.1;textcolor=#d5e0ea]
style_type[button:hovered;textcolor=#ffca72]
style_type[label;halign=center;valign=center;textcolor=#a8b9c9]
]]

local function crafting_grid(player, context)
    local grid = guided.render(player, context)
    local avatar, rings = equipment.render(player, context)
    return [[
box[4.42,1.25;0.03,4.4;#435160]
listcolors[#00000000;#00000000]
listimages[luantorio_inventory_bg_slot.png;luantorio_inventory_bg_hover.png]
]] .. avatar .. grid .. [[
list[detached:luantorio_inventory_trash;main;9.05,3.75;1,1;]
image[9.2,3.9;0.7,0.7;luantorio_inventory_trash.png]
tooltip[9.05,3.75;1,1;]] .. F(S("Trash · Items placed here are permanently deleted")) .. [[]
image[8.07,4.98;1.98,0.67;luantorio_inventory_bg_clear.png]
style[luantorio_inventory_clear;font=normal;font_size=*1]
button[8.07,4.98;1.98,0.67;luantorio_inventory_clear;]] .. F(S("Clear")) .. [[]
box[0.3,5.85;9.75,0.03;#435160]
image[0.2,5.95;9.95,1.2;luantorio_inventory_bg_hotbar.png]
list[current_player;main;0.3,6.05;8,1;0]
list[current_player;main;0.3,7.3;8,3;8]
listring[current_player;main]
listring[current_player;craft]
]] .. rings .. [[
image[0,10.95;10.35,0.7;luantorio_inventory_bg_footer.png]
]] .. quick.render(player, context)
end

local providers = dofile(path .. "/providers.lua")

local function frame(player, page, context)
    local t = {header, "set_focus[luantorio_inventory_tab_1;true]", catalog.render(player, context)}
    for i, name in ipairs(tabs) do
        local x = (i - 1) * 3.45
        if page == name then
            t[#t + 1] = ("image[%g,0.09;3.25,0.77;luantorio_inventory_bg_tab.png]" ..
                "style[luantorio_inventory_tab_%d;textcolor=#ffca72]"):format(x + 0.1, i)
        end
        t[#t + 1] = ("button[%g,0;3.45,0.94;luantorio_inventory_tab_%d;%s]"):format(x, i, F(titles[name]))
    end
    return t
end

local function render(self, player, context)
    local t = frame(player, self.name, context)
    if self.name == inventory then
        t[#t + 1] = crafting_grid(player, context)
    elseif self.name == crafting then
        t[#t + 1] = book.render(player, context)
    else
        t[#t + 1] = providers.directory(context)
    end
    if self.name == inventory or self.name == crafting then
        t[#t + 1] = preparation.render(player, context, self.name)
    end
    return table.concat(t)
end

sfinv.override_page(inventory, {title = titles[inventory], get = render})
for _, name in ipairs({crafting, settings}) do
    sfinv.register_page(name, {
        title = titles[name], get = render, is_in_nav = function() return false end,
    })
end

core.register_on_mods_loaded(function()
    -- Keep Inventory as the homepage even for creative players.
    local homepage = sfinv.get_homepage_name
    function sfinv.get_homepage_name(player)
        local page = homepage(player)
        if page == "creative:all" then return inventory end
        return page
    end

    -- SFINV can publish before player_api assigns the joining player's mesh.
    core.register_on_joinplayer(function(player)
        if sfinv.enabled and sfinv.get_page(player) == inventory then
            sfinv.set_player_inventory_formspec(player)
        end
    end)
end)

-- Only wrap published forms. Keep SFINV's actual page, context and callbacks.
local function wrap(player, context, form)
    if titles[context.page] then
        return form, context.page == settings and context.luantorio_inventory_directory, true
    end
    local body, links, embedded = providers.wrap(player, context, form)
    if embedded then body = table.concat(frame(player, settings, context)) .. body end
    return body, links, embedded
end

-- Return the requested page, false for invalid input or nil for a non-navigation event.
local function navigation(player, view, fields)
    if fields.sfinv_nav_tabs then return false end
    local action
    for key in pairs(fields) do
        if key:match("^luantorio_inventory_tab_") or key:match("^luantorio_inventory_mod_")
            or key == "luantorio_inventory_return" then
            if action or fields.quit then return false end
            action = key
        end
    end
    if not action then return end
    local slot = action:match("^luantorio_inventory_tab_([1-9]%d*)$")
    if slot then return view.catalog and tabs[tonumber(slot)] or false end
    local i = view.links and view.links[action]
    if not i then return false end
    if i == settings then return settings end
    local context, target = view.context, view.nav[i]
    if not target or not context.nav or target ~= context.nav[i] then return false end
    local page = sfinv.pages[target]
    if not page or (page.is_in_nav and not page:is_in_nav(player, context)) then return false end
    return target
end

return {navigation = navigation, wrap = wrap, pages = titles, catalog = catalog, book = book, guided = guided,
    preparation = preparation, equipment = equipment, quick = quick}
