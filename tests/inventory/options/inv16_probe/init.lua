assert(core.settings:get_bool("inv16_disposable_world"), "Use options/run.sh")
local S = core.get_translator("inv16_probe")
local function log(s) core.log("action", "INV16 " .. s) end
local function item(id, title, icon, groups)
    local name = "inv16_probe:" .. id
    core.register_craftitem(name, {description=S(title), inventory_image=icon, groups=groups})
    return name
end
local red = item("red", "Red part", "default_apple.png", {paint=1, warm=1})
local blue = item("blue", "Blue part", "default_diamond.png", {paint=1})
local alpha = item("alpha", "Sample Alpha", "luantorio_iron_plate.png")
local beta = item("beta", "Sample Beta", "luantorio_steel_gear.png")
local gamma = item("gamma", "Sample Gamma", "default_stick.png")
local delta = item("delta", "Sample Delta", "default_brick.png")
local echo = item("echo", "Sample Echo", "default_paper.png")
local fox = item("fox", "Sample Fox", "default_gold_ingot.png")
local hotel = item("hotel", "Sample Hotel", "default_copper_ingot.png")
core.register_craft({output=alpha, recipe={{red, "", red}}})
core.register_craft({output=beta, type="shapeless", recipe={"group:paint", red, "group:paint,warm"}})
core.register_craft({output=gamma, recipe={{blue}}})
core.register_craft({output=gamma, recipe={{"default:gold_ingot"}}})
core.register_craft({output=delta, type="cooking", recipe=red})
core.register_craft({output=echo, recipe={{alpha}}})
core.register_craft({output=fox, recipe={{red, red}, {"group:paint,warm", "group:paint"}}})
luantorio.recipes.register_constructing({id=hotel, label="Sample Hotel", input=red,
    output=hotel, input_count=1, output_count=1, time=1, energy=1})

local function dispatch(p, fields)
    for _, cb in ipairs(core.registered_on_player_receive_fields) do
        if cb(p, "", fields) then return end
    end
    error("Unconsumed action")
end

local function seed(p, rich)
    local inv = p:get_inventory()
    local main = {red, "default:stick", "default:coal_lump", blue .. " 2", "default:wood 12"}
    if rich then
        main[2] = "default:stick 20"
        local supplies = {"cobble","stone","sand","dirt","steel_ingot","copper_ingot","gold_ingot",
            "glass","paper","book","clay_lump","tree","diamond","mese_crystal","torch","obsidian",
            "jungletree","junglewood","acacia_wood","pine_wood","tin_ingot","bronze_ingot","cotton"}
        for _, name in ipairs(supplies) do
            if core.registered_items["default:" .. name] then table.insert(main, "default:" .. name .. " 60") end
        end
    end
    inv:set_list("main", main)
    local extra = ItemStack(red)
    extra:get_meta():set_string("serial", "in-grid")
    inv:set_list("craft", {"","","","","","","","",extra})
end

core.register_on_joinplayer(function(p)
    local name = p:get_player_name()
    p:set_physics_override({gravity=0})
    seed(p, name == "Peer")
    if name == "Peer" then
        p:set_pos({x=15, y=1, z=0})
        core.after(.2, function()
            local function press(key)
                local m = assert(p:get_inventory_formspec():match("luantorio_inventory_view_%d+"))
                dispatch(p, {[m]="1", ["luantorio_inventory_catalog_" .. key]="true"})
            end
            press("options")
            press("mode_only")
            press("done")
            log("peer filtered")
        end)
    elseif name == "Russian" then
        local privs = core.get_player_privs(name)
        privs.creative = true
        core.set_player_privs(name, privs)
    end
    log("ready " .. name)
end)

local function verify_order(state)
    local last, previous
    for _, item in ipairs(state.items) do
        local ready = state.available and state.available[item.name] ~= nil or false
        if state.mode == "only" then assert(ready) end
        if last then
            assert(previous or not ready)
            if previous == ready then
                local function key(v)
                    local first = state.order == "name" and "" or tostring(v[state.order])
                    if state.order == "category" then first = ("%02d"):format(v.category) end
                    return first .. "\1" .. state.keys[v.id] .. "\1" .. v.name
                end
                local a, b = key(last), key(item)
                if state.reverse then a, b = b, a end
                assert(a < b, a .. " / " .. b)
            end
        end
        last, previous = item, ready
    end
end

local function benchmark(p)
    local evaluate = dofile(core.get_modpath("luantorio_inventory") .. "/availability.lua")
    local peer = assert(core.get_player_by_name("Peer"))
    local a, b = p:get_inventory(), peer:get_inventory()
    local ca, cb = {}, {}
    local small, large = evaluate(a, ca), evaluate(b, cb)
    assert(small[beta] and not small[fox] and large["default:pick_steel"] and not small["default:pick_steel"], core.write_json({small=small, pick=large["default:pick_steel"]}))
    assert(sfinv.contexts.Peer.luantorio_inventory_catalog.mode == "only")
    local start = core.get_us_time()
    for i=1,50 do
        ca.luantorio_inventory_availability, cb.luantorio_inventory_availability = nil, nil
        evaluate(a, ca)
        evaluate(b, cb)
    end
    local mid = core.get_us_time()
    for i=1,100 do evaluate(a, ca); evaluate(b, cb) end
    local finish = core.get_us_time()
    log(("PASS two players, %d recipes, mean per player %.1f us rebuild / %.1f us cached"):
        format(#luantorio_inventory.recipes.ids(), (mid-start)/100, (finish-mid)/200))

    -- Compare checking alternatives in index order against the current
    -- availability hint followed by the same exact grid plan.
    local ids = luantorio_inventory.recipes.acquisitions(gamma)
    local function plan(id)
        return luantorio_inventory.plan(a, {action="select", recipe=id})
    end
    local function first()
        for _, id in ipairs(ids) do if plan(id).crafts > 0 then return id end end
    end
    assert(first() == small[gamma])
    start = core.get_us_time()
    for i=1,100 do assert(first() == small[gamma]) end
    mid = core.get_us_time()
    for i=1,100 do assert(plan(evaluate(a, ca)[gamma]).crafts > 0) end
    finish = core.get_us_time()
    log(("PASS complete alternative %d/%d, %.1f us scanning / %.1f us hint and exact plan"):
        format(table.indexof(ids, small[gamma]), #ids, (mid-start)/100, (finish-mid)/100))
    local id = luantorio_inventory.recipes.acquisitions(fox)[1]
    local function buttons(reuse)
        local place = luantorio_inventory.plan(a, {action="place", recipe=id})
        local max = reuse and place.reason == "missing" and place or
            luantorio_inventory.plan(a, {action="max", recipe=id})
        assert(place.reason == "missing" and max.reason == "missing")
    end
    start = core.get_us_time()
    for i=1,100 do buttons(false) end
    mid = core.get_us_time()
    for i=1,100 do buttons(true) end
    finish = core.get_us_time()
    log(("PASS missing ingredients, %.1f us independent plans / %.1f us shared shortage"):
        format((mid-start)/100, (finish-mid)/100))
end

local phase = 0
core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    local name, inv = p:get_player_name(), p:get_inventory()
    local c, form = sfinv.contexts[name], p:get_inventory_formspec()
    local s = c.luantorio_inventory_catalog
    local marker = assert(form:match("luantorio_inventory_view_%d+"))
    if fields.key_down and name == "Options" then
        phase = phase + 1
        if phase == 1 then
            benchmark(p)
            local function reject(key)
                dispatch(p, {[marker]="1", ["luantorio_inventory_catalog_"..key]="true"})
                assert(p:get_inventory_formspec() == form and c.luantorio_inventory_catalog == s)
            end
            assert(s.menu)
            reject("pick_" .. s.items[1].id)
            reject("next")
            reject("mode_unknown")
            reject("order_mod")
            log("PASS menu rejects hidden item, pager, invalid and hidden choices")
        elseif phase == 2 then
            inv:set_stack("main", 1, red .. " 2")
            for i=6,32 do inv:set_stack("main", i, "default:stone 99") end
            local id = luantorio_inventory.recipes.acquisitions(alpha)[1]
            assert(luantorio_inventory.plan(inv, {action="select", recipe=id}).reason == "return_space")
            log("PASS old grid blocked by full main")
        elseif phase == 3 then
            seed(p, true)
        elseif phase == 4 then
            seed(p, false)
        elseif phase == 5 then
            inv:set_list("main", {"default:coal_lump", "default:stick"})
            inv:set_list("craft", {})
        elseif phase == 6 then
            inv:set_stack("main", 1, "default:coal_lump")
            inv:set_stack("main", 2, "default:stick")
        end
        return true
    end
    if not fields.key_up then return end
    verify_order(s)
    if s.selected == gamma and c.page == "luantorio_inventory:crafting" then
        assert(c.luantorio_inventory_book.current.recipe == s.available[gamma])
    end
    local names, visible = {}, {}
    for _, entry in ipairs(s.items) do
        if entry.name:sub(1,12) == "inv16_probe:" then names[#names+1] = entry.name:sub(13) end
    end
    for id in form:gmatch("item_image_button%[[^;]+;[^;]+;([^;]+);luantorio_inventory_catalog_pick_") do
        visible[#visible+1] = id
        assert(id == s.items[(s.page-1)*42+#visible].name)
    end
    assert(#visible == (s.menu and 0 or math.min(42, #s.items-(s.page-1)*42)))
    local function count(id)
        local n = 0
        for _, st in ipairs(inv:get_list("main")) do if st:get_name() == id then n=n+st:get_count() end end
        return n
    end
    log("sample " .. core.write_json({user=name, tab=c.page, mode=s.mode, sort=s.order, rev=s.reverse,
        menu=not not s.menu, drop=not not s.dropdown, count=#s.items, names=names, page=s.page, pages=s.pages,
        query=s.query, category=s.category, selected=s.selected, gamma=count(gamma), torches=count("default:torch"),
        preview=inv:get_stack("craftpreview",1):to_string(), marker=marker, language=core.get_player_information(name).lang_code}))
    return true
end)
