local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local path = core.get_modpath("luantorio_inventory")
local glyph = dofile(path .. "/glyph.lua")
local display = dofile(path .. "/recipe_display.lua")
local draw_info = dofile(path .. "/info_view.lua")
local view = {}
local per_page = 18

function view.empty()
    return "image[4.775,4.88;0.8,0.8;" .. glyph("search") .. "]label[0,5.97;10.35,0.7;" ..
        F(S("Choose an item from the catalog")) .. "]"
end

local function target(item, focus, recipe)
    return {name = item.name, fluid = item.fluid, focus = focus, recipe = recipe}
end

function view.render(player, state, alternatives, uses, bind)
    local current = state.current
    local selected = display.item(current.name, current.fluid)
    -- Hypertip item sizes are in pixels. Keep the preview over the diagram,
    -- clear of the lower buttons even in a short window.
    local window = core.get_player_window_information(player:get_player_name())
    local height = window and window.size.y or 900
    local pixels = math.min(64, math.max(28, math.floor(height / 30)))
    local anchor = height < 800 and "2,1.05" or "3,1.96"
    local t = {[[style_type[hypertip;border=false;bgcolor=#101923]
style_type[item_image_button;border=false]
style_type[button;font_size=*0.94]
style_type[button:hovered;bgcolor=#455b6b]
]]}
    local function add(pattern, ...)
        t[#t + 1] = pattern:format(...)
    end
    local function label(x, y, w, h, text, color, align)
        add("style_type[label;halign=%s;textcolor=%s]label[%g,%g;%g,%g;%s]",
            align or "center", color or "#d5e0ea", x, y, w, h, F(text))
    end
    local function image(x, y, size, texture)
        add("image[%g,%g;%g,%g;%s]", x, y, size, size, F(texture))
    end
    local function panel(x, y, w, h, shape, color)
        add("image[%g,%g;%g,%g;%s]", x, y, w, h, F(glyph("bg_" .. shape) .. "^[multiply:" .. color))
    end
    local function button(x, y, w, h, name, tip, caption)
        add("button[%g,%g;%g,%g;%s;%s]", x, y, w, h, name, F(caption or ""))
        if tip then add("tooltip[%s;%s]", name, F(tip)) end
    end
    local function nav(x, y, key, icon, tip, action)
        panel(x, y, .68, .63, "nav", action and "#384b5c" or "#273542")
        image(x + .15, y + .125, .38, glyph(icon) .. (action and "" or "^[opacity:70"))
        if action then button(x, y, .68, .63, bind(key, action), tip) end
    end
    local function picture(x, y, size, item)
        if item.stack then
            add("item_image[%g,%g;%g,%g;%s]", x, y, size, size, F(item.stack))
        else
            image(x + size * .23, y + .03, size * .54, item.icon)
            if item.fluid and item.count then label(x, y + size * .54, size, size * .46, S("@1 L", item.count)) end
        end
    end

    -- Each card has two independent targets. Reverse links carry the exact
    -- recipe ID. A plain item button retains the native description tooltip.
    local function card(x, y, size, key, item, recipe, color)
        panel(x, y, size, size, item.name and "card" or "tile", color or "#334453")
        if not item.name then
            picture(x, y, size, item)
            add("tooltip[%g,%g;%g,%g;%s]", x, y, size, size, F(item.title))
            return
        end
        local name = bind(key, target(item, false, recipe and recipe.id))
        if recipe or item.fluid then
            picture(x + .04, y + .04, size - .08, item)
            button(x, y, size, size, name, not recipe and item.title)
            if recipe then
                add("hypertip[%s;%s;%d;%s_preview;%s]", name, anchor, 18 + math.floor(pixels / 6) - 4,
                    key, F(display.preview(recipe, pixels)))
            end
        else
            add("item_image_button[%g,%g;%g,%g;%s;%s;]", x, y, size, size, F(item.stack), name)
            if item.group then add("tooltip[%s;%s]", name, F(item.title .. "\n" .. item.group)) end
        end
        local side = math.min(.43, size * .43)
        add("image[%g,%g;%g,%g;luantorio_inventory_bg_branch.png]", x + size, y, side, size)
        image(x + size + .1 * side, y + size / 2 - .4 * side, .8 * side, glyph("uses"))
        button(x + size, y, side, size, bind("uses_" .. key, target(item, true, recipe and recipe.id)),
            S("Uses") .. "\n" .. item.title)
    end

    nav(.24, 1.11, "back", "prev", S("Back"), #state.back > 0 and "back")
    nav(1.02, 1.11, "forward", "next", S("Forward"), #state.forward > 0 and "forward")
    picture(1.96, 1.04, .79, selected)
    label(2.81, .97, 4.51, .92, selected.title, "#ffca72", "left")
    if not selected.fluid then
        local english = core.strip_colors(core.get_translated_string("en", selected.title))
        add("tooltip[2.81,0.97;4.51,0.92;%s]", F(english .. "\n" .. selected.name))
    end
    panel(7.43, 1.11, 2.65, .63, "uses", current.focus and "#32655e" or "#354f55")
    button(7.43, 1.11, 2.65, .63, bind("uses", target(selected, true)), nil, S("Uses"))

    local function section(y, title, focus, index, total, key, prev, next_action)
        add("box[0,%g;10.35,0.82;#19232e]", y)
        if focus then add("box[0,%g;0.07,0.82;#78d8bf]", y) end
        label(.32, y, total > 1 and 6.05 or 9.7, .82, title, focus and "#87e2cc" or "#d5e0ea", "left")
        if total > 1 then
            nav(6.6, y + .095, key .. "_prev", "prev", S("Previous"), prev)
            label(7.28, y, 2.12, .82, index .. " / " .. total)
            nav(9.4, y + .095, key .. "_next", "next", S("Next"), next_action)
        end
    end

    local info_pages = current.fluid and {} or luantorio_inventory.get_info_pages(current.name)
    if current.info or current.recipe then
        local info = info_pages[current.info]
        local d = current.recipe and display.recipe(current.recipe, current.preferred)
        local pos = current.info or (#info_pages + table.indexof(alternatives, current.recipe))
        local function alternative(n)
            if info_pages[n] then return {name=current.name, info=n, focus=false} end
            local id = alternatives[n - #info_pages]
            if id then return target(selected, false, id) end
        end
        section(1.93, info and info.title or d.title, not current.focus, pos, #info_pages + #alternatives, "recipe",
            alternative(pos - 1), alternative(pos + 1))
        if info then
            draw_info(info, add, panel, label, picture, button, bind)
        elseif d.manual then
            local pitch = math.min(3.54 / d.rows, 4.5 / (d.cols * 1.3))
            for slot = 1, d.cols * d.rows do
                local x = .68 + (slot - 1) % d.cols * pitch * 1.3
                local y = 2.98 + math.floor((slot - 1) / d.cols) * pitch
                if d.inputs[slot] then
                    card(x, y, pitch * .84, "input_" .. slot, d.inputs[slot])
                else
                    add("image[%g,%g;%g,%g;luantorio_inventory_bg_blank.png]", x, y, pitch * 1.2, pitch * .84)
                end
            end
            image(5.58, 4.32, .68, glyph("arrow"))
            card(7.11, 3.92, 1.48, "output_1", d.product, nil, "#365852")
        else
            local function side(x, key, items, color)
                local cols = math.ceil(#items / 3)
                local rows = math.ceil(#items / cols)
                local pitch = 2.92 / cols
                local size = math.min(1.06, (pitch - .07) / 1.43)
                for i, item in ipairs(items) do
                    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
                    local offset = (col - (cols - 1) / 2) * pitch + (.53 - size / 2) * 1.43
                    local y = 4.69 - size / 2 + (row - (rows - 1) / 2) * 1.18
                    card(x + offset, y, size, key .. i, item, nil, color)
                end
            end
            side(1.04, "input_", d.inputs)
            image(#d.inputs > 3 and 3.38 or 3.05, 4.37, .57, glyph("arrow"))
            card(4.29, 3.77, 1.31, "machine", d.machine, nil, "#514331")
            for i, cost in ipairs(d.costs) do
                label(3.18, 5.19 + (i - 1) * .59, 3.97, .68, cost, "#ffca72")
            end
            image(#d.outputs > 3 and 6.43 or 6.73, 4.37, .57, glyph("arrow"))
            side(7.82, "output_", d.outputs, "#365852")
        end
    else
        section(1.93, S("Acquisition"), not current.focus, 0, 0)
        label(.3, 4.22, 9.75, .88, S("No known acquisition recipe"), "#a8b9c9")
    end

    local page, pages = current.page, math.ceil(#uses / per_page)
    section(6.67, S("Uses (@1)", #uses), current.focus, page, pages, "page",
        page > 1 and {page = page - 1}, page < pages and {page = page + 1})
    if #uses == 0 then label(.3, 9.04, 9.75, .88, S("No known uses"), "#a8b9c9") end
    local start = (page - 1) * per_page
    for i = 1, math.min(per_page, #uses - start) do
        local d = display.recipe(uses[start + i], current.name)
        card(.29 + (i - 1) % 6 * 1.65, 7.72 + math.floor((i - 1) / 6) * 1.26,
            1.09, "usage_" .. i, d.product, d)
    end
    if current.focus and #uses > 0 then
        table.insert(t, 1, "set_focus[luantorio_inventory_book_usage_1;true]")
    end
    return table.concat(t)
end

return view
