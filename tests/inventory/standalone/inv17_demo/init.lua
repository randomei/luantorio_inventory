assert(core.settings:get_bool("inv17_disposable_world"))
local inv = luantorio_inventory
local S = core.get_translator("inv17_demo")
local name = "inv17_demo:sample"
core.register_craftitem(name, {description=S("Sample"), inventory_image="default_diamond.png"})

inv.register_filter("inv17_demo:workshop", {title=S("Workshop"), icon="default_diamond.png", order=5})
inv.register_classifier("inv17_demo", function(item)
    if item == name then return "inv17_demo:workshop" end
end)
inv.register_filter("inv17_demo:empty", {title=S("Wash"), icon="default_paper.png",
    matches=function() return false end})
inv.register_filter("inv17_demo:overlap", {title=S("Sample"), icon="default_paper.png",
    matches=function(item) return item == name end})

local fluid = {description=S("Binder"), icon="default_water.png"}
inv.register_fluid("inv17_demo:binder", fluid)
fluid.icon = "wrong.png"
inv.register_craft_type("inv17_demo:press", {
    machine="default:furnace", description=S("Press"), energy_unit="EU",
})
local inputs = {"group:wood 2", "default:stone", "default:coal_lump", "default:apple",
    "default:paper", "default:clay", "default:copper_ingot", "default:gold_ingot"}
local outputs = {name .. " 2", "default:stick", "default:coal_lump", "default:sand",
    "default:glass", "default:dirt", "default:cobble", "default:brick", "default:stone"}
inv.register_craft({
    type="inv17_demo:press", id="compact", energy=240, time=6,
    inputs=inputs, outputs=outputs, fluid_input={fluid_id="inv17_demo:binder", amount=3},
})
inputs[1], outputs[1] = "unknown:item", "unknown:item"

local complete, runs = false, 0
core.register_on_mods_loaded(function() complete = true end)
inv.register_recipe_provider("inv17_demo", function(api)
    runs = runs + 1
    assert(complete and runs == 1 and not api.recipes.ready())
    api.register_craft_type("inv17_demo:wash", {icon="default_water.png", description=S("Wash")})
    api.register_craft({type="inv17_demo:wash", id="wash", inputs={name},
        fluid_output={fluid_id="inv17_demo:binder", amount=1}})
end)
assert(not pcall(inv.register_recipe_provider, "inv17_demo", function() end))
assert(not pcall(inv.register_filter, "inv17_demo:workshop", {}))
assert(not pcall(inv.register_craft_type, "digging", {machine="default:furnace"}))
assert(not pcall(inv.register_craft_type, "manual", {machine="default:furnace"}))
assert(not pcall(inv.register_craft_type, "cooking", {machine="default:furnace"}))
assert(not pcall(inv.register_craft, {type="manual", inputs={name}, outputs={name}}))
assert(not pcall(inv.register_craft, {type="inv17_demo:press", inputs={{name=name, count=0}}, outputs={name}}))
local sparse = {[1]=name, [3]=name, [4]=name, [6]=name}
assert(not pcall(inv.register_craft, {type="inv17_demo:press", inputs=sparse, outputs={name}}))
assert(not pcall(inv.register_craft, {type="inv17_demo:press", inputs={name}, outputs=sparse}))
assert(not pcall(inv.register_craft, {type="inv17_demo:press", inputs={name}, outputs=outputs,
    fluid_output={fluid_id="inv17_demo:binder", amount=1}}))
assert(not pcall(inv.register_fluid, "inv17_demo:binder", fluid))
