local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local adapt = dofile(core.get_modpath("luantorio_inventory") .. "/provider_form.lua")
local prefix = "luantorio_inventory_mod_"
local settings = "luantorio_inventory:mods"
local providers = {}
local replaced = {
    ["sfinv:crafting"] = true, ["mtg_craftguide:craftguide"] = true,
    ["creative:all"] = true, ["creative:nodes"] = true,
    ["creative:tools"] = true, ["creative:craftitems"] = true,
}

-- Use the current player's SFINV navigation snapshot, including its order
-- and translated page titles. Page namespaces survive bridge mods.
local function groups(context)
    local ordered, by_id = {}, {}
    for i, name in ipairs(context.nav) do
        local id = name:match("^([^:]+):") or name
        if name == "luantorio_inventory:home" or (id ~= "luantorio_inventory" and not replaced[name]) then
            local group = by_id[id]
            if not group then
                local label = id:gsub("_", " "):gsub("%f[%a]%a", string.upper)
                group = {label = F(label)}
                ordered[#ordered + 1], by_id[id] = group, group
            end
            group[#group + 1] = i
        end
    end
    return ordered
end

function providers.directory(context)
    local links, rows, selected = {}, {}, 0
    context.luantorio_inventory_directory = links
    for _, group in ipairs(groups(context)) do
        for n, i in ipairs(group) do
            local y = #rows
            local active = context.luantorio_inventory_provider == context.nav[i]
            if active then selected = y end
            local key = prefix .. i
            links[key] = i
            local title = context.nav_titles[i]
            rows[#rows + 1] = ("container[0,%d]"):format(y) ..
                (n == 1 and ("label[0,0;3.65,0.82;%s]"):format(group.label) or "") ..
                ("image[3.85,0;5.25,0.82;luantorio_inventory_bg_provider.png]" ..
                "style[%s;font=normal;font_size=*1;textcolor=%s]button[3.85,0;5.25,0.82;%s;%s]" ..
                "image[8.51,0.23;0.36,0.36;luantorio_inventory_next.png]container_end[]"):
                format(key, active and "#ffca72" or "#d5e0ea", key, title)
        end
    end
    if #rows == 0 then return "label[0,5.4;10.35,0.8;" .. F(S("No settings available")) .. "]" end
    local heading = ("label[0.4,1.12;3.65,0.7;%s]label[4.25,1.12;5.25,0.7;%s]box[0.3,1.9;9.75,0.03;#435160]"):
        format(F(S("Mod")), F(S("Pages")))
    local content = table.concat(rows)
    if #rows <= 9 then return heading .. "container[0.4,2.2]" .. content .. "container_end[]" end
    local maximum = #rows - 9
    return heading .. ("scrollbaroptions[max=%d;smallstep=1;largestep=9]" ..
        "scrollbar[9.7,2.2;0.35,9;vertical;mod_scroll;%d]"):format(maximum, math.min(selected, maximum)) ..
        "scroll_container[0.4,2.2;9.2,9;mod_scroll;vertical;1]" .. content .. "scroll_container_end[]"
end

local function bar(context, group, n, links)
    local t = {("image[0.3,1.15;1.98,0.67;luantorio_inventory_bg_clear.png]" ..
        "style[luantorio_inventory_return;font=normal;font_size=*1]" ..
        "button[0.3,1.15;1.98,0.67;luantorio_inventory_return;%s]" ..
        "label[2.36,1.15;3.43,0.67;%s]label[6.58,1.15;2.65,0.67;%s]" ..
        "box[0.3,1.94;9.75,0.025;#435160]"):format(F(S("Return")), group.label, context.nav_titles[group[n]])}
    if #group > 1 then
        for _, delta in ipairs({-1, 1}) do
            local i = group[(n - 1 + delta) % #group + 1]
            local key = prefix .. (delta < 0 and "prev" or "next")
            links[key] = i
            local x = delta < 0 and 5.79 or 9.25
            t[#t + 1] = ("image[%g,1.15;0.8,0.67;luantorio_inventory_bg_step.png]" ..
                "image[%g,1.29;0.39,0.39;luantorio_inventory_next.png%s]button[%g,1.15;0.8,0.67;%s;]"):
                format(x, x + .205, delta < 0 and "^[transformFX" or "", x, key)
        end
    end
    return table.concat(t)
end

function providers.wrap(player, context, form)
    local links = {luantorio_inventory_return = settings}
    for _, group in ipairs(groups(context)) do
        for n, i in ipairs(group) do
            if context.nav[i] == context.page then
                context.luantorio_inventory_provider = context.page
                local content, embedded = adapt(player, context, form)
                if embedded then return bar(context, group, n, links) .. content, links, true end
                return content, links, false
            end
        end
    end
    -- A provider may withdraw the active page on refresh.
    return "formspec_version[12]size[5,1.6]button[1,0.35;3,0.9;luantorio_inventory_return;" ..
        F(S("Return")) .. "]", links, false
end

return providers
