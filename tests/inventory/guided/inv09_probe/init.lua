assert(core.settings:get_bool("inv09_disposable_world"), "Use guided/run.sh")
local S = core.get_translator("inv09_probe")
local recipes = luantorio_inventory.recipes
local function item(id, title, image)
    local name = "inv09_probe:" .. id
    core.register_craftitem(name, {description = title, inventory_image = image})
    return name
end
local blank = item("blank", S("Probe Blank"), "luantorio_iron_plate.png")
local gear = item("gear", S("Probe Gear"), "luantorio_steel_gear.png")
local casing = item("casing", S("Probe Casing"), "luantorio_iron_plate.png")
local baked = item("baked", S("Probe Baked"), "default_brick.png")
local panel = item("panel", S("Probe Panel"), "luantorio_iron_plate.png")
local gold, stick = "default:gold_ingot", "default:stick"
core.register_craft({output = panel, recipe = {{blank, "group:stick", "group:stick"}}})
core.register_craft({output = panel, recipe = {{blank, blank}}})
core.register_craft({output = gear .. " 2", recipe = {{gold}}})
core.register_craft({output = gear .. " 2", recipe = {{gold, stick}}})
core.register_craft({type = "cooking", output = baked, recipe = blank})
for _, output in ipairs({gear, casing}) do
    luantorio.recipes.register_constructing({
        id = output, label = core.registered_items[output].description, input = blank,
        input_count = output == gear and 3 or 2, output = output, energy = 240,
    })
end

local moves, crafts, opens, phase, old_marker
local function log(event) core.log("action", "INV09 " .. event) end
core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity = 0})
    moves, crafts, opens, phase = 0, 0, 0, 0
    old_marker = nil
    p:get_inventory():set_list("main", {"default:coal_lump"})
    log("ready " .. p:get_player_name())
end)
core.register_on_player_inventory_action(function() moves = moves + 1 end)
core.register_on_craft(function() crafts = crafts + 1 end)
local page = sfinv.pages["luantorio_inventory:crafting"]
local enter = page.on_enter
page.on_enter = function(self, p, c)
    opens = opens + 1
    if enter then return enter(self, p, c) end
end

local function stacks(inv, list)
    local values = {}
    for i, stack in ipairs(inv:get_list(list)) do
        if not stack:is_empty() then values[tostring(i)] = stack:to_string() end
    end
    return next(values) and values or false
end

local function reject(p, fields)
    local form = p:get_inventory_formspec()
    for _, handler in ipairs(core.registered_on_player_receive_fields) do
        if handler(p, "", fields) then break end
    end
    assert(p:get_inventory_formspec() == form, "Rejected action changed the form")
end

core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    local inv = p:get_inventory()
    if fields.key_down then
        phase = phase + 1
        if phase == 1 then
            -- Supply sticks after selection so native placement can be exercised.
            inv:set_stack("main", 1, stick .. " 5")
            inv:set_stack("main", 2, gold .. " 2")
        elseif phase == 2 then
            local full = {}
            for i = 1, inv:get_size("main") do full[i] = "default:stone 99" end
            inv:set_list("main", full)
        elseif phase == 3 then
            inv:set_list("main", {stick .. " 5", gold .. " 2"})
        elseif phase == 4 then
            inv:set_list("main", {"default:tree", blank, stick})
        end
        return true
    end
    if not fields.key_up then return end
    local c = sfinv.contexts[p:get_player_name()]
    local state, guide = c.luantorio_inventory_working, c.luantorio_inventory_guide
    local catalog, book = c.luantorio_inventory_catalog, c.luantorio_inventory_book
    local shown, icons, ids = {}, {}, {}
    local form = p:get_inventory_formspec()
    for name in form:gmatch("item_image_button%[[^;]+;[^;]+;([^;]+);luantorio_inventory_catalog_pick_%d+;") do
        shown[#shown+1] = name
    end
    for i in form:gmatch("image_button%[[^;]+;[^;]+;[^;]+;luantorio_inventory_grid_book_(%d+);") do
        icons[#icons+1] = tonumber(i)
        assert(state.virtual[tonumber(i)])
    end
    local marker = assert(form:match("luantorio_inventory_view_%d+"))
    if old_marker == nil and icons[1] == 4 then
        old_marker = marker
        reject(p, {[marker] = "1", luantorio_inventory_grid_book_4 = "1", luantorio_inventory_clear = "1"})
    elseif old_marker and c.page == "sfinv:crafting" and guide.available then
        assert(not next(state.virtual) and marker ~= old_marker)
        reject(p, {[old_marker] = "1", luantorio_inventory_grid_book_4 = "1"})
        reject(p, {[marker] = "1", luantorio_inventory_grid_book_4 = "1"})
        old_marker = false
        log("PASS mixed, stale and absent book actions rejected")
    end
    for i, id in ipairs(recipes.acquisitions(gear)) do
        local row = recipes.get(id)
        ids[i] = {id = id, family = row.family, n = #row.inputs}
    end
    local grid = inv:get_list("craft")
    local native = core.get_craft_result({method = "normal", width = 3, items = grid})
    log("sample " .. core.write_json({
        user = p:get_player_name(), moves = moves, crafts = crafts, opens = opens, view = c.page,
        selected = state and state.recipe or false, mode = state and state.mode or false,
        current = book and book.current or false, notice = c.luantorio_inventory_notice ~= nil,
        shown = shown, icons = icons or {}, ids = ids, query = catalog.query,
        alternatives = catalog.selected and recipes.acquisitions(catalog.selected),
        grid = stacks(inv, "craft"), main = stacks(inv, "main"), result = stacks(inv, "craftresult"),
        raw = native.item:to_string(), preview = inv:get_stack("craftpreview", 1):to_string(),
        conflict = form:find("bg_conflict", 1, true) ~= nil, available = guide and guide.available or false,
        pink = form:find("bg_missing", 1, true) ~= nil,
    }))
    return true
end)
