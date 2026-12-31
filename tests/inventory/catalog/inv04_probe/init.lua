assert(core.settings:get_bool("inv04_disposable_world"), "Use catalog/run.sh")
local S = core.get_translator("inv04_probe")
local calls = 0
local extension = {
    title = S("Stairs and slabs"),
    icon = "inv04_probe_stairs.png",
    matches = function(name, def)
        calls = calls + 1
        return name:match("^stairs:") and def.type == "node"
    end,
}
luantorio_inventory.register_category("inv04_stairs", extension)
assert(not pcall(luantorio_inventory.register_category, "all", extension))
assert(not pcall(luantorio_inventory.register_category, "invalid", {}))

local seen, initial, first_page = {}, {}, {}
local function stacks(p)
    local lists = {}
    local inv = p:get_inventory()
    for _, list in ipairs({"main", "craft", "craftpreview", "craftresult"}) do
        for i, stack in ipairs(inv:get_list(list)) do
            if not stack:is_empty() then
                lists[#lists + 1] = list .. i .. "=" .. stack:to_string()
            end
        end
    end
    return table.concat(lists, " ")
end

core.register_on_joinplayer(function(p)
    local name = p:get_player_name()
    p:set_physics_override({gravity = 0})
    if not seen[name] then
        local inv = p:get_inventory()
        inv:set_list("main", {
            "default:pick_steel", "default:axe_steel", "default:shovel_steel", "default:torch 20",
            "default:cobble 36", "default:wood 12", "bucket:bucket_water", "default:apple 6",
            "default:steel_ingot 18", "default:copper_ingot 32", "default:gold_ingot 9", "luantorio:iron_gear 4",
            "luantorio:copper_wire 24", "luantorio:induction_coil 3", "luantorio:iron_rod 10", "luantorio:brass_tube 6",
        })
        inv:set_list("craft", {"", "default:coal_lump", "", "", "default:stick"})
        seen[name] = true
    end
    assert(not pcall(luantorio_inventory.register_category, "too_late", extension))
    core.log("action", "INV04 ready " .. name)
end)

core.register_on_player_inventory_action(function() error("Unexpected inventory action") end)
core.register_on_craft(function() error("Unexpected craft") end)

-- Replay a real previous action through the registered server callback chain.
local function reject(p, marker, key)
    local form = p:get_inventory_formspec()
    local c = sfinv.contexts[p:get_player_name()]
    local state, page = c.luantorio_inventory_catalog, c.page
    local fields = {[marker] = "1", [key] = "true"}
    for _, handler in ipairs(core.registered_on_player_receive_fields) do
        if handler(p, "", fields) then
            assert(p:get_inventory_formspec() == form and c.page == page)
            assert(c.luantorio_inventory_catalog == state)
            return
        end
    end
    error("Unconsumed replay")
end

-- The private X server sends US keycodes. Seed Cyrillic draft text in the
-- existing field only. The client must still submit it via Enter or Search.
local drafts = {"СЛИТОК", "Железный слиток"}
core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    if fields.key_down and p:get_player_name() == "CatalogRU" then
        local draft = assert(table.remove(drafts, 1))
        local form, changed = p:get_inventory_formspec():gsub(
            "(;luantorio_inventory_catalog_query;;)%]", "%1" .. core.formspec_escape(draft) .. "]")
        assert(changed == 1)
        p:set_inventory_formspec(form)
        core.log("action", "INV04 prefilled Cyrillic draft " .. draft)
        return true
    end
    if not fields.key_up then return end
    local name = p:get_player_name()
    local c = sfinv.contexts[name]
    local state = c.luantorio_inventory_catalog
    local form = p:get_inventory_formspec()
    local marker = assert(form:match("luantorio_inventory_view_%d+"))
    local shown, keys, unique = {}, {}, {}
    -- Recipe diagrams have their own item buttons, including repeated ingredients.
    for item, key in form:gmatch("item_image_button%[[^;]+;[^;]+;([^;]+);(luantorio_inventory_catalog_pick_%d+);%]") do
        assert(not unique[key] and not unique[item])
        unique[key], unique[item] = true, true
        shown[#shown + 1], keys[#keys + 1] = item, key
        assert(state.items[42 * (state.page - 1) + #shown].name == item)
    end
    assert(#shown == math.min(42, #state.items - 42 * (state.page - 1)))
    assert(state.page >= 1 and state.page <= state.pages)
    if state.category == 1 and state.query == "" then
        assert(#state.items == calls)
        for _, item in ipairs(state.items) do
            assert((core.registered_items[item.name].groups.not_in_creative_inventory or 0) == 0)
        end
    end
    if state.category == 1 and state.query == "" and first_page[name] then
        reject(p, first_page[name].marker, keys[1])
        first_page[name] = nil
        core.log("action", "INV04 rejected click from previous connection")
    end
    if state.category == 12 and state.query == "stair" then
        if state.page == 1 then
            first_page[name] = {marker = marker, key = keys[1], item = shown[1]}
        elseif state.page == 2 then
            local old = assert(first_page[name])
            assert(old.item ~= shown[1] and old.key ~= keys[1])
            reject(p, old.marker, old.key)
            reject(p, old.marker, keys[1])
            reject(p, marker, old.key)
            core.log("action", "INV04 rejected stale marker and off-page keys " .. old.item .. " / " .. shown[1])
        end
    end
    local contents = stacks(p)
    if not initial[name] then
        assert(contents:find("craftpreview1=default:torch 4", 1, true))
        initial[name] = contents
        core.log("action", "INV04 baseline " .. name .. " " .. contents)
    end
    assert(initial[name] == contents)
    core.log("action", "INV04 sample " .. core.write_json({
        user = name, view = c.page, category = state.category, query = state.query, page = state.page,
        pages = state.pages, selected = state.selected or "", count = #state.items,
        shown = shown, visible = #shown, calls = calls,
    }))
end)

-- Record the marker on incoming page requests before the publication guard.
core.register_on_mods_loaded(function()
    core.register_on_player_receive_fields(function(p, formname, fields)
        if formname ~= "" or not fields.luantorio_inventory_catalog_next then return end
        local marker = p:get_inventory_formspec():match("luantorio_inventory_view_%d+")
        core.log("action", "INV04 next " .. marker .. " current=" .. tostring(fields[marker] == "1"))
    end)
end)
