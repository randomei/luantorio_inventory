-- Both the main diagram and the client-side hypertip use the same resolved
-- slots. A group keeps its selector even when we show a concrete example.
local S = core.get_translator("luantorio_inventory")
local H = core.hypertext_escape
local display = {}

function display.item(name, fluid, count, stack)
    if fluid then
        local def = luantorio_inventory.recipes.get_fluid(name)
        return {name = name, fluid = true, count = count, title = def.description, icon = def.icon}
    end
    local item = ItemStack(stack or name)
    local title = item:get_short_description()
    return {name = name, title = title ~= "" and title or name, count = count or 1,
        stack = stack or (count and count > 1 and name .. " " .. count or name)}
end

function display.ingredient(input, preferred)
    if input.name:sub(1, 6) ~= "group:" then return display.item(input.name, nil, input.count) end
    local members = luantorio_inventory.recipes.members(input.name)
    local name = table.indexof(members, preferred) > 0 and preferred or members[1]
    if not name then return {title = input.name, icon = "unknown_item.png", count = input.count} end
    local example = display.item(name, nil, input.count)
    example.group = input.name
    return example
end

function display.recipe(id, preferred)
    local row = luantorio_inventory.recipes.get(id)
    local d = {id = id, inputs = {}, outputs = {}, manual = row.family == "manual"}
    if not d.manual then
        d.machine = row.machine and display.item(row.machine) or {icon=row.icon, title=row.description}
        d.title = row.description or d.machine.title
    else
        d.title = row.width == 0 and S("Shapeless crafting") or S("Shaped crafting")
    end
    local costs = {}
    if row.energy then
        costs[1] = row.energy_unit and S("@1 @2", row.energy, row.energy_unit) or S("@1 FE", row.energy)
    end
    if row.time then costs[#costs + 1] = S("@1 s", row.time) end
    d.costs = costs
    local width = row.width and row.width > 0 and row.width or 3
    d.cols, d.rows = math.max(3, width), 3
    for i, input in ipairs(row.inputs) do
        local slot = input.slot - 1
        local y = math.floor(slot / width)
        d.rows = math.max(d.rows, y + 1)
        d.inputs[d.manual and (y * d.cols + slot % width + 1) or i] = display.ingredient(input, preferred)
    end
    for i, output in ipairs(row.outputs) do
        d.outputs[i] = display.item(output.name, nil, output.count, output.stack)
        if output.role == "product" and not d.product then d.product = d.outputs[i] end
    end
    for _, side in ipairs({"input", "output"}) do
        local fluid = row["fluid_" .. side]
        if fluid then
            local item = display.item(fluid.fluid_id, true, fluid.amount)
            table.insert(d[side .. "s"], item)
            if side == "output" and not d.product then d.product = item end
        end
    end
    d.product = d.product or d.outputs[1]
    return d
end

local function picture(item, size)
    local tag = item and item.stack and "item" or "img"
    local name = item and (item.icon or item.name) or "luantorio_inventory_cell.png"
    local picture = ('<%s name="%s" width=%d height=%d>'):format(tag, H(name):gsub('"', '\\"'), size, size)
    if item and item.fluid then return picture .. " " .. H(S("@1 L", item.count)) end
    if item and item.count and item.count > 1 then return picture .. " ×" .. item.count end
    return picture
end

local function line(items, pixels)
    local result = {}
    for i, item in ipairs(items) do
        if i > 1 then result[#result + 1] = i % 3 == 1 and "\n" or "  +  " end
        result[#result + 1] = picture(item, pixels)
    end
    return table.concat(result)
end

function display.preview(d, pixels)
    local lines = {
        '<global margin=10 halign=center color="#dce8f1"><style color="#ffca72"><b>' ..
            H(d.product.title) .. "</b></style>",
        H(d.title),
    }
    if d.manual then
        local size = math.floor(pixels * 3 / math.max(d.cols, d.rows))
        for y = 0, d.rows - 1 do
            local cells = {}
            for x = 1, d.cols do cells[x] = picture(d.inputs[y * d.cols + x], size) end
            lines[#lines + 1] = table.concat(cells, " ")
        end
    else
        local rows = math.ceil(#d.inputs / 3) + math.ceil(#d.outputs / 3)
        pixels = math.floor(pixels * math.min(1, 4 / rows))
        lines[#lines + 1] = picture(d.machine, pixels) .. "  " .. H(table.concat(d.costs, " · "))
        lines[#lines + 1] = line(d.inputs, pixels)
    end
    lines[#lines + 1] = '<style color="#78d8bf">→</style>  ' .. line(d.outputs, pixels)
    return table.concat(lines, "\n")
end

return display
