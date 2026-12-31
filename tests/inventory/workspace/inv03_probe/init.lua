assert(core.settings:get_bool("inv03_disposable_world"), "Use workspace/run.sh")

-- Exercise a replacement in the normal grid, independent of furnace recipes.
core.register_craft({
    output = "default:clay",
    recipe = {{"bucket:bucket_water", "default:sand"}},
    replacements = {{"bucket:bucket_water", "bucket:bucket_empty"}},
})

core.register_on_newplayer(function(p)
    if p:get_player_name() == "InvRU" then
        local privs = core.get_player_privs("InvRU")
        privs.creative = true
        core.set_player_privs("InvRU", privs)
    end
end)

local sessions = {}
core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity = 0})
    local nav = sfinv.get_or_create_context(p).nav
    assert((table.indexof(nav, "creative:all") > 0) == (p:get_player_name() == "InvRU"))
    local inv = p:get_inventory()
    assert(inv:get_size("main") == 32 and inv:get_size("craft") == 9)
    inv:set_list("main", {
        "default:pick_steel", "default:axe_steel", "default:shovel_steel", "default:torch 20",
        "default:cobble 36", "default:wood 12", "bucket:bucket_water", "default:apple 6",
        "default:steel_ingot 18", "default:copper_ingot 32", "default:gold_ingot 9", "luantorio:iron_gear 4",
        "luantorio:copper_wire 24", "luantorio:induction_coil 3", "luantorio:iron_rod 10", "luantorio:brass_tube 6",
        "default:coal_lump 14", "default:diamond 3", "default:mese_crystal 5", "default:sand",
    })
    inv:set_list("craft", {
        "default:diamond", "default:diamond", "default:diamond",
        "", "default:stick", "", "", "default:stick", "",
    })
    sessions[p] = {moves = 0, crafts = 0, discarded = 0, vetoes = 0}
    core.log("action", "INV03 ready " .. p:get_player_name())
end)

core.register_allow_player_inventory_action(function(p, action, inv, info)
    if action == "take" and info.stack:get_name() == "default:pick_steel" then
        sessions[p].vetoes = sessions[p].vetoes + 1
        return 0
    end
end)

core.register_on_player_inventory_action(function(p, action, inv, info)
    local state = sessions[p]
    if action == "take" then
        state.discarded = state.discarded + info.stack:get_count()
        core.log("action", "INV03 discarded " .. info.stack:to_string() .. " from " .. info.listname)
        return
    end
    assert(action == "move")
    state.moves = state.moves + 1
end)

core.register_on_craft(function(stack, p)
    local state = sessions[p]
    state.crafts = state.crafts + 1
    core.log("action", "INV03 craft " .. stack:to_string())
end)

core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" or not fields.key_up then return end
    local state = sessions[p]
    local form = p:get_inventory_formspec()
    local shown = form:find("list[detached:luantorio_inventory_trash;main;9.05,3.75;1,1;]", 1, true)
    assert((shown ~= nil) == (sfinv.get_page(p) == "sfinv:crafting"))
    assert(not form:find("listring[detached:luantorio_inventory_trash", 1, true))
    local trash = core.get_inventory({type = "detached", name = "luantorio_inventory_trash"})
    assert(trash:get_size("main") == 1 and trash:is_empty("main"))
    if sfinv.get_page(p) == "luantorio_inventory:mods" then
        assert(not form:find("luantorio_inventory_mod_", 1, true))
        assert(not form:find("list[", 1, true))
        core.log("action", "INV03 empty Settings directory " .. p:get_player_name())
    end
    local inv = p:get_inventory()
    local lists = {}
    for _, name in ipairs({"main", "craft", "craftpreview", "craftresult"}) do
        local items = {}
        for i, stack in ipairs(inv:get_list(name)) do
            if not stack:is_empty() then items[tostring(i)] = stack:to_string() end
        end
        if next(items) then lists[name] = items end
    end
    core.log("action", "INV03 sample " .. core.write_json({
        user = p:get_player_name(), view = sfinv.get_page(p),
        wield = p:get_wield_index(), item = p:get_wielded_item():to_string(),
        lists = lists, moves = state.moves, crafts = state.crafts,
        discarded = state.discarded, vetoes = state.vetoes,
    }))
end)
core.register_on_leaveplayer(function(p) sessions[p] = nil end)
