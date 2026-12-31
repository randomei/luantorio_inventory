assert(core.settings:get_bool("invinfo_disposable_world"))
local inv = luantorio_inventory
local function log(s) core.log("action", "INVINFO " .. s) end
local function english(s) return core.get_translated_string("en", s) end
local iron = "default:stone_with_iron"
local S = core.get_translator("invinfo_probe")
local def = {id="invinfo_probe:example", title=S("Example"), rows={{label=S("Source"), item="default:stone"}}}
inv.register_info_page("default:mese", def)
assert(not pcall(inv.register_info_page, iron, def))
def.rows[1].item = "missing:item"
assert(not pcall(inv.register_info_page, iron, {id="bad", title="bad", rows={{item=iron, text="bad"}}}))
inv.register_ore_info("default:torch")
core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity=0})
    p:set_pos({x=0,y=120,z=0})
    local mg = core.get_mapgen_setting("mg_name")
    local enabled = mg ~= "singlenode" and not core.settings:get_bool("invinfo_noores")
    assert(inv.recipes.ready() and not pcall(inv.register_ore_info, iron))
    assert(#inv.get_info_pages("default:torch") == 0)
    local expected = {coal="wood", iron="stone", copper="stone", tin="stone",
        gold="stone", mese="bronze", diamond="bronze", lead="stone", zinc="stone",
        silver="stone", saltpeter="stone", sulfur="stone", molybdenite="stone",
        cobaltite="stone", wolframite="bronze"}
    local count = 0
    local function verify(name, material)
        local page = inv.get_info_pages(name)[1]
        if not enabled then assert(not page or page.id == def.id, name) return end
        assert(page and page.id == name, name)
        local rows = page.rows
        assert(rows[1].item == "default:stone", name)
        assert(rows[2].tooltip, name)
        assert(rows[3].item == "default:pick_" .. material, name .. " " .. dump(rows[3]))
        assert(rows[4].item == (core.registered_nodes[name].drop or name), name)
        if name == iron then
            local depth = english(rows[2].text)
            log(mg .. " iron " .. depth .. " / " .. english(page.note))
            assert(depth == (mg == "v6" and "0 to -31000" or "-128 to -31000"), depth)
            local tip = english(rows[2].tooltip)
            assert(tip:find(mg == "v6" and "Y 0 to -31000" or "Y -128 to -255", 1, true), tip)
            assert(tip:find("Y 1025 to 31000", 1, true))
            assert(english(page.note):find("1025"))
        end
        rows[1].item = "changed"
        assert(inv.get_info_pages(name)[1].rows[1].item == "default:stone")
        count = count + 1
    end
    for mineral, tool in pairs(expected) do
        if core.registered_nodes["default:stone_with_" .. mineral] then
            verify("default:stone_with_" .. mineral, tool)
        elseif core.get_modpath("luantorio") then
            verify("luantorio:stone_with_" .. mineral, tool)
        end
    end
    verify("default:mese", "bronze")
    local pages = inv.get_info_pages("default:mese")
    assert(pages[#pages].rows[1].item == "default:stone")
    assert(count == (enabled and (core.get_modpath("luantorio") and 16 or 8) or 0))
    log("PASS " .. mg .. " checked " .. count .. " deposits, copied provider and validation")
    log("ready " .. p:get_player_name())
end)
core.register_on_player_receive_fields(function(p, form, fields)
    if form ~= "" or not fields.key_up then return end
    local c = sfinv.contexts[p:get_player_name()]
    local state, cat = c.luantorio_inventory_book, c.luantorio_inventory_catalog
    local current = state and state.current or {}
    local shown = {}
    for i=1,math.min(42,#cat.items) do shown[i] = cat.items[i].name end
    assert(p:get_inventory():is_empty("craft"))
    if current.info then
        assert(not current.recipe and not c.luantorio_inventory_preparation)
        assert(not p:get_inventory_formspec():find("luantorio_inventory_prepare_",1,true))
    end
    log("sample " .. core.write_json({user=p:get_player_name(), shown=shown, name=current.name,
        info=current.info, family=current.recipe and inv.recipes.get(current.recipe).family}))
    return true
end)
