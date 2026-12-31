assert(core.settings:get_bool("inv15_disposable_world"), "Use release/run.sh")
local function log(s) core.log("action", "INV15 " .. s) end
local function marker(p)
    return assert(p:get_inventory_formspec():match("luantorio_inventory_view_%d+"))
end

local function benchmark(p, c)
    local prefix = "luantorio_inventory_catalog_"
    local function submit(action, query)
        local token = marker(p)
        local fields = action and {[token]="1", [prefix .. action]="true", [prefix .. "query"]=query}
            or {quit="true"}
        local start = core.get_us_time()
        for _, handler in ipairs(core.registered_on_player_receive_fields) do
            if handler(p, "", fields) then break end
        end
        local elapsed = core.get_us_time() - start
        assert(marker(p) ~= token)
        return elapsed, c.luantorio_inventory_catalog
    end
    local function measure(label, action)
        local times, sum = {}, 0
        for i = 1, 40 do
            times[i] = action(i)
            sum = sum + times[i]
        end
        table.sort(times)
        log(("PASS %s n=40 mean=%.1f us p95=%d us"):format(label, sum / 40, times[38]))
    end
    local full = c.luantorio_inventory_catalog
    assert(full.category == 1 and full.pages > 2 and #full.items > 600)
    log(("Full catalog %d items, %d pages, %d recipes"):format(
        #full.items, full.pages, #luantorio_inventory.recipes.ids()))
    measure("search", function(i)
        local query = i % 2 == 0 and "ingot" or "желез"
        local elapsed, cat = submit("search", query)
        assert(cat.query == query and #cat.items > 0 and #cat.items < #full.items)
        return elapsed
    end)
    local _, reset = submit("clear")
    assert(#reset.items == #full.items and reset.page == 1)
    measure("pagination", function(i)
        local elapsed, cat = submit(i % 2 == 1 and "next" or "prev")
        assert(cat.page == 1 + i % 2 and cat.items == reset.items)
        return elapsed
    end)
    measure("close", function()
        local elapsed, cat = submit()
        assert(cat.page == 1 and cat.items == reset.items)
        return elapsed
    end)
end

core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity=0})
    p:get_inventory():set_list("main", {"default:coal_lump"})
    log("ready " .. p:get_player_name())
end)

core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    local c = sfinv.contexts[p:get_player_name()]
    local inv = p:get_inventory()
    if fields.key_down and not c.luantorio_inventory_working then
        benchmark(p, c)
        return true
    end
    if fields.key_down then
        assert(inv:get_stack("craft", 1):get_name() == "default:coal_lump")
        inv:set_stack("main", 1, "default:stick")
        return true
    end
    if not fields.key_up then return end
    local cat, form = c.luantorio_inventory_catalog, p:get_inventory_formspec()
    local working, book = c.luantorio_inventory_working, c.luantorio_inventory_book
    local shown = {}
    for item in form:gmatch("item_image_button%[[^;]+;[^;]+;([^;]+);luantorio_inventory_catalog_pick_%d+;") do
        shown[#shown+1] = item
    end
    if c.page == "luantorio_inventory:mods" then
        local pages = {}
        for i in form:gmatch(";luantorio_inventory_mod_(%d+);") do pages[c.nav[tonumber(i)]] = true end
        for _, id in ipairs({"3d_armor:armor", "luantorio:character", "luantorio_offhand:settings"}) do
            assert(pages[id], id)
        end
    end
    log("sample " .. core.write_json({
        user=p:get_player_name(), tab=c.page, marker=marker(p), shown=shown, query=cat.query,
        count=#cat.items, page=cat.page, menu=not not cat.menu, sort=cat.order, reverse=cat.reverse,
        recipe=working and working.recipe, mode=working and working.mode, item=book and book.current and book.current.name,
        icon=form:find("luantorio_inventory_grid_book_4", 1, true) ~= nil,
        coal=inv:get_stack("craft", 1):to_string(), stick=inv:get_stack("craft", 4):to_string(),
        result=inv:get_stack("craftpreview", 1):to_string(),
    }))
    return true
end)

core.register_on_leaveplayer(function(p)
    assert(not sfinv.contexts[p:get_player_name()])
    assert(not luantorio_inventory.after(p, 0, function() error("stale session") end))
    log("PASS released " .. p:get_player_name())
end)
