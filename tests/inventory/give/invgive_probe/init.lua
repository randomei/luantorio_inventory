assert(core.settings:get_bool("invgive_disposable_world"), "Use give/run.sh")
local hand = "luantorio_offhand"
local phase, original, grid, stale = 0
local function log(s) core.log("action", "INVGIVE " .. s) end

core.register_craftitem("invgive_probe:baked", {
    description = "Baked sample", inventory_image = "default_glass.png", stack_max = 17,
})
core.register_craft({type = "cooking", output = "invgive_probe:baked", recipe = "default:stick"})

core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity = 0})
    p:get_inventory():set_list("main", {"default:coal_lump", "default:stick"})
    log("ready " .. p:get_player_name())
end)

local function reject(p, fields)
    local before = p:get_inventory_formspec()
    for _, handler in ipairs(core.registered_on_player_receive_fields) do
        if handler(p, "", fields) then
            assert(before == p:get_inventory_formspec())
            return
        end
    end
    error("Unconsumed invalid action")
end

core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    local name, inv = p:get_player_name(), p:get_inventory()
    local c = sfinv.contexts[name]
    local form = p:get_inventory_formspec()
    local marker = assert(form:match("luantorio_inventory_view_%d+"))
    local privs = core.get_player_privs(name)
    if fields.key_down then
        phase = phase + 1
        privs.give = (phase == 1 or phase >= 4) or nil
        privs.creative = phase >= 3 or nil
        core.set_player_privs(name, privs)
        if phase == 1 then
            original, grid = assert(c.luantorio_inventory_working), inv:get_list("craft")
            assert(original.mode == "ordinary" and inv:is_empty("main"))
            local pick = assert(form:match("luantorio_inventory_catalog_pick_%d+"))
            stale = {[marker]="1", [pick]="true"}
            reject(p, {[marker]="1", luantorio_inventory_catalog_pick_999999="true"})
            reject(p, {[marker]="1", [pick]="true", luantorio_inventory_tab_2="true"})
            assert(inv:is_empty("main"))
        elseif phase == 4 then
            local full = {"default:torch 98"}
            for i = 2, 32 do full[i] = "default:stone 99" end
            inv:set_list("main", full)
        elseif phase == 5 then
            inv:set_list("main", {})
            inv:set_stack(hand, 1, "default:torch 11")
        end
        return true
    end
    if not fields.key_up then return end
    if original then
        assert(original == c.luantorio_inventory_working)
        for i, stack in ipairs(grid) do assert(inv:get_stack("craft", i):equals(stack)) end
        assert(inv:get_stack("craftpreview", 1):to_string() == "default:torch 4")
    end
    if stale and not stale[marker] then
        reject(p, stale)
        stale = nil
        log("PASS stale, unknown and mixed actions rejected")
    end
    local totals, items = {}, {}
    for _, stack in ipairs(inv:get_list("main")) do
        if not stack:is_empty() then
            local id = stack:get_name()
            totals[id] = (totals[id] or 0) + stack:get_count()
        end
    end
    for id in form:gmatch("item_image_button%[[^;]+;[^;]+;([^;]+);luantorio_inventory_catalog_pick_%d+;") do
        items[#items + 1] = id
    end
    local book = c.luantorio_inventory_book
    log("sample " .. core.write_json({user=name, phase=phase, tab=c.page, marker=marker,
        give=privs.give or false, creative=privs.creative or false, items=items, totals=totals,
        book=book and book.current.name or false, hand=inv:get_stack(hand, 1):to_string(),
        notice=c.luantorio_inventory_notice ~= nil, selected=c.luantorio_inventory_catalog.selected}))
    return true
end)
