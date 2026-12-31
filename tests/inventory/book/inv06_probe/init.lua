assert(core.settings:get_bool("inv06_disposable_world"), "Use book/run.sh")
local S = core.get_translator("inv06_probe")
local raw, gear = "inv06_probe:plate", "inv06_probe:gear"
core.register_craftitem(raw, {description = S("Tempered Plate"), inventory_image = "luantorio_iron_plate.png"})
core.register_craftitem(gear, {description = S("Drive Gear"), inventory_image = "luantorio_steel_gear.png"})
core.register_craft({output = gear .. " 2", recipe = {{"", raw, ""}, {raw, "default:steel_ingot", raw}, {"", raw, ""}}})
luantorio.recipes.register_constructing({
    id = gear, label = S("Drive Gear"), input = raw, input_count = 3, output = gear .. " 4", energy = 240,
})
luantorio.recipes.register_fermenting({
    id = "inv06_liquid", label = S("Tempered Plate"), input = raw, input_count = 2, energy = 320,
    fluid_input = {fluid_id = "water", amount = 4}, fluid_output = {fluid_id = "ethanol", amount = 2},
})

local index = luantorio_inventory.recipes
local baseline, selections = {}, {}
local function stacks(p)
    local contents = {}
    for _, list in ipairs({"craft", "main", "craftpreview", "craftresult"}) do
        for i, stack in ipairs(p:get_inventory():get_list(list)) do
            if not stack:is_empty() then contents[list .. i] = stack:to_string() end
        end
    end
    return core.write_json(contents)
end

-- Exercise every live acquisition diagram through the registered page
-- renderer with a scratch context. Only the client scenes are visual checks.
local checked
local function sweep(p)
    local ids, count = index.ids(), {}
    local page = sfinv.pages["luantorio_inventory:crafting"]
    local ctx = {}
    for _, id in ipairs(ids) do
        local row = index.get(id)
        local solid = row.outputs[1]
        local current = {name = solid and solid.name or row.fluid_output.fluid_id,
            recipe = id, page = 1, fluid = not solid or nil}
        ctx.luantorio_inventory_book = {current = current, back = {}, forward = {}}
        local form = page:get(p, ctx)
        local actions = ctx.luantorio_inventory_book_actions
        assert(not form:find("list[", 1, true) and actions.luantorio_inventory_book_uses.name == current.name)
        if row.machine then assert(actions.luantorio_inventory_book_machine.name == row.machine) end
        for i, stack in ipairs(row.outputs) do
            assert(actions["luantorio_inventory_book_output_" .. i].name == stack.name)
        end
        if row.fluid_output then
            local output = actions["luantorio_inventory_book_output_" .. (#row.outputs + 1)]
            assert(output.fluid and output.name == row.fluid_output.fluid_id)
        end
        count[row.family] = (count[row.family] or 0) + 1
    end
    core.log("action", "INV06 rendered " .. #ids .. " recipes " .. core.write_json(count))
    checked = true
end

core.register_on_joinplayer(function(p)
    if not checked then sweep(p) end
    local name = p:get_player_name()
    baseline[name] = nil
    p:set_physics_override({gravity = 0})
    local inv = p:get_inventory()
    inv:set_list("craft", {})
    inv:set_list("main", {"default:pick_steel", "default:wood 12", "default:apple 6", "default:steel_ingot 18"})
    local ctx = sfinv.contexts[name]
    assert(not ctx.luantorio_inventory_book)
    inv:set_stack("main", 5, "default:coal_lump")
    inv:set_stack("main", 6, "default:stick")
    local commit = assert(luantorio_inventory.stage(p, "select", index.acquisitions("default:torch")[1]))
    assert(commit())
    selections[name] = assert(ctx.luantorio_inventory_working)
    sfinv.set_player_inventory_formspec(p)
    core.log("action", "INV06 ready " .. name)
end)

core.register_on_player_inventory_action(function(p)
    assert(not baseline[p:get_player_name()], "Unexpected inventory action while browsing")
end)
core.register_on_craft(function() error("Unexpected craft") end)

local function reject(p, fields)
    local form = p:get_inventory_formspec()
    for _, handler in ipairs(core.registered_on_player_receive_fields) do
        if handler(p, "", fields) then
            assert(form == p:get_inventory_formspec())
            return
        end
    end
    error("Unconsumed navigation injection")
end

local stale
core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    local name, snapshot = p:get_player_name(), stacks(p)
    local c = sfinv.contexts[name]
    if not baseline[name] then
        assert(core.parse_json(snapshot).craftpreview1 == "default:torch 4", snapshot)
        baseline[name] = {contents = snapshot, wield = p:get_wield_index()}
        core.log("action", "INV06 baseline " .. snapshot)
    end
    assert(snapshot == baseline[name].contents and p:get_wield_index() == baseline[name].wield)
    local selection = c.luantorio_inventory_working
    assert(selection == selections[name] and selection.mode == "ordinary")
    assert(selection.recipe == index.acquisitions("default:torch")[1])
    if not fields.key_up then return end
    local catalog, state = c.luantorio_inventory_catalog, c.luantorio_inventory_book
    local current = state and state.current
    local shown, uses, alternatives = {}, {}, {}
    local first = (catalog.page - 1) * 42
    for i = first + 1, math.min(first + 42, #catalog.items) do shown[#shown+1] = catalog.items[i].name end
    local form = p:get_inventory_formspec()
    if c.page == "luantorio_inventory:crafting" then
        for _, pattern in ipairs({"list[", "listring[", "model[", "luantorio_inventory_helmet", "Quick access"}) do
            assert(not form:find(pattern, 1, true), pattern)
        end
        if current then
            if current.name == raw then
                assert(form:find("tooltip[2.81,0.97;4.51,0.92;Tempered Plate\ninv06_probe:plate]", 1, true))
            elseif current.fluid then
                assert(not form:find("tooltip[2.81,0.97;", 1, true))
            end
            local ids = current.fluid and index.fluid_uses(current.name) or index.uses(current.name)
            alternatives = current.fluid and index.fluid_acquisitions(current.name) or index.acquisitions(current.name)
            assert((#alternatives == 0 and not current.recipe) or table.indexof(alternatives,current.recipe) > 0)
            for i, id in ipairs(ids) do
                local recipe = index.get(id)
                uses[i] = {id = id, family = recipe.family}
            end
            local marker = assert(form:match("luantorio_inventory_view_%d+"))
            if current.name == "default:wood" and current.page == 1 then
                stale = marker
            elseif current.name == "default:wood" and current.page == 2 and stale then
                local key = "luantorio_inventory_book_usage_1"
                reject(p, {[stale] = "1", [key] = "true"})
                reject(p, {[marker] = "1", [key] = "true", luantorio_inventory_book_back = "true"})
                reject(p, {[marker] = "1", [key] = "true", luantorio_inventory_catalog_clear = "true"})
                reject(p, {[marker] = "1", [key] = "true", luantorio_inventory_tab_1 = "true"})
                reject(p, {[marker] = "1", luantorio_inventory_book_usage_999 = "true"})
                assert(c.luantorio_inventory_book.current == current)
                stale = nil
                core.log("action", "INV06 stale, mixed and off-page book actions rejected")
            end
            local offset = (current.page - 1) * 18
            for i = 1, math.min(18, #ids - offset) do
                local key = "luantorio_inventory_book_usage_" .. i
                assert(c.luantorio_inventory_book_actions[key].recipe == ids[offset + i])
                assert(form:find("hypertip[" .. key .. ";", 1, true))
            end
        end
    end
    core.log("action", "INV06 sample " .. core.write_json({
        user = name, view = c.page, shown = shown, current = current or false,
        uses = uses, alternatives = alternatives, query = catalog.query, selected = catalog.selected,
        back = state and #state.back or 0, forward = state and #state.forward or 0,
        family = current and current.recipe and index.get(current.recipe).family,
    }))
end)
