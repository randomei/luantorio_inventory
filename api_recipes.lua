-- Machine recipes are guide entries only. Resolve references after all mods
-- and deferred providers have registered, regardless of registration order.
local types, fluids, providers, pending = {}, {}, {}, {}
local owner, sealed
local api = {}
local reserved = {manual=true, cooking=true, digging=true}

local function source()
    return owner or core.get_current_modname() or "unknown mod"
end

local function text(s)
    return type(s) == "string" and s ~= ""
end

local function positive(n)
    return type(n) == "number" and n > 0 and n < math.huge
end

local function check(ok, message)
    if not ok then error("[luantorio_inventory] " .. source() .. ": " .. message, 3) end
end

local function registration(id, registry)
    check(not sealed, "recipe registration is closed")
    check(text(id) and id:match("^[%w_:%-]+$"), "invalid registration ID " .. tostring(id))
    check(not registry[id], "duplicate registration " .. id)
end

function api.register_craft_type(id, def)
    registration(id, types)
    check(not reserved[id], "reserved type " .. id)
    check(type(def) == "table" and (text(def.machine) or (text(def.icon) and text(def.description))),
        id .. " needs a machine or an icon and description")
    for _, key in ipairs({"machine", "icon", "description", "energy_unit"}) do
        check(def[key] == nil or text(def[key]), id .. " has invalid " .. key)
    end
    types[id] = {machine=def.machine, description=def.description, icon=def.icon,
        energy_unit=def.energy_unit, owner=source()}
end

function api.register_fluid(id, def)
    registration(id, fluids)
    check(type(def) == "table" and text(def.description) and text(def.icon),
        id .. " needs a fluid description and icon")
    fluids[id] = {description=def.description, icon=def.icon}
end

function api.register_recipe_provider(id, callback)
    check(not owner, "cannot nest recipe providers")
    registration(id, providers)
    check(type(callback) == "function", id .. " needs a registration callback")
    providers[id] = callback
    providers[#providers + 1] = id
end

local function list(value, field)
    if value == nil then return {} end
    check(type(value) == "table", field .. " must be an array")
    local count, last = 0, 0
    for key in pairs(value) do
        check(positive(key) and key % 1 == 0, field .. " must use positive integer positions")
        count, last = count + 1, math.max(last, key)
    end
    check(count == last, field .. " cannot contain gaps")
    return value
end

local function liquid(value)
    if value == nil then return end
    check(type(value) == "table" and text(value.fluid_id) and positive(value.amount)
        and value.amount % 1 == 0, "expected fluid_id and a positive integer amount in liters")
    return {fluid_id=value.fluid_id, amount=value.amount}
end

function api.register_craft(def)
    check(not sealed, "recipe registration is closed")
    check(type(def) == "table" and text(def.type) and not reserved[def.type],
        "expected a custom craft type")
    check(def.id == nil or text(def.id), "invalid recipe source ID")
    check(def.label == nil or text(def.label), "invalid recipe label")
    for _, key in ipairs({"allow_custom_input", "allow_worn_input"}) do
        check(def[key] == nil or type(def[key]) == "boolean", "invalid " .. key)
    end
    check(def.time == nil or positive(def.time), "invalid processing time")
    check(def.energy == nil or positive(def.energy), "invalid energy cost")
    check(def.energy_unit == nil or text(def.energy_unit), "invalid energy unit")
    local inputs, outputs = {}, {}
    for i, spec in ipairs(list(def.inputs, "inputs")) do
        local name, count
        if type(spec) == "table" then
            name, count = spec.name, spec.count
        elseif text(spec) then
            name, count = spec:match("^(%S+) (%d+)$")
            name, count = name or spec, tonumber(count)
        end
        check(text(name) and not name:find("%s") and (count == nil or
            (positive(count) and count % 1 == 0 and count <= 65535)), "invalid input " .. i)
        inputs[i] = {slot=i, name=name, count=count or 1}
    end
    for i, spec in ipairs(list(def.outputs, "outputs")) do
        local stack, role = spec
        if type(spec) == "table" then stack, role = spec.stack, spec.role end
        check(text(stack) and (role == nil or text(role)), "invalid output " .. i)
        local n = stack:match("^%S+ (%S+)")
        check(not n or (n:match("^%d+$") and tonumber(n) > 0 and tonumber(n) <= 65535),
            "invalid output count at " .. i)
        outputs[i] = {stack=stack, role=role or (i == 1 and "product" or "byproduct")}
    end
    local input, output = liquid(def.fluid_input), liquid(def.fluid_output)
    check(#inputs > 0 or input, "missing recipe inputs")
    check(#outputs > 0 or output, "missing recipe outputs")
    check(#inputs + (input and 1 or 0) <= 9 and #outputs + (output and 1 or 0) <= 9,
        "at most nine entries per side, including fluid")
    pending[#pending + 1] = {
        owner=source(), family=def.type, source_id=def.id, label=def.label,
        inputs=inputs, outputs=outputs, fluid_input=input, fluid_output=output,
        energy=def.energy, time=def.time, energy_unit=def.energy_unit,
        allow_custom_input=def.allow_custom_input, allow_worn_input=def.allow_worn_input,
    }
end

local function item(name)
    local canonical = ItemStack(name):get_name()
    check(canonical ~= "" and core.registered_items[canonical], "unknown item " .. name)
    return canonical
end

local function build(add, product, members)
    for _, id in ipairs(providers) do
        owner = id
        local ok, err = pcall(providers[id], api)
        if not ok then error("[luantorio_inventory] recipe provider " .. id .. ": " .. tostring(err)) end
    end
    sealed = true
    for id, def in pairs(types) do
        owner = def.owner .. " (" .. id .. ")"
        if def.machine then def.machine = item(def.machine) end
    end
    for _, row in ipairs(pending) do
        owner = row.owner .. " (" .. row.family .. "/" .. (row.source_id or "?") .. ")"
        row.owner = nil
        local def = types[row.family]
        check(def, "unknown craft type " .. row.family)
        row.machine, row.description, row.icon = def.machine, def.description, def.icon
        row.energy_unit = row.energy_unit or def.energy_unit
        for _, input in ipairs(row.inputs) do
            if input.name:sub(1, 6) == "group:" then
                local groups = input.name:sub(7)
                check(groups ~= "" and not groups:find("^,") and not groups:find(",$")
                    and not groups:find(",,") and #members(input.name) > 0, "empty group " .. input.name)
            else
                input.name = item(input.name)
            end
        end
        for i, output in ipairs(row.outputs) do
            local stack = product(output.role, output.stack)
            check(stack.count > 0 and core.registered_items[stack.name], "invalid output " .. output.stack)
            row.outputs[i] = stack
        end
        for _, key in ipairs({"fluid_input", "fluid_output"}) do
            local spec = row[key]
            if spec then check(fluids[spec.fluid_id], "unknown fluid " .. spec.fluid_id) end
        end
        add(row)
    end
    owner, pending, providers, types = nil, nil, nil, nil
end

local function get_fluid(id)
    return fluids[id] and table.copy(fluids[id])
end

return api, build, get_fluid
