local S = core.get_translator("luantorio_inventory")
local picks = {"wood", "stone", "bronze", "steel", "mese", "diamond"}

local function tool_row(node, override)
    local tools, minimum = {}, override
    for _, material in ipairs(picks) do
        local name = "default:pick_" .. material
        local tool = core.registered_tools[name]
        if tool and node.diggable and core.get_dig_params(node.groups, tool.tool_capabilities, 0).diggable then
            minimum = minimum or name
            tools[#tools + 1] = tool.description
        end
    end
    local row = {label=S("Minimum tool"), item=minimum}
    if not minimum then row.text = S("Unknown") end
    if not override and #tools > 0 then
        row.tooltip = S("Suitable pickaxes") .. "\n" .. table.concat(tools, "\n")
    end
    return row
end

-- Read underground ranges from the surface down and sky ranges upwards.
local function endpoints(band)
    if band.low < 0 then return band.high, band.low end
    return band.low, band.high
end

local function generation(deposits)
    local hosts, bands, details = {}, {}, {}
    local limit = tonumber(core.get_mapgen_setting("mapgen_limit")) or 31007
    for _, ore in ipairs(deposits) do
        local low = math.max(ore.y_min or -31000, -limit)
        local high = math.min(ore.y_max or 31000, limit)
        if low <= high then
            local names = type(ore.wherein) == "table" and ore.wherein or {ore.wherein}
            for _, name in ipairs(names) do
                if core.registered_nodes[name] and table.indexof(hosts, name) < 1 then
                    hosts[#hosts + 1] = name
                end
            end
            bands[#bands + 1] = {low=low, high=high, ore=ore}
        end
    end
    if #bands == 0 then return end
    table.sort(hosts)
    table.sort(bands, function(a, b) return a.low < b.low end)
    local ranges = {}
    for _, band in ipairs(bands) do
        local last = ranges[#ranges]
        if last and band.low <= last.high + 1 then
            last.high = math.max(last.high, band.high)
        else
            ranges[#ranges + 1] = {low=band.low, high=band.high}
        end
    end
    local function by_depth(a, b)
        if (a.low < 0) ~= (b.low < 0) then return a.low < 0 end
        if a.low < 0 then return a.high > b.high end
        return a.low < b.low
    end
    table.sort(ranges, by_depth)
    table.sort(bands, by_depth)
    for _, band in ipairs(bands) do
        local ore = band.ore
        local line = S("Y @1 to @2", endpoints(band))
        if ore.ore_type == "scatter" then
            line = line .. "\n" .. S("@1 ores per @2³ cluster, scarcity 1 in @3",
                ore.clust_num_ores or 8, ore.clust_size or 3, ore.clust_scarcity or 512)
        end
        details[#details + 1] = line
    end
    local host = {label=S("Found in"), item=hosts[1]}
    if #hosts == 0 then host.text = S("Unknown") end
    if #hosts > 1 then
        local titles = {}
        for _, name in ipairs(hosts) do titles[#titles + 1] = core.registered_nodes[name].description end
        host.tooltip = table.concat(titles, "\n")
    end
    local depth = {label=S("Depth (Y)"), text=S("@1 to @2", endpoints(ranges[1])),
        tooltip=table.concat(details, "\n\n")}
    local note
    if #ranges == 2 then
        note = S("Also generates at Y @1 to @2.", endpoints(ranges[2]))
    elseif #ranges > 2 then
        note = S("Hover over depth for all generation ranges.")
    end
    return host, depth, note
end

local function drop_row(name, node, index)
    local row, drops = {label=S("Drops")}, {}
    for _, id in ipairs(index.uses(name)) do
        local recipe = index.get(id)
        if recipe.family == "digging" then
            local output = recipe.outputs[1]
            row.item = row.item or output.name
            local title = ItemStack(output.stack):get_short_description()
            drops[#drops + 1] = title .. " ×" .. output.count .. " · " .. recipe.description
        end
    end
    if #drops > 0 then
        row.tooltip = table.concat(drops, "\n")
    elseif node.diggable and (node.drop == nil or node.drop == name) then
        row.item = name
    else
        row.text = S("No known drops")
    end
    return row
end

return function(name, options, deposits, index)
    local node = core.registered_nodes[name]
    local host, depth, note = generation(deposits)
    if not depth then return end
    return {
        title = S("Natural generation"), note = options.note or note,
        rows = {host, depth, tool_row(node, options.minimum_tool), drop_row(name, node, index)},
    }
end
