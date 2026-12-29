local api, build_custom, get_fluid = dofile(core.get_modpath("luantorio_inventory") .. "/api_recipes.lua")
local digging = dofile(core.get_modpath("luantorio_inventory") .. "/digging.lua")
local path = core.get_modpath("luantorio_inventory")
local build_info = dofile(path .. "/api_info.lua")(api)
dofile(path .. "/mtg.lua")(api)
local records, ids, groups = {}, {}, {}
local acquisitions, uses, fluid_acquisitions, fluid_uses = {}, {}, {}, {}
local ready = false

-- Hash ordered values only. Neither display strings nor registration order
-- should change the identity of an otherwise identical recipe.
local function identity(row)
    local inputs, outputs = {}, {}
    for i, item in ipairs(row.inputs) do inputs[i] = {item.slot, item.name, item.count} end
    for i, item in ipairs(row.outputs) do outputs[i] = {item.role, item.stack} end
    local function fluid(value)
        return value and {value.fluid_id, value.amount} or false
    end
    local fields = {
        row.machine or false, row.source_id or false, row.width or 0, inputs, outputs,
        row.replacements or false, fluid(row.fluid_input), fluid(row.fluid_output),
        row.time or 0, row.energy or 0, row.allow_custom_input or false, row.allow_worn_input or false,
    }
    if row.family == "digging" then
        fields[#fields + 1] = {row.possible, row.rarity or 0, row.requires_tool}
    end
    if row.energy_unit and row.energy_unit ~= "FE" then fields[#fields + 1] = row.energy_unit end
    return row.family .. ":" .. core.sha256(core.write_json(fields))
end

local function members(selector, names)
    if not groups[selector] then
        local required = selector:sub(7):split(",")
        local matches = {}
        for _, name in ipairs(names) do
            local match = true
            for _, group in ipairs(required) do
                if core.get_item_group(name, group) <= 0 then
                    match = false
                    break
                end
            end
            if match then matches[#matches + 1] = name end
        end
        groups[selector] = matches
    end
    return groups[selector]
end

local function link(index, name, id)
    local list = index[name] or {}
    -- All links for one record are emitted together, including overlapping
    -- groups, repeated slots and multiple products with the same name.
    if list[#list] ~= id then list[#list + 1] = id end
    index[name] = list
end

local function product(role, spec)
    local stack = ItemStack(spec)
    return {role = role, stack = stack:to_string(), name = stack:get_name(), count = stack:get_count()}
end

local function native(def)
    local slots, inputs = {}, {}
    -- The API omits empty cells even at the start of a shaped recipe.
    for slot in pairs(def.items) do slots[#slots + 1] = slot end
    table.sort(slots)
    for _, slot in ipairs(slots) do
        local name = def.items[slot]
        if name:sub(1, 6) ~= "group:" then name = ItemStack(name):get_name() end
        inputs[#inputs + 1] = {slot = slot, name = name, count = 1}
    end
    local cooking = def.method == "cooking"
    return {
        family = cooking and "cooking" or "manual", machine = cooking and "default:furnace" or nil,
        width = def.width, inputs = inputs, outputs = {product("product", def.output)},
        time = def.time, replacements = def.replacements,
    }
end

local function build()
    local started = core.get_us_time()
    local names, occurrences = {}, {}
    for name in pairs(core.registered_items) do
        if name ~= "" then names[#names + 1] = name end
    end
    table.sort(names)

    local function add(row)
        local key = identity(row)
        occurrences[key] = (occurrences[key] or 0) + 1
        local id = occurrences[key] == 1 and key or key .. ":" .. occurrences[key]
        row.id, records[id], ids[#ids + 1] = id, row, id
        for _, input in ipairs(row.inputs) do
            if input.name:sub(1, 6) == "group:" then
                for _, name in ipairs(members(input.name, names)) do link(uses, name, id) end
            else
                link(uses, input.name, id)
            end
        end
        for _, output in ipairs(row.outputs) do link(acquisitions, output.name, id) end
        if row.fluid_input then link(fluid_uses, row.fluid_input.fluid_id, id) end
        if row.fluid_output then link(fluid_acquisitions, row.fluid_output.fluid_id, id) end
    end

    for _, name in ipairs(names) do
        for _, def in ipairs(core.get_all_craft_recipes(name) or {}) do
            if def.method == "normal" or def.method == "cooking" then add(native(def)) end
        end
    end
    for _, name in ipairs(names) do
        local def = core.registered_nodes[name]
        if def then digging(name, def, add, product) end
    end
    build_custom(add, product, function(selector) return members(selector, names) end)
    build_info()
    ready = true
    core.log("action", ("[luantorio_inventory] Indexed %d recipes in %d us"):
        format(#ids, core.get_us_time() - started))
end

-- Wait for later providers' on_mods_loaded callbacks and group resolution.
core.register_on_mods_loaded(function() core.after(0, build) end)

local function lookup(index)
    return function(name) return table.copy(index[name] or {}) end
end

api.recipes = {
    get_fluid = get_fluid,
    ready = function() return ready end,
    ids = function() return table.copy(ids) end,
    get = function(id) return records[id] and table.copy(records[id]) end,
    acquisitions = lookup(acquisitions), uses = lookup(uses), members = lookup(groups),
    fluid_acquisitions = lookup(fluid_acquisitions), fluid_uses = lookup(fluid_uses),
}
return api
