local S = core.get_translator("luantorio_inventory")
local categories, by_id, classifiers = {}, {}, {}
local sealed, indexed = false, false

local function add(id, def)
    local category = {id = id, title = def.title, icon = def.icon, matches = def.matches,
        items = {}, rank = #categories + 1, order = def.order or 1000}
    categories[#categories + 1] = category
    by_id[id] = category
end

local function register(id, def)
    assert(not sealed, "Register inventory categories during mod initialization")
    assert(type(id) == "string" and id:match("^[a-z0-9_:]+$"), "Invalid inventory category ID")
    assert(not by_id[id], "Duplicate inventory category " .. id)
    assert(type(def) == "table" and type(def.title) == "string" and def.title ~= "" and
        type(def.icon) == "string" and def.icon ~= "" and (def.matches == nil or type(def.matches) == "function")
        and (def.order == nil or (type(def.order) == "number" and def.order > 0)),
        "Inventory filter needs title, icon and optional matches and order")
    add(id, def)
end

local function classifier(id, callback)
    assert(not sealed, "Register classifiers during mod initialization")
    assert(type(id) == "string" and id:match("^[a-z0-9_:]+$") and
        type(callback) == "function" and not classifiers[id], "Invalid or duplicate inventory classifier")
    classifiers[id] = callback
    classifiers[#classifiers + 1] = callback
end

local function classify(name, def)
    for _, callback in ipairs(classifiers) do
        local id = callback(name, def)
        if id then
            assert(by_id[id] and id ~= "all", "Unknown inventory filter for " .. name .. ": " .. tostring(id))
            return id
        end
    end
    local food = false
    for group, value in pairs(def.groups) do
        if value > 0 then
            if group:match("^armor_") or group == "equipment" then return "equipment" end
            if group:match("^food_") or group == "food" then food = true end
        end
    end
    if food then return "food" end
    if name == "binoculars:binoculars" or name == "map:mapping_kit" then return "equipment" end
    if def.type == "tool" then return "tools" end
    if name:find("^carts:") or name == "boats:boat" then return "logistics" end
    if name:find("^default:stone_with_") then return "resources" end
    if def.type == "node" or name:find("^doors:door_") then return "blocks" end
    if name:find("^default:") and name ~= "default:book" then return "resources" end
    return "other"
end

-- Lua string.lower is byte-oriented. Fold the two UTF-8 ranges for А–Я and Ё.
local function fold(text)
    return (text:lower():gsub("\208([\144-\175])", function(byte)
        local n = byte:byte()
        if n < 160 then return string.char(208, n + 32) end
        return string.char(209, n - 32)
    end):gsub("Ё", "ё"))
end

local function title(description, lang)
    return core.strip_colors(core.get_translated_string(lang, description)):match("^[^\n]*")
end

local function sort_key(text)
    -- UTF-8 places ё after я. Use е as the primary key for both variants.
    return (fold(text):gsub("ё", "е"))
end

-- Translated descriptions are available after media loading, not during
-- on_mods_loaded. Index once on the first workspace render.
local function index()
    if indexed then return end
    local started = core.get_us_time()
    indexed = true
    table.sort(categories, function(a, b)
        if a.order == b.order then return a.rank < b.rank end
        return a.order < b.order
    end)
    for i, category in ipairs(categories) do category.rank = i end
    local items = {}
    for name, def in pairs(core.registered_items) do
        if name ~= "" and def.description and def.description ~= ""
                and (def.groups.not_in_creative_inventory or 0) == 0 then
            local english, russian = title(def.description, "en"), title(def.description, "ru")
            items[#items + 1] = {
                name = name, key = sort_key(english), ru = sort_key(russian),
                mod = def.mod_origin or name:match("^[^:]+") or name,
                search = fold(english .. "\n" .. russian .. "\n" .. name),
            }
        end
    end
    table.sort(items, function(a, b)
        if a.key == b.key then return a.name < b.name end
        return a.key < b.key
    end)
    for i, item in ipairs(items) do
        item.id = i
        local def = core.registered_items[item.name]
        local group = classify(item.name, def)
        item.category = by_id[group].rank
        for _, category in ipairs(categories) do
            if category.id == "all" or category.id == group or
                    (category.matches and category.matches(item.name, def)) then
                local list = category.items
                list[#list + 1] = item
            end
        end
    end
    -- Keep All at position one. Empty filters do not consume a button.
    for i = #categories, 2, -1 do
        if #categories[i].items == 0 then table.remove(categories, i) end
    end
    core.log("action", ("[luantorio_inventory] Catalog ready with %d items in %d us"):
        format(#items, core.get_us_time() - started))
end

local function order(player)
    local info = core.get_player_information(player:get_player_name())
    local lang = info and info.lang_code or "en"
    local keys = {}
    for _, item in ipairs(categories[1].items) do
        if lang == "ru" then keys[item.id] = item.ru
        elseif lang == "en" or lang == "" then keys[item.id] = item.key
        else keys[item.id] = sort_key(title(core.registered_items[item.name].description, lang)) end
    end
    return keys
end

local glyph = dofile(core.get_modpath("luantorio_inventory") .. "/glyph.lua")
local function builtin(id, title, order)
    add(id, {title = title, icon = glyph(id), order = order})
end

builtin("all", S("All"), 0)
builtin("blocks", S("Blocks"), 10)
builtin("resources", S("Resources"), 20)
builtin("logistics", S("Logistics"), 50)
builtin("tools", S("Tools"), 70)
builtin("equipment", S("Equipment"), 80)
builtin("food", S("Food"), 90)
builtin("other", S("Other"), 100)

core.register_on_mods_loaded(function() sealed = true end)
return {register = register, classifier = classifier, index = index, list = categories, fold = fold, order = order}
