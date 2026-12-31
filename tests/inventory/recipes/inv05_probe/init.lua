assert(core.settings:get_bool("inv05_disposable_world"), "Use recipes/run.sh")
assert(not core.get_modpath("unified_inventory"))
local S = core.get_translator("inv05_probe")
local r, index = luantorio.recipes, luantorio_inventory.recipes
local raw, other, partial = "inv05_probe:raw", "inv05_probe:other", "inv05_probe:partial"
local target, alias, cooked = "inv05_probe:target", "inv05_probe:alias", "inv05_probe:cooked"
local selector = "group:inv05_a,inv05_b"
for _, name in ipairs({raw, other, partial, target, cooked}) do
    local groups = {not_in_creative_inventory = 1}
    if name == raw or name == other or name == partial then groups.inv05_a = 1 end
    if name == raw or name == other then groups.inv05_b = 2 end
    core.register_craftitem(name, {description = S("Recipe test"), groups = groups, inventory_image = "blank.png"})
end
core.register_alias(alias, target)
core.register_craft({output = alias .. " 2", recipe = {{"", raw, ""}, {raw, raw, ""}, {"", selector, ""}},
    replacements = {{raw, other}}})
core.register_craft({output = target .. " 2", recipe = {{raw, other}}})
core.register_craft({type = "cooking", output = cooked .. " 3", recipe = partial, cooktime = 4.5})
r.register_fermenting({
    id = "inv05_liquid", label = S("Recipe test"), input = raw, input_count = 3, energy = 320,
    fluid_input = {fluid_id = "water", amount = 4}, fluid_output = {fluid_id = "ethanol", amount = 2},
})

local function same(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function snapshot()
    local data = {native = {}, crushers = {}, saws = {}, containers = {}}
    for _, family in ipairs({"constructing", "forging", "sieving", "coking", "fermenting",
            "assembling", "alloying", "refractory", "smelting", "crushing", "sawing"}) do
        data[family] = table.copy(r[family])
    end
    for name in pairs(core.registered_items) do
        if name ~= "" then
            data.native[name] = core.get_all_craft_recipes(name)
            data.crushers[name] = r.get_crushing(name)
            data.saws[name] = r.get_sawing_by_input(name)
            data.containers[name] = luantorio.fluid_containers.inspect(ItemStack(name))
        end
    end
    return data
end

local baseline
core.register_on_mods_loaded(function()
    assert(not index.ready())
    core.register_craft({type = "shapeless", recipe = {selector, raw, raw}, output = target .. " 2"})
    baseline = snapshot()
end)

local function pass(message) core.log("action", "INV05 PASS " .. message) end

local function once(list, id)
    local n = 0
    for _, value in ipairs(list) do if value == id then n = n + 1 end end
    assert(n == 1, id .. " has " .. n .. " links")
end

local function fixtures()
    local choices = index.acquisitions(target)
    assert(#choices == 3 and #index.uses(raw) == 4 and #index.uses(other) == 3)
    assert(#index.acquisitions(raw) == 0 and #index.uses(target) == 0 and not index.get("missing"))
    assert(same(index.members(selector), {other, raw}))
    local widths = {}
    for _, id in ipairs(choices) do
        once(index.uses(raw), id)
        once(index.uses(other), id)
        local row = index.get(id)
        assert(row.family == "manual" and row.outputs[1].count == 2 and not widths[row.width])
        widths[row.width] = row
    end
    local shaped = widths[3]
    assert(same(shaped.replacements, {{raw, other}}))
    assert(#shaped.inputs == 4 and shaped.inputs[4].name == selector)
    for i, slot in ipairs({2, 4, 5, 8}) do assert(shaped.inputs[i].slot == slot) end
    assert(#widths[2].inputs == 2 and widths[2].inputs[2].name == other)
    assert(#widths[0].inputs == 3 and widths[0].inputs[1].name == selector)
    choices[1], shaped.inputs[1].name = "invalid", "invalid"
    assert(index.acquisitions(target)[1] ~= "invalid" and index.get(shaped.id).inputs[1].name == raw)
    pass("three alternatives, sparse slots, late shapeless, group intersection, alias, replacement, empty paths, copies")

    -- Both 5.18.1 craft APIs expose whole seconds for this fractional registration.
    assert(baseline.native[cooked][1].time == 4 and r.get_smelting(partial).energy == 160)
    assert(#index.uses(partial) == 2 and #index.acquisitions(cooked) == 2)
    for _, id in ipairs(index.uses(partial)) do
        local row = index.get(id)
        once(index.acquisitions(cooked), id)
        assert(row.outputs[1].count == 3)
        if row.family == "cooking" then
            assert(row.machine == "default:furnace" and row.time == 4)
        else
            assert(row.family == "smelting" and row.energy == 160)
        end
    end
    pass("furnace API 4 s from 4.5 s registration, Electric Smelter fallback 160 FE, output count 3")
end

local function check_container(row)
    local fill = row.family == "filling"
    local def = assert(luantorio.fluid_containers.get(row.source_id))
    local mode = fill and "fill" or "drain"
    local stack = ItemStack("default:stick")
    local meta = stack:get_meta()
    meta:set_string("fluid_filler_mode", mode)
    meta:set_string("fluid_tank_main_type", def.fluid)
    local actual = luantorio.machines.nodes[row.machine].recipe(row.inputs[1].name, meta)
    assert(actual and actual.output == row.outputs[1].stack and actual.energy == row.energy)
    assert(actual.signature == core.write_json({mode, def.id, def.empty, def.filled, def.fluid, def.capacity, 10}))
    local fluid = fill and row.fluid_input or row.fluid_output
    assert(fluid.fluid_id == actual.fluid and fluid.amount == def.capacity and row.energy == 10 * def.capacity)
    assert(actual.amount == (fill and -fluid.amount or fluid.amount))
    if def.drain_only then assert(not fill and not luantorio.fluid_filler.get_container_recipe(def.id, "fill")) end
end

local function check_choices(row, combinations)
    local actual = luantorio.recipes["get_" .. row.family](row.source_id)
    assert(actual.energy == row.energy and actual.output == row.outputs[1].stack)
    assert(#row.inputs == (actual.input_b and 2 or 1))
    local key = row.family .. "/" .. row.source_id
    for i, item in ipairs(row.inputs) do
        local spec = i == 1 and actual.input_a or actual.input_b
        once(spec.items, item.name)
        assert(item.slot == i and item.count == spec.count)
        key = key .. "/" .. item.name
    end
    assert(not combinations[key], key)
    combinations[key] = true
end

local function verify()
    assert(index.ready() and same(baseline, snapshot()))
    fixtures()
    local ids, counts, seen, combinations = index.ids(), {}, {}, {}
    local tree, casing, liquid = false, false, false
    for _, id in ipairs(ids) do
        local row = assert(index.get(id))
        local family = row.family
        assert(id == row.id and not seen[id])
        seen[id] = true
        counts[family] = (counts[family] or 0) + 1
        if family == "digging" then
            assert(core.registered_nodes[row.inputs[1].name].drop and #row.outputs == 1)
        elseif family ~= "manual" then
            assert(core.registered_nodes[row.machine], row.machine)
        end
        for _, item in ipairs(row.inputs) do
            if item.name:sub(1, 6) == "group:" then
                for _, member in ipairs(index.members(item.name)) do once(index.uses(member), id) end
            else
                once(index.uses(item.name), id)
            end
        end
        for _, item in ipairs(row.outputs) do once(index.acquisitions(item.name), id) end
        if row.fluid_input then once(index.fluid_uses(row.fluid_input.fluid_id), id) end
        if row.fluid_output then once(index.fluid_acquisitions(row.fluid_output.fluid_id), id) end
        local first = row.inputs[1]
        if family == "sawing" then
            local actual = assert(baseline.saws[first.name])
            assert(row.energy == actual.energy and first.count == actual.input_count)
            for _, item in ipairs(row.outputs) do assert(item.stack == actual.outputs[item.role]) end
            if first.name == "default:tree" then
                assert(row.machine == "luantorio:sawmill_controller" and #row.outputs == 3 and row.energy == 180)
                assert(row.outputs[1].stack == "default:wood 6" and row.outputs[2].name == "luantorio:sawdust"
                    and row.outputs[3].name == "luantorio:bark")
                tree = true
            end
        elseif family == "constructing" and row.source_id == "luantorio_warfare:bullet_casing" then
            local actual = r.get_constructing(row.source_id)
            assert(row.machine == "luantorio:constructor" and row.energy == actual.energy and row.energy == 120)
            assert(first.name == actual.input and first.count == actual.input_count and row.outputs[1].stack == actual.output)
            casing = true
        elseif family == "fermenting" and row.source_id == "inv05_liquid" then
            assert(#row.outputs == 0 and first.name == raw and first.count == 3 and row.energy == 320)
            assert(same(row.fluid_input, {fluid_id = "water", amount = 4}))
            assert(same(row.fluid_output, {fluid_id = "ethanol", amount = 2}))
            liquid = true
        elseif family == "filling" or family == "draining" then
            check_container(row)
        elseif family == "alloying" or family == "assembling" or family == "refractory" then
            check_choices(row, combinations)
        elseif family == "crushing" or family == "smelting" then
            local actual = family == "crushing" and assert(baseline.crushers[first.name]) or r.get_smelting(first.name)
            assert(actual.output == row.outputs[1].stack and actual.energy == row.energy)
            assert(first.count == (actual.input_count or 1))
        elseif family == "forging" or family == "coking" or family == "fermenting" or family == "sieving" then
            local actual = r["get_" .. family](row.source_id)
            assert(row.time == actual.time and row.energy == actual.energy and first.count == actual.input_count)
            assert(same(row.fluid_input, actual.fluid_input) and same(row.fluid_output, actual.fluid_output))
            if actual.byproduct then assert(row.outputs[#row.outputs].stack == actual.byproduct) end
        end
    end
    assert(tree and casing and liquid)
    pass("live sawmill outputs, Warfare casing, fluid-only fermentation, container directions and work signatures")
    local function size(t)
        local n = 0
        for _ in pairs(t) do n = n + 1 end
        return n
    end
    local expected = {crushing = size(baseline.crushers), sawing = size(baseline.saws),
        filling = 0, draining = 0, smelting = 0, cooking = 0, manual = 0}
    for _, def in pairs(baseline.containers) do
        if def.capacity <= 50 then
            expected.draining = expected.draining + 1
            if not def.drain_only then expected.filling = expected.filling + 1 end
        end
    end
    for _, family in ipairs({"constructing", "forging", "coking", "sieving", "fermenting"}) do
        expected[family] = #baseline[family]
    end
    for _, family in ipairs({"alloying", "assembling", "refractory"}) do
        expected[family] = 0
        for _, def in ipairs(baseline[family]) do
            expected[family] = expected[family] + #def.input_a.items * (def.input_b and #def.input_b.items or 1)
        end
    end
    for name in pairs(core.registered_items) do
        if name ~= "" and r.get_smelting(name) then expected.smelting = expected.smelting + 1 end
        for _, row in ipairs(baseline.native[name] or {}) do
            if row.method == "normal" then expected.manual = expected.manual + 1 end
            if row.method == "cooking" then expected.cooking = expected.cooking + 1 end
        end
    end
    local function drop(source, target, count, rarity)
        for _, id in ipairs(index.acquisitions(target)) do
            local row = index.get(id)
            if row.family == "digging" and row.inputs[1].name == source then
                assert(row.outputs[1].count == count and row.rarity == rarity and row.possible == (rarity ~= nil))
                return
            end
        end
        error("missing drop from " .. source)
    end
    drop("default:clay", "default:clay_lump", 4)
    drop("default:gravel", "default:flint", 1, 16)
    for name, def in pairs(core.registered_nodes) do
        if name:find(":stone_with_") and type(def.drop) == "string" and def.drop:find("_lump$") then
            drop(name, def.drop, 1)
        end
    end
    pass("ore lumps, four clay lumps and flint chance")
    local original = table.copy(counts)
    original.digging = nil
    assert(same(original, expected), dump(counts))
    pass(#ids .. " records and both directions, counts match sources " .. core.write_json(counts))
    local links = {table.concat(ids, ",")}
    local function record(name, incoming, outgoing)
        links[#links + 1] = name .. "=" .. table.concat(incoming, ",") .. "/" .. table.concat(outgoing, ",")
    end
    for name in pairs(core.registered_items) do
        record(name, index.acquisitions(name), index.uses(name))
    end
    for _, name in ipairs({"water", "creosote", "ethanol"}) do
        record(name, index.fluid_acquisitions(name), index.fluid_uses(name))
    end
    table.sort(links)
    pass("ordered recipe and item/fluid link digest " .. core.sha256(table.concat(links, "\n")))
    table.sort(ids)
    core.log("action", "INV05 digest " .. core.sha256(table.concat(ids, "\n")))
end

local verified
core.register_on_joinplayer(function(player)
    if not verified then verify() end
    verified = index.ids()
    core.log("action", "INV05 ready " .. player:get_player_name())
end)

core.register_on_player_receive_fields(function(player, formname, fields)
    if formname ~= "" or not fields.key_up then return end
    local c = sfinv.contexts[player:get_player_name()]
    assert(same(baseline, snapshot()) and same(index.ids(), verified))
    core.log("action", "INV05 sample " .. core.write_json({
        user = player:get_player_name(), view = c.page, page = c.luantorio_inventory_catalog.page, total = #verified,
    }))
end)
