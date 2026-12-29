local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local glyph = dofile(core.get_modpath("luantorio_inventory") .. "/glyph.lua")
local prefix = "luantorio_inventory_catalog_"
local modes = {all = S("All items"), first = S("Craftable first"), only = S("Craftable only")}
local orders = {name = S("Name"), mod = S("Mod"), category = S("Category")}

-- The popover replaces the item buttons. Its sort choices are explicit
-- actions, so unrelated formspec submissions cannot also change the order.
local function render(t, state)
    local function image(x, y, w, h, icon)
        t[#t + 1] = ("image[%g,%g;%g,%g;%s]"):format(x, y, w, h, F(glyph(icon)))
    end
    local function action(x, y, w, h, key, label, active)
        key = prefix .. key
        t[#t + 1] = ("style[%s;font=normal;font_size=*1;textcolor=%s]button[%g,%g;%g,%g;%s;%s]"):
            format(key, active and "#ffca72" or "#e3ecf4", x, y, w, h, key, F(label or ""))
    end
    local function choice(y, key, label, active, icon)
        if active then image(.32, y, 5.5, .65, "bg_choice") end
        image(.48, y + .14, .37, .37, icon)
        t[#t + 1] = ("label[1,%g;4.8,0.65;%s]"):format(y, F(label))
        action(.32, y, 5.5, .65, key)
    end
    t[#t + 1] = "container[10.61,3.26]style_type[label;halign=left;textcolor=#e3ecf4]"
    image(0, 0, 6.14, 7.3, "bg_options")
    t[#t + 1] = "style_type[label;font=bold]label[0.4,0.12;5,0.59;" .. F(S("Filter & Sort")) ..
        "]style_type[label;font=normal]box[0.32,0.86;5.5,0.024;#485d70]"
    image(5.36, .24, .36, .36, "clear")
    action(5.16, .08, .74, .7, "close")
    t[#t + 1] = "label[0.44,0.98;5.3,0.5;" .. F(S("Availability")) .. "]"
    for i, mode in ipairs({"all", "first", "only"}) do
        local active = state.mode == mode
        choice(1.55 + (i - 1) * .71, "mode_" .. mode, modes[mode], active, active and "chosen" or "radio")
    end
    t[#t + 1] = "box[0.32,3.8;5.5,0.024;#485d70]label[0.35,4;2.5,0.65;" .. F(S("Sort by")) .. "]"
    if state.dropdown then
        for i, order in ipairs({"name", "mod", "category"}) do
            local y = 3.92 + (i - 1) * .69
            image(2.88, y, 2.94, .65, "bg_choice")
            action(2.88, y, 2.94, .65, "order_" .. order, orders[order], state.order == order)
        end
    else
        image(2.88, 4, 2.94, .65, "bg_choice")
        action(2.88, 4, 2.94, .65, "order", orders[state.order])
        t[#t + 1] = "image[5.44,4.17;0.3,0.3;luantorio_inventory_next.png^[transformR270]"
        choice(5, "reverse", S("Reverse order"), state.reverse, state.reverse and "checked" or "unchecked")
    end
    image(.32, 6.24, 2.65, .69, "bg_clear")
    image(3.17, 6.24, 2.65, .69, "bg_confirm")
    action(.32, 6.24, 2.65, .69, "reset", S("Reset"))
    action(3.17, 6.24, 2.65, .69, "done", S("Done"), true)
    t[#t + 1] = "container_end[]style_type[label;halign=center;textcolor=#a8b9c9]"
end

local function apply(state, action)
    local mode, order = action:match("^mode_(%a+)$"), action:match("^order_(%a+)$")
    if mode and modes[mode] then state.mode = mode
    elseif action == "order" and not state.dropdown then state.dropdown = true; return true
    elseif state.dropdown and order and orders[order] then state.order = order
    elseif action == "reverse" and not state.dropdown then state.reverse = not state.reverse
    elseif action == "reset" then state.mode, state.order, state.reverse = "all", "name", false
    elseif action == "done" or action == "close" then state.menu = nil
    else return false end
    state.dropdown = nil
    return true
end

return {render = render, apply = apply}
