local path = core.get_modpath("luantorio_inventory")
local ore_page = dofile(path .. "/ore_info.lua")
local pending, pages, ids = {}, {}, {}

local function text(value)
    return type(value) == "string" and value ~= ""
end

local function register(name, def, ore)
    assert(pending, "Info page registration has closed")
    assert(text(name) and type(def) == "table", "Expected an item and an Info page definition")
    local id = def.id or (ore and name)
    assert(text(id) and id:match("^[%w_:%-]+$") and not ids[id], "Invalid or duplicate Info page ID " .. tostring(id))
    assert(def.note == nil or text(def.note), id .. ": invalid note")
    if ore then
        assert(def.minimum_tool == nil or text(def.minimum_tool), id .. ": invalid minimum_tool")
    else
        assert(text(def.title) and (def.image == nil or text(def.image)), id .. ": invalid title or image")
        assert(type(def.rows) == "table" and def.rows[1], id .. ": expected rows")
        for i, row in pairs(def.rows) do
            assert(type(i) == "number" and i % 1 == 0 and i >= 1 and i <= 4 and (i == 1 or def.rows[i-1]),
                id .. ": expected one to four consecutive rows")
            assert(type(row) == "table" and text(row.label) and (row.tooltip == nil or text(row.tooltip))
                and ((text(row.item) and row.text == nil) or (text(row.text) and row.item == nil)),
                id .. ": expected label and either item or text")
        end
    end
    ids[id] = true
    pending[#pending + 1] = {name=name, id=id, def=table.copy(def), ore=ore}
end

return function(api)
    function api.register_info_page(name, def)
        register(name, def, false)
    end

    function api.register_ore_info(name, options)
        register(name, options or {}, true)
    end

    function api.get_info_pages(name)
        return table.copy(pages[name] or {})
    end

    return function()
        local queue = pending
        pending, ids = nil, nil
        local deposits = {}
        -- MTG registers its non-v6 deposits even on singlenode worlds.
        local flags = core.get_mapgen_setting("mg_flags") or ""
        local enabled = core.get_mapgen_setting("mg_name") ~= "singlenode"
            and flags:find("%f[%a]ores%f[%A]")
        for _, ore in pairs(enabled and core.registered_ores or {}) do
            local list = deposits[ore.ore] or {}
            list[#list + 1] = ore
            deposits[ore.ore] = list
        end
        for _, entry in ipairs(queue) do
            local name, def = entry.name, entry.def
            local function validate(item)
                assert(core.registered_items[item], entry.id .. ": unknown Info page item " .. item)
            end
            validate(name)
            if entry.ore then
                assert(core.registered_nodes[name], entry.id .. ": expected an ore node")
                if def.minimum_tool then validate(def.minimum_tool) end
                def = deposits[name] and ore_page(name, def, deposits[name], api.recipes)
            end
            if def then
                def.id, def.image = entry.id, def.image or name
                validate(def.image)
                for _, row in ipairs(def.rows) do
                    if row.item then validate(row.item) end
                end
                local list = pages[name] or {}
                if entry.ore then table.insert(list, 1, def) else list[#list + 1] = def end
                pages[name] = list
            end
        end
    end
end
