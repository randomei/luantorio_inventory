assert(core.settings:get_bool("inv17_disposable_world"), "Use standalone/run.sh")
assert(not core.get_modpath("luantorio") and not rawget(_G, "luantorio"))
local inv = luantorio_inventory
local index, demo = inv.recipes, core.get_modpath("inv17_demo")
local name, fluid = "inv17_demo:sample", "inv17_demo:binder"
local function log(s) core.log("action", "INV17 " .. s) end

-- Exercise fatal reference errors in an isolated registry so the same
-- server can also test the valid registrations via the public interface.
local function invalid_references()
    for _, field in ipairs({"machine", "type", "input", "output", "fluid"}) do
        local test, build = dofile(core.get_modpath("luantorio_inventory") .. "/api_recipes.lua")
        test.register_recipe_provider("bad_provider", function(api)
            local bad = "inv17_probe:missing"
            api.register_craft_type("demo", {machine=field == "machine" and bad or "default:furnace"})
            api.register_craft({type=field == "type" and bad or "demo",
                inputs={field == "input" and bad or "default:stone"},
                outputs={field == "output" and bad or "default:dirt"},
                fluid_input=field == "fluid" and {fluid_id=bad, amount=1} or nil})
        end)
        local ok, err = pcall(build, function() error("published invalid row") end, function(_, spec)
            return {name=spec, count=1}
        end)
        assert(not ok and err:find("bad_provider", 1, true) and err:find("inv17_probe:missing", 1, true), err)
    end
    log("PASS invalid machine, craft type, input, output and fluid identify provider and missing reference")
end

-- Exercise combinations absent from the base game without changing the catalog.
local function check_drops()
    local digging = dofile(core.get_modpath("luantorio_inventory") .. "/digging.lua")
    local rows = {}
    local node = {
        description="Fixture", diggable=true, groups={},
        drop={max_items=1, items={
            {items={"default:coal_lump"}, tool_groups={"pickaxe"}},
            {items={"default:iron_lump"}, rarity=3},
            {items={"default:stone", "default:clay_lump 2"}},
            {items={"default:diamond"}},
        }},
    }
    digging("default:stone", node, function(row) rows[#rows + 1] = row end, function(_, spec)
        local stack = ItemStack(spec)
        return {name=stack:get_name(), count=stack:get_count()}
    end)
    assert(#rows == 3 and rows[1].possible and rows[1].requires_tool)
    assert(rows[2].possible and not rows[2].rarity)
    assert(rows[3].possible and rows[3].outputs[1].count == 2)
    log("PASS tool restrictions, competing rolls, fallback, self-drop and max_items cutoff")
end

local function check_demo(player)
    local ids = index.acquisitions(name)
    assert(#ids == 1)
    local id = ids[1]
    local row = index.get(id)
    assert(row.family == "inv17_demo:press" and row.energy_unit == "EU" and row.time == 6 and row.energy == 240)
    assert(row.inputs[1].name == "group:wood" and row.inputs[1].count == 2 and row.outputs[1].count == 2)
    assert(row.outputs[2].role == "byproduct" and table.indexof(index.acquisitions("default:stick"), id) > 0)
    assert(table.indexof(index.uses("default:wood"), id) > 0 and index.fluid_uses(fluid)[1] == id)
    assert(index.get_fluid(fluid).icon == "default_water.png")
    assert(index.fluid_acquisitions(fluid)[1] == index.uses(name)[1])
    local recipe = index.get(index.uses(name)[1])
    assert(recipe.family == "inv17_demo:wash" and #recipe.outputs == 0 and not recipe.machine)
    local plan = inv.plan(player:get_inventory(), {action="max", recipe=id})
    assert(not plan.ok)
    local context = {}
    local page = sfinv.pages["luantorio_inventory:crafting"]
    for _, key in ipairs({id, recipe.id}) do
        context.luantorio_inventory_book = {current={name=name, recipe=key, page=1}, back={}, forward={}}
        local form = page:get(player, context)
        assert(not form:find("luantorio_inventory_prepare_", 1, true))
        if key == id then
            for _, side in ipairs({"input", "output"}) do
                for i = 1, 9 do assert(context.luantorio_inventory_book_actions["luantorio_inventory_book_" .. side .. "_" .. i]) end
            end
        end
    end
    assert(not pcall(inv.register_fluid, "late", {icon="default_paper.png", description="late"}))
    assert(not pcall(inv.register_craft_type, "late", {machine="default:furnace"}))
    assert(not pcall(inv.register_recipe_provider, "late", function() end))
    log("PASS direct and deferred providers, frozen definitions, groups, co-products, fluid-only, 9x9 links, display only")
end

core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity=0})
    local all = index.ids()
    assert(index.ready() and #all > 0)
    local counts = {}
    for _, id in ipairs(all) do
        local family = index.get(id).family
        counts[family] = (counts[family] or 0) + 1
        assert(family == "manual" or family == "cooking" or family == "digging" or demo and family:find("^inv17_demo:"))
    end
    assert(counts.manual and counts.cooking and counts.digging)
    local iron = index.acquisitions("default:iron_lump")[1]
    local row = index.get(iron)
    assert(row.family == "digging" and row.inputs[1].name == "default:stone_with_iron")
    assert(not inv.plan(p:get_inventory(), {action="max", recipe=iron}).ok)
    if demo then
        check_drops()
        invalid_references()
        check_demo(p)
    end
    p:get_inventory():set_list("main", {"default:coal_lump 2", "default:stick 2"})
    log("PASS no Luantorio, families " .. core.write_json(counts))
    log("ready " .. p:get_player_name())
end)

core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" or not fields.key_up then return end
    local c, v = sfinv.contexts[p:get_player_name()], p:get_inventory()
    local cat, form = c.luantorio_inventory_catalog, p:get_inventory_formspec()
    for _, id in ipairs({"machines", "components", "energy"}) do
        assert(not form:find("luantorio_filter_" .. id, 1, true))
    end
    local _, filters = form:gsub(";luantorio_inventory_catalog_filter_%d+;%]", "")
    local book = c.luantorio_inventory_book
    local active = book and book.current
    local working = c.luantorio_inventory_working
    local shown = {}
    for i = 1, math.min(42, #cat.items) do shown[i] = cat.items[i].name end
    log("sample " .. core.write_json({user=p:get_player_name(), tab=c.page, count=#cat.items, filters=filters,
        shown=shown, selected=active and active.name, recipe=active and active.recipe and index.get(active.recipe).family,
        grid=v:get_stack("craft", 1):get_count(), preview=v:get_stack("craftpreview", 1):to_string(),
        torches=v:contains_item("main", "default:torch 8"), mode=working and working.mode, filter=cat.mode,
        results=v:get_stack("craftresult", 1):to_string()}))
    return true
end)
