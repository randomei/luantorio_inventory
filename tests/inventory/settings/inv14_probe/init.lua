assert(core.settings:get_bool("inv14_disposable_world"), "Use settings/run.sh")
local page, key = "luantorio:character", "luantorio_character_mtg:first_person_body"
local mtg = rawget(_G, "luantorio_character_mtg")
local enabled = mtg and core.get_modpath("luantorio_character_luantorio") ~= nil or false
local custom = core.get_modpath("luantorio_inventory") ~= nil
local hand = "luantorio_offhand:settings"
local function log(s) core.log("action", "INV14 " .. s) end

core.register_on_joinplayer(function(p)
    local name = p:get_player_name()
    p:set_physics_override({gravity = 0})
    p:set_look_vertical(math.rad(72))
    local inv = p:get_inventory()
    inv:set_list("main", {"", "default:torch 9"})
    inv:set_list("craft", {"default:coal_lump", "", "", "default:stick"})
    assert((sfinv.pages[page] ~= nil) == enabled)
    if mtg then
        local before = p:get_meta():get_string(key)
        assert(not mtg.set_first_person_body(p, "true") and p:get_meta():get_string(key) == before)
    end
    log("ready " .. name)
end)

core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    local name = p:get_player_name()
    local c, form = sfinv.contexts[name], p:get_inventory_formspec()
    if fields.key_down and c.page == hand then
        for i, id in ipairs({"sneak_aux", "sneak_zoom", "aux_zoom", "zoom", "aux", "disabled"}) do
            local marker = assert(p:get_inventory_formspec():match("luantorio_inventory_view_%d+"))
            local event = {[marker]="1", offhand_shortcut=tostring(i)}
            for _, callback in ipairs(core.registered_on_player_receive_fields) do
                if callback(p, "", event) then break end
            end
            local saved = p:get_meta():get_string("luantorio_offhand:shortcut")
            assert(saved == id or (i == 1 and saved == ""), saved)
            assert(p:get_inventory_formspec():find(";" .. i .. ";true]", 1, true))
        end
        log("PASS six Offhand choices")
        return true
    end
    if fields.key_down and c.page == page then
        local old = c.luantorio_body_field
        sfinv.get_formspec(p, c)
        assert(old == c.luantorio_body_field)
        local before = mtg.get_first_person_body(p)
        local def = sfinv.pages[page]
        def:on_player_receive_fields(p, c, {[old]="invalid"})
        def:on_player_receive_fields(p, c, {[old]=tostring(not before), quit="true"})
        assert(mtg.get_first_person_body(p) == before)
        local param = before and "off" or "on"
        assert(core.registered_chatcommands.mtgbodyfp.func(name, param))
        assert(old ~= c.luantorio_body_field)
        def:on_player_receive_fields(p, c, {[old]=tostring(before)})
        assert(mtg.get_first_person_body(p) == not before)
        log("PASS /mtgbodyfp " .. param .. " and invalid, mixed and stale fields")
        return true
    end
    if not fields.key_up then return end
    local inv = p:get_inventory()
    assert(inv:get_stack("main", 2):to_string() == "default:torch 9")
    assert(inv:get_stack("craft", 1):get_name() == "default:coal_lump")
    assert(inv:get_stack("craft", 4):get_name() == "default:stick")
    assert(inv:get_stack("craftpreview", 1):to_string() == "default:torch 4")
    local data = {user=name, tab=c.page, saved=p:get_meta():get_string(key), enabled=enabled}
    if custom then
        assert(form:find("luantorio_inventory_tab_3", 1, true) and not form:find("luantorio_inventory_tab_4", 1, true))
        assert(form:find("luantorio_inventory_catalog_query", 1, true))
        data.query = c.luantorio_inventory_catalog.query
        data.shortcut = p:get_meta():get_string("luantorio_offhand:shortcut")
        if c.page == "luantorio_inventory:mods" then
            for y, i in form:gmatch("container%[0,(%d+)%].-;luantorio_inventory_mod_(%d+);") do
                if c.nav[tonumber(i)] == page then data.row = tonumber(y) end
                if c.nav[tonumber(i)] == hand then data.hand = tonumber(y) end
            end
            assert((data.row ~= nil) == enabled)
        end
        if c.page == hand and data.shortcut == "disabled" then
            assert(form:find(";6;true]", 1, true))
        end
    else
        assert(form:find("sfinv_nav_tabs", 1, true))
    end
    if enabled then
        data.visible = mtg.get_first_person_body(p)
        local state = luantorio_character.inspect(name)
        assert(state.state == "active" and state.first_person_body == data.visible, core.serialize(state))
        local count = 0
        for _, child in ipairs(p:get_children()) do
            local _, bone, _, _, visible = child:get_attach()
            if bone == "Body" or bone == "Leg_Left" or bone == "Leg_Right" then
                assert(visible == data.visible)
                count = count + 1
            end
        end
        assert(count == 3, count)
        if c.page == page then
            assert(not form:find("list[", 1, true))
            local value = assert(form:match(";" .. c.luantorio_body_field .. ";[^;]+;(%a+)%]"))
            assert(value == tostring(data.visible))
        end
    end
    log("sample " .. core.write_json(data))
    return true
end)
