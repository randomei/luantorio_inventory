assert(core.settings:get_bool("inv10_disposable_world"), "Use completion/run.sh")
local S = core.get_translator("inv10_probe")
local api = luantorio_inventory
local gear, blank = "inv10_probe:gear", "inv10_probe:blank"
local gold, stick, copper = "default:gold_ingot", "default:stick", "default:copper_ingot"
local sand, water, bucket = "default:sand", "bucket:bucket_water", "bucket:bucket_empty"
core.register_craftitem(gear, {description=S("Probe Gear"), inventory_image="luantorio_steel_gear.png"})
core.register_craftitem(blank, {description=S("Probe Blank"), inventory_image="luantorio_iron_plate.png"})
core.register_craft({output=gear .. " 2", recipe={{copper}}})
core.register_craft({output=gear .. " 2", recipe={{gold, stick, stick}}})
core.register_craft({output=blank, recipe={{water, sand}}, replacements={{water, bucket}}})
core.register_craft({type="cooking", output=gear, recipe=blank})
luantorio.recipes.register_constructing({
    id=gear, label=S("Probe Gear"), input=blank, input_count=2, output=gear, energy=240,
})

local store = core.get_mod_storage()
local page, book = "sfinv:crafting", "luantorio_inventory:crafting"
local phase, moves, crafts, joins = 0, 0, 0, 0
local ids, order = {}, {}
local interrupted = 0
local function log(s) core.log("action", "INV10 " .. s) end
local function ctx(p) return sfinv.contexts[p:get_player_name()] end
local function work(p) return ctx(p).luantorio_inventory_working end
local function stacks(inv, list)
    local result = {}
    for i, stack in ipairs(inv:get_list(list)) do
        if not stack:is_empty() then result[tostring(i)] = stack:to_string() end
    end
    return next(result) and result or false
end

local function commit(p, action, id)
    local change = assert(api.stage(p, action, id))
    assert(change())
end

local function setup(p, main, grid, id, action)
    local inv = p:get_inventory()
    commit(p, "clear")
    inv:set_list("craft", {})
    inv:set_list("main", main)
    if id then commit(p, action or "select", id) end
    if grid then inv:set_list("craft", grid) end
    sfinv.set_page(p, page)
end

core.register_on_joinplayer(function(p)
    joins = joins + 1
    p:set_physics_override({gravity=0})
    for i, id in ipairs(api.recipes.acquisitions(gear)) do
        local row = api.recipes.get(id)
        local k = row.family == "manual" and (#row.inputs == 3 and "triple" or "single") or row.family
        ids[k], order[i] = id, k
    end
    ids.bucket = api.recipes.acquisitions(blank)[1]
    local inv = p:get_inventory()
    if store:get_int("saved") > 0 then
        local c = ctx(p)
        assert(not work(p) and not c.luantorio_inventory_book and c.page == page)
        assert(not c.luantorio_inventory_catalog.selected and c.luantorio_inventory_catalog.query == "")
        assert(store:get_string("stacks") == core.write_json({stacks(inv,"main"), stacks(inv,"craft")}))
        if joins == 1 then phase = 19 end
        log("PASS " .. (joins == 1 and "restart" or "reconnect") .. " reset with exact stacks")
    else
        setup(p, {}, {copper})
    end
    log("ready " .. p:get_player_name())
end)

core.register_on_player_inventory_action(function(p, action, inv, info)
    moves = moves + 1
    if info.to_list == "craft" and work(p) and work(p).recipe == ids.bucket then
        log("bucket move after craft " .. crafts .. " result " .. inv:get_stack("craftresult", 1):to_string())
    end
end)
core.register_on_craft(function(stack, p, old, inv)
    crafts = crafts + 1
    log("craft " .. crafts .. " before result " .. stack:to_string() .. " grid " ..
        core.write_json(stacks(inv, "craft")) .. " held " .. inv:get_stack("craftresult",1):to_string())
    if phase >= 20 and phase <= 23 then
        assert(work(p).pending)
        if phase == 23 then return end
        core.after(0, function()
            if phase == 20 then commit(p, "clear")
            elseif phase == 21 then commit(p, "select", ids.single)
            else commit(p, "max", ids.triple) end
        end)
    end
end)

local function submit(p, action, marker, extra)
    local fields = {[marker]="1", ["luantorio_inventory_prepare_" .. action]="1"}
    if extra then fields.luantorio_inventory_clear = "1" end
    for _, handler in ipairs(core.registered_on_player_receive_fields) do
        if handler(p, "", fields) then break end
    end
end

local function stale(p, action)
    local inv, c = p:get_inventory(), ctx(p)
    local before, tab, count = work(p), c.page, moves
    local form = p:get_inventory_formspec()
    local marker = assert(form:match("luantorio_inventory_view_%d+"))
    assert(c.luantorio_inventory_preparation.actions["luantorio_inventory_prepare_" .. action])
    submit(p, action, marker, true)
    assert(form == p:get_inventory_formspec() and moves == count)
    inv:set_list("main", {})
    local grid = core.write_json(stacks(inv, "craft"))
    submit(p, action, marker)
    assert(not stacks(inv, "main") and grid == core.write_json(stacks(inv, "craft")))
    assert(work(p) == before and c.page == tab and moves == count)
    assert(not c.luantorio_inventory_preparation.actions.luantorio_inventory_prepare_max)
    submit(p, action, marker)
    assert(work(p) == before and c.page == tab and moves == count)
    log("PASS mixed, stale supplies and replay " .. tab .. " " .. action)
end

local function advance(p)
    local inv = p:get_inventory()
    phase = phase + 1
    if phase == 1 or phase == 5 then
        -- Restore the original grid after testing virtual placement.
        setup(p, {}, {copper})
        sfinv.set_page(p, book)
    end
    if phase == 1 or phase == 2 then
        local full = {}
        for i = 1, 32 do full[i] = "default:stone 99" end
        full[1] = stick
        if phase == 2 then full[1], full[2] = stick .. " 2", gold end
        inv:set_list("main", full)
    elseif phase == 3 or phase == 5 then
        inv:set_list("main", {gold .. " 3", stick .. " 6"})
    elseif phase == 4 then
        stale(p, "place")
        inv:set_list("main", {gold, stick .. " 2"})
        sfinv.set_player_inventory_formspec(p)
        stale(p, "max")
        inv:set_list("main", {gold})
    elseif phase == 6 then
        inv:set_stack("craft", 3, "")
        inv:set_stack("craft", 4, copper)
    elseif phase == 7 then
        inv:set_list("craft", {gold})
        inv:set_list("main", {stick, copper})
    elseif phase == 8 then
        inv:set_list("main", {stick})
    elseif phase == 9 then
        inv:set_list("craft", {gold})
        inv:set_list("main", {stick .. " 2"})
        sfinv.set_player_inventory_formspec(p)
        stale(p, "max")
    elseif phase == 10 then
        inv:set_list("main", {gold .. " 2", stick .. " 6"})
    elseif phase == 11 then
        inv:set_list("main", {gold .. " 4", stick .. " 8"})
    elseif phase == 12 then
        inv:set_list("craft", {gold .. " 3", stick .. " 3", stick .. " 3"})
    elseif phase == 13 then
        setup(p, {gold .. " 3", stick .. " 6"})
    elseif phase == 14 then
        setup(p, {copper})
    elseif phase == 15 then
        setup(p, {gold .. " 3", stick .. " 3"}, {gold .. " 3", stick .. " 3", stick .. " 3"}, ids.triple)
    elseif phase == 16 then
        setup(p, {water, water, sand .. " 2"}, nil, ids.bucket)
    elseif phase == 17 then
        setup(p, {gold .. " 3", stick .. " 6"}, nil, ids.triple, "max")
    elseif phase == 18 or phase == 19 then
        if phase == 19 then commit(p, "max", ids.triple) end
        assert(work(p).mode == "max" and work(p).remaining == 2)
        store:set_string("stacks", core.write_json({stacks(inv,"main"), stacks(inv,"craft")}))
        store:set_int("saved", phase)
        sfinv.set_page(p, book)
    elseif phase >= 20 and phase <= 23 then
        setup(p, {gold .. " 2", stick .. " 4", copper}, nil, ids.triple)
        -- Widen only this callback's scheduling window. The production
        -- session scheduler still owns and cancels the real deferred job.
        local schedule, test = api.after, phase
        api.after = function(player, delay, callback)
            api.after = schedule
            assert(player == p and delay == 0)
            return schedule(player, test == 23 and 2 or .65, function(live)
                assert(test ~= 23, "Disconnected refill ran")
                local previous, count = work(live), moves
                callback(live)
                assert(work(live) == previous and moves == count)
                interrupted = interrupted + 1
                log("PASS interrupted refill " .. test)
            end)
        end
    elseif phase == 24 then
        setup(p, {copper}, nil, ids.single)
        work(p).recipe = "invalid"
        sfinv.set_player_inventory_formspec(p)
    else
        error(phase)
    end
end

core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    if fields.key_down then advance(p); return true end
    if not fields.key_up then return end
    local inv, c, form = p:get_inventory(), ctx(p), p:get_inventory_formspec()
    local working, b = work(p), c.luantorio_inventory_book
    if phase == 23 and working and working.pending and inv:is_empty("craftresult") then
        store:set_string("stacks", core.write_json({stacks(inv,"main"), stacks(inv,"craft")}))
    end
    local function kind(id)
        for k, v in pairs(ids) do if v == id then return k end end
        return false
    end
    local shown = {}
    for item in form:gmatch("item_image_button%[[^;]+;[^;]+;([^;]+);luantorio_inventory_catalog_pick_%d+;") do
        shown[#shown+1] = item
    end
    local function control(action)
        if form:find("luantorio_inventory_prepare_" .. action .. ";", 1, true) then return "enabled" end
        if form:find("luantorio_inventory_bg_" .. action .. ".png", 1, true) then return "disabled" end
        return "hidden"
    end
    log("sample " .. core.write_json({
        user=p:get_player_name(), phase=phase, moves=moves, crafts=crafts, order=order, shown=shown,
        interrupted=interrupted, pending=working and working.pending or false,
        tab=c.page, selected=working and kind(working.recipe) or false, mode=working and working.mode or false,
        left=working and working.remaining or false, recipe=b and kind(b.current.recipe) or false,
        refresh=form:find("luantorio_inventory_grid_refresh;", 1, true) ~= nil,
        focus=b and b.current.focus or false, place=control("place"), max=control("max"),
        main=stacks(inv,"main"), grid=stacks(inv,"craft"), preview=inv:get_stack("craftpreview",1):to_string(),
        held=inv:get_stack("craftresult",1):to_string(), pink=form:find("bg_missing",1,true) ~= nil,
    }))
    return true
end)
