-- Describe registered drops without rolling for loot or invoking node callbacks.
local S = core.get_translator("luantorio_inventory")

local function describe(possible, rarity, requires_tool)
    if requires_tool then return S("Digging (tool dependent)") end
    if rarity then return S("Digging (1 in @1)", rarity) end
    if possible then return S("Digging (possible drop)") end
    return S("Digging")
end

return function(name, def, add, product)
    if not def.diggable or not def.description or def.description == ""
            or (def.groups.not_in_creative_inventory or 0) ~= 0 then return end
    local drop = def.drop
    if type(drop) == "string" and drop ~= "" then
        drop = {items = {{items = {drop}}}}
    end
    if type(drop) ~= "table" or type(drop.items) ~= "table" then return end

    local limit = drop.max_items
    if not limit or limit <= 0 then limit = math.huge end
    local guaranteed, reachable = 0, 0
    for _, entry in ipairs(drop.items) do
        if guaranteed >= limit then break end
        local tool = entry.tools ~= nil or entry.tool_groups ~= nil
        local random = (entry.rarity or 1) > 1
        -- Earlier successful rolls can exhaust max_items before this entry.
        -- Its local rarity is only the overall chance if it is always reached.
        local possible = tool or random or reachable >= limit
        local rarity = random and not tool and reachable < limit and entry.rarity or nil
        for _, spec in ipairs(entry.items or {}) do
            local output = product("product", spec)
            if output.count > 0 and core.registered_items[output.name]
                    and (output.name ~= name or output.count > 1) then
                add({
                    family = "digging", icon = "default_tool_steelpick.png",
                    description = describe(possible, rarity, tool),
                    possible = possible, rarity = rarity, requires_tool = tool,
                    inputs = {{slot = 1, name = name, count = 1}}, outputs = {output},
                })
            end
        end
        reachable = reachable + 1
        if not tool and not random then guaranteed = guaranteed + 1 end
    end
end
