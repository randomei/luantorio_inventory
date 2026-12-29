-- Only translate the bounded legacy layout produced by MTG's make_formspec.
-- Keep the provider's field names, values, textures and list offsets verbatim.
local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local pass = {listring = true, field_close_on_enter = true, field_enter_after_edit = true}
local sized = {image = true, button = true, image_button = true, item_image_button = true,
    dropdown = true, field = true, textarea = true, box = true}
local xy = "([%d%.]+),([%d%.]+)"
local function convert(kind, raw)
    if pass[kind] then return raw end
    if kind == "tooltip" then
        -- Named tooltips follow their controls. Area tooltips need translated bounds.
        if raw:match("^" .. xy .. ";") then return end
        return raw
    end
    local prefix = ""
    if kind == "list" then
        prefix, raw = raw:match("^([^;]+;[^;]+;)(.*)$")
        if not prefix then return end
    end
    local a, b, tail = raw:match("^" .. xy .. ";(.*)$")
    local x, y = tonumber(a), tonumber(b)
    if not x or not y or x >= 7.8 or y >= 9.1 then return end
    local left, top = x * 1.25, y
    if kind == "label" then
        return ("%g,%g;%g,0.6;%s"):format(left, top, 9.75 - left, tail)
    elseif kind == "checkbox" then
        return ("%g,%g;%s"):format(left, top + .32, tail)
    elseif not sized[kind] and kind ~= "list" then
        return
    end
    local w, h, rest = tail:match("^" .. xy .. "(.*)$")
    w, h = tonumber(w), tonumber(h)
    if not w or not h or w <= 0 or h <= 0 or x + w > 8 or y + h > 9.35 then return end
    if kind == "list" then
        return prefix .. ("%g,%g;%s"):format(left, top, tail)
    end
    local width, height = math.min(w * 1.25 - .25, 9.75 - left), h
    if kind == "button" or kind == "field" then
        top, height = top + (height - .75) / 2, .75
    end
    if width <= 0 or height <= 0 or top < 0 then return end
    return ("%g,%g;%g,%g%s"):format(left, top, width, height, rest)
end

local function embed(body)
    if body:find("luantorio_inventory_", 1, true) or body:find("sfinv_nav_tabs", 1, true) then return end
    local t = {[[container[0.3,2.08]
style_type[label;halign=left;textcolor=#d5e0ea]
style_type[button;border=true;font=normal;font_size=*1]
style_type[field;border=true]
style_type[list;size=0.94,0.94;spacing=0.31,0.06]
listcolors[#00000000;#00000000]
listimages[luantorio_inventory_bg_slot.png;luantorio_inventory_bg_hover.png]
]]}
    local pos = 1
    while pos <= #body do
        local kind, start = body:match("^%s*([%w_]+)%[()", pos)
        if not kind then
            if body:find("%S", pos) then return end
            break
        end
        -- Skip escaped delimiters, including a literal backslash before ']'.
        local stop = start
        while true do
            stop = body:find("[\\%]]", stop)
            if not stop then return end
            if body:sub(stop, stop) == "]" then break end
            stop = stop + 2
        end
        local content = convert(kind, body:sub(start, stop - 1))
        if not content then return end
        t[#t + 1] = kind .. "[" .. content .. "]"
        pos = stop + 1
    end
    t[#t + 1] = "container_end[]"
    return table.concat(t)
end

return function(player, context, form)
    local version, w, h, flags, body = form:match("^%s*(formspec_version%[%d+%]%s*)size%[" .. xy .. "([^%]]*)%](.*)$")
    if not version then
        version = ""
        w, h, flags, body = form:match("^%s*size%[" .. xy .. "([^%]]*)%](.*)$")
    end
    local nav = sfinv.get_nav_fs(player, context, context.nav_titles, context.nav_idx)
    if body and body:sub(1, #nav) == nav then
        body = body:sub(#nav + 1)
        if version == "" and w == "8" and h == "9.1" and flags == "" then
            local embedded = embed(body)
            if embedded then return embedded, true end
        end
    end

    -- Keep custom layouts in their original coordinate system. Reserve a
    -- footer outside the declared height instead of covering provider controls.
    if not tonumber(w) or not tonumber(h) then
        w, h, flags, body = "8", "9.1", "", form
    end
    local width, height = tonumber(w), tonumber(h)
    local button = math.min(width, 3)
    return ("%ssize[%s,%g%s]%sbutton[%g,%g;%g,0.9;luantorio_inventory_return;%s]"):
        format(version, w, height + 1.25, flags, body, (width - button) / 2, height + .15, button, F(S("Return"))), false
end
