assert(core.settings:get_bool("inv08_disposable_world"), "Use grid/run.sh")
local api = luantorio_inventory
local hand = core.get_modpath("luantorio_offhand") and "luantorio_offhand"
local rod, gear = "luantorio:iron_rod", "luantorio:iron_gear"
local coal, pick = "default:coal_lump", "default:pick_steel"
local phase, saved, pending, old_marker
local checks, events, crafts = {}, {}, 0
local deny, observer
local function pass(label) core.log("action", "INV08 PASS " .. label) end

-- Coal alone predicts dye. The test selection needs a second ingredient.
core.register_craft({output = "default:diamondblock", recipe = {{coal, pick}}})
core.register_craft({output = "default:goldblock", recipe = {{gear, pick}}})
core.register_craft({output = "default:copperblock", recipe = {{gear, pick}}})
local function manual(name, first)
    for _, id in ipairs(api.recipes.acquisitions(name)) do
        local row = api.recipes.get(id)
        if row.family == "manual" and (not first or row.inputs[1].name == first) then return id end
    end
    error(name)
end
local function working(p)
    -- On reconnect the engine can predict a saved grid before SFINV joins.
    local context = sfinv.contexts[p:get_player_name()]
    return context and context.luantorio_inventory_working
end
local function marker(p) return assert(p:get_inventory_formspec():match("luantorio_inventory_view_%d+")) end
local function expect(actual, expected)
    assert(actual:equals(ItemStack(expected)), actual:to_string() .. " expected " .. ItemStack(expected):to_string())
end
local function stack(name, count, tag, wear)
    local s = ItemStack(name)
    s:set_count(count)
    if tag then s:get_meta():set_string("serial", tag) end
    if wear then s:set_wear(wear) end
    return s
end

local function unchanged(inv, before)
    for list, slots in pairs(before) do
        assert(inv:get_size(list) == #slots)
        for i, s in ipairs(slots) do expect(inv:get_stack(list, i), s) end
    end
end

-- Account for each real unit by matching exact stacks, independently of
-- the planner and callback log. Preview stacks are never owned resources.
local function conserved(inv, before)
    local items = {}
    for _, list in ipairs({"craft", "main"}) do
        for _, s in ipairs(before[list]) do items[#items + 1] = ItemStack(s) end
    end
    for _, list in ipairs({"craft", "main"}) do
        for _, s in ipairs(inv:get_list(list)) do
            local n = s:get_count()
            for _, src in ipairs(items) do
                if n > 0 and src:peek_item():equals(s:peek_item()) then
                    n = n - src:take_item(n):get_count()
                end
            end
            assert(n == 0, "Unaccounted item " .. s:to_string())
        end
    end
    for _, src in ipairs(items) do assert(src:is_empty(), "Lost " .. src:to_string()) end
    if hand then expect(inv:get_stack(hand, 1), before[hand][1]) end
    assert(crafts == 0 and inv:is_empty("craftresult"))
end

local function set(p, main, grid)
    local inv = p:get_inventory()
    for list, values in pairs({main = main, craft = grid or {}}) do
        local slots = {}
        for i = 1, inv:get_size(list) do slots[i] = ItemStack(values[i]) end
        inv:set_list(list, slots)
    end
    sfinv.contexts[p:get_player_name()].luantorio_inventory_working = nil
    checks, events = {}, {}
end
local function fill(inv, space)
    local main = {}
    for i = 1, inv:get_size("main") do main[i] = "default:stone 99" end
    main[1] = stack(coal, 99 - space)
    main[2] = "dye:black"
    inv:set_list("main", main)
end

local function key(m)
    return table.concat({m.from_list, m.from_index, m.to_list, m.to_index, m.count}, "/")
end
core.register_allow_player_inventory_action(function(p, action, inv, info)
    assert(action == "move")
    checks[#checks + 1] = key(info)
    if deny then return deny(p, inv, info) end
end)
core.register_on_player_inventory_action(function(p, action, inv, info)
    if observer then observer(p, inv, info) end
    info.count = -123 -- The next observer must receive its own copy.
end)
core.register_on_player_inventory_action(function(p, action, inv, info)
    events[#events + 1] = key(info)
end)
core.register_on_craft(function() crafts = crafts + 1 end)

local function verify(p)
    local inv, ctx = p:get_inventory(), sfinv.contexts[p:get_player_name()]
    local wrench = manual("luantorio:wrench")
    local test = manual("default:diamondblock", coal)
    if hand then inv:set_stack(hand, 1, coal .. " 3") end
    local function stage(action, recipe)
        return assert(api.stage(p, action, recipe))
    end
    local function apply(action, recipe)
        local before = inv:get_lists()
        checks, events = {}, {}
        local commit = stage(action, recipe)
        unchanged(inv, before)
        assert(commit())
        conserved(inv, before)
        assert(table.concat(checks, ",") == table.concat(events, ","))
        local after = inv:get_lists()
        assert(not commit())
        unchanged(inv, after)
        return working(p)
    end
    local function reject(commit, why)
        local before, selection = inv:get_lists(), working(p)
        local n = #events
        local ok, reason = commit()
        assert(not ok and reason == why, tostring(reason) .. " expected " .. why)
        unchanged(inv, before)
        assert(working(p) == selection and #events == n and not commit())
    end

    set(p, {gear .. " 3", rod .. " 8"})
    local denied = stage("max", wrench)
    deny = function(_, _, info)
        if #checks == 3 then return info.count - 1 end
        info.count = 0
    end
    reject(denied, "denied")
    assert(#checks == 3)
    deny = function() error("injected permission error") end
    reject(stage("max", wrench), "denied")
    deny = nil
    pass("partial permission and thrown permission reject the entire batch without observers")

    local stale = stage("place", wrench)
    inv:set_stack("main", 2, stack(rod, 8, "changed"))
    reject(stale, "stale")
    stale = stage("place", wrench)
    sfinv.set_player_inventory_formspec(p)
    reject(stale, "stale")
    local changed = stage("place", wrench)
    deny = function(_, ref)
        ref:set_stack("main", 1, gear .. " 2")
    end
    local ok, reason = changed()
    assert(not ok and reason == "stale" and #events == 0 and inv:is_empty("craft"))
    expect(inv:get_stack("main", 1), gear .. " 2")
    expect(inv:get_stack("main", 2), stack(rod, 8, "changed"))
    deny = nil
    pass("changed metadata, retired render and permission-time edits invalidate the plan without overwriting edits")

    set(p, {gear, pick})
    local winner = core.get_craft_result({method = "normal", width = 2, items = {gear, pick}})
    local other = winner.item:get_name() == "default:goldblock" and "default:copperblock" or "default:goldblock"
    reject(stage("place", manual(other, gear)), "recipe_changed")
    pass("a competing native recipe cannot substitute a different result")

    set(p, {gear .. " 3", rod .. " 8"})
    local nested = stage("place", wrench)
    local reentered, seen = false, 0
    deny = function(_, _, info)
        if not reentered then
            local success, why = nested()
            assert(not success and why == "busy")
            reentered = true
        end
        local n = info.count
        info.count = 0
        return n
    end
    observer = function(player, ref, info)
        assert(working(player).mode == "max" and not api.stage(player, "clear"))
        expect(ref:get_stack("main", 1), gear)
        expect(ref:get_stack("main", 2), rod .. " 2")
        for _, i in ipairs({4, 5, 8}) do expect(ref:get_stack("craft", i), rod .. " 2") end
        expect(ref:get_stack("craft", 2), gear .. " 2")
        assert(info.count == 2)
        seen = seen + 1
        if seen == 1 then error("injected observer error") end
    end
    local batch = apply("max", wrench)
    observer, deny = nil, nil
    assert(batch.remaining == 2 and reentered and seen == 4 and #events == 4)
    assert(table.concat(events, ",") == "main/1/craft/2/2,main/2/craft/4/2,main/2/craft/5/2,main/2/craft/8/2")
    assert(not api.stage(p, "refill", wrench))
    deny = function() return 0 end
    reject(stage("select", test), "denied")
    deny = nil
    assert(working(p) == batch and batch.remaining == 2)
    stale = stage("clear")
    batch.mode = "ordinary"
    reject(stale, "stale")
    batch.mode = "max"
    stale = stage("clear")
    batch.recipe = test
    reject(stale, "stale")
    batch.recipe = wrench
    pass("four verified Max moves, isolated observers after commit, nested calls, replay, changed mode and recipe")

    -- Make the second list write fail in three distinct ways. Restore the
    -- engine method immediately after each synchronous attempt.
    local methods = getmetatable(inv)
    for _, failure in ipairs({"before", "after", "silent"}) do
        local original, attempted = methods.set_list, 0
        local commit = stage("clear")
        methods.set_list = function(ref, list, items)
            attempted = attempted + 1
            if list == "craft" then
                if failure == "silent" then return end
                if failure == "after" then original(ref, list, items) end
                error("injected second write failure")
            end
            return original(ref, list, items)
        end
        local ran, err = pcall(reject, commit, "write_failed")
        methods.set_list = original
        assert(ran, err)
        assert(attempted == 2 and working(p) == batch and batch.remaining == 2)
    end
    assert(not apply("clear"))
    pass("second write threw before and after storing or silently skipped, exact rollback and successful retry")

    local worn, custom = stack(pick, 1, "heavy", 1234), stack(coal, 5, "A")
    set(p, {worn, custom, stack(coal, 8, "B")})
    local selected = apply("place", test)
    assert(selected.recipe == test and selected.mode == "ordinary" and #events == 2)
    expect(inv:get_stack("craft", 2), worn)
    expect(inv:get_stack("craft", 1), stack(coal, 1, "A"))
    apply("refill", test)
    assert(#events == 0)
    local other = stage("clear")
    apply("select", test)
    reject(other, "stale")
    assert(not apply("clear"))
    expect(inv:get_stack("main", 1), worn)
    expect(inv:get_stack("main", 2), custom)
    expect(inv:get_stack("main", 3), stack(coal, 8, "B"))
    pass("worn tool and two custom serials conserved, no output, same recipe retains compatible stacks")

    set(p, {coal .. " 5"})
    selected = apply("select", test)
    assert(selected.virtual[2].name == pick and selected.virtual[2].count == 1)
    inv:set_stack("craft", 1, coal .. " 5")
    fill(inv, 4)
    local before, virtual = inv:get_lists(), selected.virtual
    for _, action in ipairs({"select", "max", "place"}) do
        local attempt, why = api.stage(p, action, wrench)
        assert(not attempt and why == "return_space")
        unchanged(inv, before)
        assert(working(p) == selected and selected.mode == "ordinary" and selected.recipe == test
            and selected.virtual == virtual and virtual[2].name == pick)
    end
    inv:set_stack("main", 3, gear)
    inv:set_stack("main", 4, rod .. " 3")
    local blocked, why = api.stage(p, "place", wrench)
    assert(not blocked and why == "return_space")
    inv:set_stack("main", 1, coal .. " 94")
    deny = function(_, _, info) if info.from_list == "craft" then return 0 end end
    reject(stage("place", wrench), "denied")
    deny = nil
    assert(working(p) == selected and selected.virtual == virtual)
    local placed = apply("place", wrench)
    assert(placed.recipe == wrench and not next(placed.virtual))
    expect(inv:get_stack("main", 1), coal .. " 99")
    expect(inv:get_stack("craft", 2), gear)
    pass("one unit short blocks replacement, preserving partial selection, then veto and successful replacement")

    -- A real client will Clear once with full main and once with a partial merge.
    set(p, {coal .. " 5"})
    apply("select", test)
    inv:set_stack("craft", 1, coal .. " 5")
    fill(inv, 0)
    assert(inv:room_for_item("main", coal) == (hand ~= nil))
    checks, events = {}, {}
    sfinv.set_player_inventory_formspec(p)
    old_marker = marker(p)
    phase = "full"
end

local function replay(p, token, mixed)
    local before, selection = p:get_inventory():get_lists(), working(p)
    local fields = {[token] = "1", luantorio_inventory_clear = "Clear"}
    if mixed then fields.luantorio_inventory_tab_2 = "Crafting" end
    local form = p:get_inventory_formspec()
    for _, handler in ipairs(core.registered_on_player_receive_fields) do
        if handler(p, "", fields) then break end
    end
    unchanged(p:get_inventory(), before)
    assert(form == p:get_inventory_formspec() and working(p) == selection)
end

core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity = 0})
    if phase == "rejoin" then
        local ok, reason = pending()
        assert(not ok and reason == "stale" and not working(p))
        unchanged(p:get_inventory(), saved)
        replay(p, old_marker)
        pass("same-name reconnect preserved real stacks, discarded selection and rejected the previous commit and form")
        phase = "done"
    end
    core.log("action", "INV08 ready " .. p:get_player_name())
end)

core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    local inv = p:get_inventory()
    if fields.key_down and phase == "full" then
        assert(not working(p) and marker(p) ~= old_marker and #events == 0)
        expect(inv:get_stack("craft", 1), coal .. " 5")
        expect(inv:get_stack("craftpreview", 1), "dye:black 4")
        replay(p, old_marker)
        replay(p, marker(p), true)
        pass("full Clear cancelled selection, retained five coal and restored the native dye preview")
        fill(inv, 5)
        local commit = assert(api.stage(p, "select", manual("default:diamondblock", coal)))
        assert(commit())
        fill(inv, 2)
        inv:set_stack("craft", 1, coal .. " 5")
        sfinv.set_player_inventory_formspec(p)
        old_marker = marker(p)
        checks, events = {}, {}
        phase = "partial"
    elseif fields.key_down and phase == "partial" then
        assert(not working(p) and #events == 1 and events[1] == "craft/1/main/1/2")
        replay(p, old_marker)
        expect(inv:get_stack("main", 1), coal .. " 99")
        expect(inv:get_stack("craft", 1), coal .. " 3")
        expect(inv:get_stack("craftpreview", 1), "dye:black 4")
        if hand then expect(inv:get_stack(hand, 1), coal .. " 3") end
        for _, obj in pairs(core.luaentities) do assert(obj.name ~= "__builtin:item") end
        pass("partial Clear merged two, left three, no drops, no offhand routing, rejected click replay")
        phase = "collect"
    elseif fields.key_down and phase == "collect" then
        assert(crafts == 1)
        expect(inv:get_stack("main", 2), "dye:black 5")
        expect(inv:get_stack("craft", 1), coal .. " 2")
        pass("ordinary native collection after Clear consumed one coal and delivered four dye")
        inv:set_stack("main", 1, coal .. " 96")
        checks, events = {}, {}
        deny = function() return 0 end
        old_marker = marker(p)
        phase = "veto"
    elseif fields.key_down and phase == "veto" then
        assert(#checks == 1 and #events == 0 and marker(p) ~= old_marker)
        deny = nil
        replay(p, old_marker)
        assert(#checks == 1)
        phase = "free"
    elseif fields.key_down and phase == "free" then
        assert(inv:is_empty("craft") and inv:is_empty("craftpreview"))
        expect(inv:get_stack("main", 1), coal .. " 98")
        assert(#events == 1 and events[1] == "craft/1/main/1/2")
        pass("free-mode Clear honoured veto, retired the form and moved the whole stack on a fresh click")
        fill(inv, 5)
        local commit = assert(api.stage(p, "select", manual("default:diamondblock", coal)))
        assert(commit())
        sfinv.set_player_inventory_formspec(p)
        pending = assert(api.stage(p, "clear"))
        old_marker = marker(p)
        saved = {main = inv:get_list("main"), craft = inv:get_list("craft")}
        if hand then saved[hand] = inv:get_list(hand) end
        phase = "rejoin"
    elseif fields.key_up then
        if not phase then verify(p) end
        local w = working(p)
        core.log("action", "INV08 sample " .. core.write_json({
            user = p:get_player_name(), offhand = hand ~= nil, phase = phase, selected = w ~= nil,
            coal = inv:get_stack("main", 1):get_count(), grid = inv:get_stack("craft", 1):get_count(),
            preview = inv:get_stack("craftpreview", 1):to_string(), crafts = crafts,
        }))
    else
        return
    end
    return true
end)
