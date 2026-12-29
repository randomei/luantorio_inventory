-- Share the book's styles and bind every link to this published form.
return function(page, add, panel, label, picture, button, bind)
    local F = core.formspec_escape
    panel(.47, 3.31, 2.44, 2.44, "tile", "#2d4050")
    add("item_image[0.72,3.56;1.94,1.94;%s]", F(page.image))
    for i, row in ipairs(page.rows) do
        local y = 2.91 + (i - 1) * .78
        label(3.28, y, 2.68, .74, row.label, "#a9bfce", "left")
        if row.item then
            local item = ItemStack(row.item)
            local title = item:get_short_description()
            panel(5.96, y + .05, .64, .64, "tile", "#334453")
            picture(6, y + .09, .56, {stack=row.item})
            label(6.76, y, 3.36, .74, title, "#ffca72", "left")
            local key = bind("info_" .. i, {name=row.item, focus=false})
            button(5.96, y, 4.12, .74, key, row.tooltip or title)
        else
            label(5.96, y, 4.12, .74, row.text, "#e1ecf3", "left")
            if row.tooltip then
                add("tooltip[3.28,%g;6.8,0.74;%s]", y, F(row.tooltip))
            end
        end
    end
    if page.note then
        label(.48, 6, 9.46, .56, page.note, "#a9bfce", "left")
        add("tooltip[0.48,6;9.46,0.56;%s]", F(page.note))
    end
end
