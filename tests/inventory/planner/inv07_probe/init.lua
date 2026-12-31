assert(core.settings:get_bool("inv07_disposable_world"), "Use planner/run.sh")
local S = core.get_translator("inv07_probe")
local index = luantorio_inventory.recipes
local offhand = core.get_modpath("luantorio_offhand") ~= nil
local slot = "luantorio_offhand"
local rod, gear = "luantorio:iron_rod", "luantorio:iron_gear"
local function item(id, groups, limit)
    local name = "inv07_probe:" .. id
    groups = groups or {}
    groups.not_in_creative_inventory = 1
    core.register_craftitem(name, {
        description = S("Recipe test"), inventory_image = "blank.png",
        groups = groups, stack_max = limit or 99,
    })
    return name
end

local a = item("a", {inv07_wide = 1, inv07_narrow = 1})
local b = item("b", {inv07_wide = 1})
local c = item("c", {inv07_wide = 1, inv07_narrow = 1}, 4)
local narrow, wide = "group:inv07_wide,inv07_narrow", "group:inv07_wide"
local token = item("token")
local shaped, shapeless, single, tool = item("shaped"), item("shapeless"), item("single"), item("tool")
core.register_craft({output = shaped, recipe = {{wide, narrow}, {a, ""}}})
core.register_craft({type = "shapeless", output = shapeless, recipe = {wide, narrow, a, token}})
core.register_craft({output = single, recipe = {{wide}}})
core.register_craft({output = tool, recipe = {{"default:pick_steel"}}})

local function manual(name)
    for _, id in ipairs(index.acquisitions(name)) do
        if index.get(id).family == "manual" then return id end
    end
    error(name)
end

local function pass(message) core.log("action", "INV07 PASS " .. message) end

local function stack(name, count, tag, wear)
    local result = ItemStack(name)
    result:set_count(count)
    if tag then result:get_meta():set_string("serial", tag) end
    if wear then result:set_wear(wear) end
    return result
end

local function expect(actual, expected)
    local desired = ItemStack(expected)
    assert(actual:equals(desired), actual:to_string() .. " expected " .. desired:to_string())
end

local function same_inventory(inv, original)
    for name, list in pairs(original) do
        assert(inv:get_size(name) == #list)
        for i, old in ipairs(list) do expect(inv:get_stack(name, i), old) end
    end
end

local function conserve(before, after)
    local totals = {}
    local function count(lists, sign)
        for _, name in ipairs({"craft", "main"}) do
            for _, value in ipairs(lists[name]) do
                if not value:is_empty() then
                    assert(value:get_count() <= value:get_stack_max())
                    local unit = value:peek_item()
                    local record
                    for _, row in ipairs(totals) do
                        if unit:equals(row.unit) then record = row; break end
                    end
                    if not record then
                        record = {unit = unit, count = 0}
                        table.insert(totals, record)
                    end
                    record.count = record.count + sign * value:get_count()
                end
            end
        end
    end
    count(before, 1)
    count(after, -1)
    for _, row in ipairs(totals) do assert(row.count == 0, row.unit:to_string()) end
end

-- Independent reference: explicitly try each possible choice for the
-- broad, narrow and exact cells, including leaving a position empty.
local function oracle(na, nb, nc)
    local best, filled = 0, 0
    for wide_choice = 0, 3 do
        for _, narrow_choice in ipairs({0, 1, 3}) do
            for exact_choice = 0, 1 do
                local used = {[0] = 0, 0, 0, 0}
                for _, i in ipairs({wide_choice, narrow_choice, exact_choice}) do used[i] = used[i] + 1 end
                if used[1] <= na and used[2] <= nb and used[3] <= nc then
                    filled = math.max(filled, 3 - used[0])
                    if used[0] == 0 then
                        local n = math.floor(na / used[1])
                        if used[2] > 0 then n = math.min(n, math.floor(nb / used[2])) end
                        if used[3] > 0 then n = math.min(n, math.floor(nc / used[3]), 4) end
                        best = math.max(best, n)
                    end
                end
            end
        end
    end
    return best, 3 - filled
end

local function verify(player)
    local inv = player:get_inventory()
    local wrench, mixed = manual("luantorio:wrench"), manual(shaped)
    local unordered, any, pick = manual(shapeless), manual(single), manual(tool)
    local ctx = sfinv.contexts[player:get_player_name()]
    local calls = 0
    local function set(main, grid)
        local function write(list, values)
            local stacks = {}
            for i = 1, inv:get_size(list) do stacks[i] = ItemStack(values[i]) end
            inv:set_list(list, stacks)
        end
        write("main", main)
        write("craft", grid or {})
    end
    local function full()
        local main = {}
        for i = 1, inv:get_size("main") do main[i] = "default:stone 99" end
        return main
    end
    local function plan(action, id, selected)
        local before = inv:get_lists()
        local request = {action = action, recipe = id, selected = selected}
        local working = {recipe = selected, mode = "ordinary", virtual = {[2] = gear}}
        ctx.luantorio_inventory_working = working
        local result = luantorio_inventory.plan(inv, request)
        calls = calls + 1
        assert(request.selected == selected and request.recipe == id and request.action == action)
        assert(ctx.luantorio_inventory_working == working and working.recipe == selected
            and working.mode == "ordinary" and working.virtual[2] == gear)
        same_inventory(inv, before)
        same_inventory(inv, result.before)
        assert(result.ok == (result.after ~= nil))
        if result.ok then
            conserve(before, result.after)
            if result.crafts > 0 then
                local output = core.get_craft_result({method = "normal", width = 3, items = result.after.craft})
                expect(output.item, index.get(id).outputs[1].stack)
            end
        end
        return result
    end

    set({})
    local manual_count, cooking = 0, nil
    for _, id in ipairs(index.ids()) do
        local row = index.get(id)
        if row.family == "manual" then
            local empty = plan("select", id)
            assert(empty.ok and empty.crafts == 0, id)
            for i, input in ipairs(row.inputs) do
                local slot = i
                if row.width > 0 then
                    slot = input.slot + math.floor((input.slot - 1) / row.width) * (3 - row.width)
                end
                assert(empty.required[slot] == input.name and empty.missing[slot].name == input.name)
            end
            manual_count = manual_count + 1
        elseif row.family == "cooking" then
            cooking = id
        end
    end
    pass(manual_count .. " live manual layouts and per-cell shortages with empty supplies")

    local function wrench_case()
        set({rod .. " 7", gear .. " 3"}, {[4] = rod})
        local batch = plan("max", wrench, wrench)
        assert(batch.ok and batch.crafts == 2)
        for _, i in ipairs({4, 5, 8}) do expect(batch.after.craft[i], rod .. " 2") end
        expect(batch.after.craft[2], gear .. " 2")
        expect(batch.after.main[1], rod .. " 2")
        expect(batch.after.main[2], gear)
        return batch
    end
    local batch = wrench_case()
    batch.after.craft[4]:clear()
    batch.before.main[1]:clear()
    expect(inv:get_stack("craft", 4), rod)
    expect(inv:get_stack("main", 1), rod .. " 7")
    pass("Factory Wrench 2 crafts, slots 2/4/5/8 each 2, surplus 2 rods and 1 gear, detached snapshots")

    set({rod .. " 2"})
    local partial = plan("select", wrench)
    assert(partial.ok and partial.crafts == 0 and partial.missing[2].name == gear)
    assert(partial.missing[8].name == rod and partial.missing[8].count == 1)
    expect(partial.after.craft[4], rod)
    expect(partial.after.craft[5], rod)
    assert(plan("max", wrench, wrench).reason == "missing")
    assert(plan("place", wrench).reason == "missing")
    assert(plan("refill", wrench, mixed).reason == "stale_refill")
    local refill = plan("refill", wrench, wrench)
    assert(refill.ok and refill.missing[8] and refill.missing[2])
    set({rod .. " 2"}, {[4] = rod, [2] = gear})
    assert(plan("max", wrench, wrench).crafts == 1)
    assert(plan("place", wrench, wrench).crafts == 1)
    assert(plan("refill", wrench, wrench).crafts == 1)
    set({gear .. " 2"}, {[4] = rod .. " 7"})
    batch = plan("max", wrench, wrench)
    assert(batch.crafts == 2)
    expect(batch.after.main[1], rod)
    local limit = ItemStack(rod):get_stack_max()
    assert(limit == ItemStack(gear):get_stack_max())
    set({stack(rod, limit), stack(rod, limit), stack(rod, limit), rod .. " 3", stack(gear, limit), gear})
    batch = plan("max", wrench)
    assert(batch.crafts == limit)
    for _, i in ipairs({2, 4, 5, 8}) do assert(batch.after.craft[i]:get_count() == limit) end
    pass("Wrench zero, exactly one, repeated-slot redistribution and stack limit " .. limit)
    pass("partial select/refill, all-or-nothing place/Max and stale refill")

    set({b, c, a})
    local single_plan = plan("place", mixed)
    assert(single_plan.crafts == 1)
    expect(single_plan.after.craft[1], b)
    expect(single_plan.after.craft[2], c)
    expect(single_plan.after.craft[4], a)
    set({b, c}, {[1] = a})
    assert(plan("place", mixed, mixed).crafts == 1)
    set({}, {[1] = a})
    local retained = plan("refill", mixed, mixed)
    assert(retained.missing[2] and retained.missing[4])
    expect(retained.after.craft[1], a)
    set({b .. " 8", c .. " 2", a .. " 2"}, {[1] = stack(b, 2, "held")})
    local tied = plan("max", mixed, mixed)
    assert(tied.crafts == 2)
    expect(tied.after.craft[1], stack(b, 2, "held"))
    set({token, c}, {[5] = a, [9] = b})
    local permuted = plan("place", unordered, unordered)
    assert(permuted.crafts == 1 and not next(permuted.conflicts))
    expect(permuted.after.craft[5], a)
    expect(permuted.after.craft[9], b)
    set({a .. " 8", b .. " 9", c .. " 4", c .. " 4", token .. " 9"})
    assert(plan("max", unordered).crafts == 4)
    pass("width-two shaped slots, unordered noncanonical cells, broad + conjunctive groups and exact ingredient")

    for na = 0, 6 do
        for nb = 0, 6 do
            for nc = 0, 6 do
                local expected, lacking = oracle(na, nb, nc)
                set({stack(a, na), stack(b, nb), stack(c, math.min(4, nc)),
                    stack(c, math.max(0, nc - 4)), token .. " 7"})
                for _, id in ipairs({mixed, unordered}) do
                    local max = plan("max", id)
                    assert(max.crafts == expected and max.ok == (expected > 0))
                    local one = plan("select", id)
                    local count = 0
                    for _, shortage in pairs(one.missing) do count = count + shortage.count end
                    assert(one.ok and count == lacking and one.crafts == math.min(1, expected))
                end
            end
        end
    end
    pass("343 supply combinations for each shape match independent maximum and missing quantities")

    set({gear}, {[1] = b, [4] = "default:stick"})
    local wrong = plan("max", wrench, wrench)
    assert(not wrong.ok and wrong.reason == "conflict" and wrong.conflicts[1] == "extra")
    assert(wrong.conflicts[4] == "incompatible" and wrong.missing[4] and wrong.missing[5] and wrong.missing[8])
    assert(plan("place", "absent").reason == "invalid_recipe")
    assert(plan("max", assert(cooking)).reason == "invalid_recipe")
    local main = full()
    main[1] = stack(rod, limit - 2)
    set(main, {[4] = rod .. " 5"})
    local clear = plan("clear", nil, wrench)
    assert(clear.ok and not clear.returns.fits and clear.returns.moved[4] == 2)
    expect(clear.returns.remaining[4], rod .. " 3")
    expect(clear.after.craft[4], rod .. " 3")
    local blocked = plan("place", mixed, wrench)
    assert(blocked.reason == "return_space" and blocked.missing[4].name == a)
    main[2] = gear
    set(main, {[4] = rod .. " 5"})
    assert(plan("place", wrench, mixed).reason == "return_space")
    assert(plan("place", wrench, wrench).ok)
    main[3] = ""
    set(main, {[4] = rod .. " 5"})
    assert(plan("place", wrench, mixed).ok)
    pass("conflicts, invalid IDs, partial Clear, simultaneous shortage and blocked return, reuse and full replacement")

    local worn, other = stack("default:pick_steel", 1, "kept", 175), stack("default:pick_steel", 1, "kept", 176)
    set({worn, other})
    batch = plan("max", pick)
    assert(batch.crafts == 1)
    expect(batch.after.craft[1], worn)
    set({stack(a, 3, "left"), stack(a, 2, "right")})
    batch = plan("max", any)
    assert(batch.crafts == 3)
    expect(batch.after.craft[1], stack(a, 3, "left"))
    set({stack(a, 3, "left"), stack(a, 2, "left")})
    assert(plan("max", any).crafts == 5)
    main = full()
    main[2] = stack(a, 90, "right")
    set(main, {stack(a, 3, "left"), worn})
    local unchanged = plan("clear")
    assert(not unchanged.returns.fits and unchanged.returns.moved[1] == 0 and unchanged.returns.moved[2] == 0)
    expect(unchanged.after.craft[2], worn)
    pass("wear and metadata preserved, exact merges only, nonstacking tools stay limited to one")

    -- A better group choice must free a main slot for a displaced grid stack.
    main = full()
    main[1], main[2] = a .. " 3", c .. " 4"
    set(main, {b})
    batch = plan("max", any, any)
    assert(batch.crafts == 4)
    expect(batch.after.craft[1], c .. " 4")
    expect(batch.after.main[2], b)
    main = full()
    main[1], main[2], main[3] = a .. " 13", b .. " 8", c .. " 4"
    set(main, {stack(b, 1, "unique")})
    batch = plan("max", mixed, mixed)
    assert(batch.crafts == 4) -- Six by ingredients alone, but four frees a slot for the old stack.
    expect(batch.after.main[3], stack(b, 1, "unique"))
    set(full(), {[2] = gear, [4] = rod .. " 4"})
    assert(plan("max", wrench, wrench).reason == "return_space")
    assert(plan("place", wrench, wrench).ok)
    pass("full main, group substitution, reduced Max for surplus return and blocked surplus")

    inv:set_size("armor", 1)
    inv:set_stack("armor", 1, gear .. " 5")
    inv:set_size("inv07_virtual", 1)
    inv:set_stack("inv07_virtual", 1, gear .. " 5")
    if offhand then
        assert(inv:get_size(slot) == 1)
        inv:set_stack(slot, 1, gear .. " 3")
    end
    set({rod .. " 3"})
    assert(plan("max", wrench, wrench).missing[2])
    set(full(), {[2] = gear})
    assert(inv:room_for_item("main", gear) == offhand)
    clear = plan("clear", nil, wrench)
    assert(not clear.returns.fits and clear.returns.moved[2] == 0)
    assert(plan("select", wrench, mixed).reason == "return_space")
    if offhand then
        assert(inv:add_item("main", gear):is_empty())
        expect(inv:get_stack(slot, 1), gear .. " 4")
    end
    pass("armor, virtual and offhand excluded, wrapped room_for_item reports " .. tostring(offhand))
    batch = wrench_case()
    pass(calls .. " plans, no live inventory or selection changes")
    return batch.crafts
end

core.register_on_player_inventory_action(function() error("Unexpected native move") end)
core.register_on_craft(function() error("Unexpected output") end)
core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity = 0})
    core.log("action", "INV07 ready " .. p:get_player_name())
end)
core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" or not fields.key_up then return end
    core.log("action", "INV07 sample " .. core.write_json({
        user = p:get_player_name(), offhand = offhand, crafts = verify(p),
    }))
end)
