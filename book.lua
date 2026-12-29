-- A history entry contains only navigation state. Recipe data stays in the
-- server index, and the native crafting lists are never part of a book view.
local page = "luantorio_inventory:crafting"
local prefix = "luantorio_inventory_book_"
local draw = dofile(core.get_modpath("luantorio_inventory") .. "/book_view.lua")
local book = {page = page}
local limit = 64

local function ids(name, fluid)
    local index = luantorio_inventory.recipes
    if fluid then return index.fluid_acquisitions(name), index.fluid_uses(name) end
    return index.acquisitions(name), index.uses(name)
end

local function push(stack, entry)
    if #stack == limit then table.remove(stack, 1) end
    stack[#stack + 1] = entry
end

local function visit(context, target)
    local state = context.luantorio_inventory_book
    if not state then
        state = {back = {}, forward = {}}
        context.luantorio_inventory_book = state
    end
    local current = state.current
    if target == "back" or target == "forward" then
        local source = state[target]
        if #source == 0 then return end
        push(target == "back" and state.forward or state.back, current)
        state.current = table.remove(source)
        return
    end
    if target.page then
        current.page, current.focus = target.page, true
        return
    end

    local same = current and current.name == target.name and current.fluid == target.fluid
    local recipe, info = target.recipe or target.initial, target.info
    if same and target.focus and not recipe and not info then
        recipe, info = current.recipe, current.info
    elseif not recipe and not info then
        if not target.fluid and luantorio_inventory.get_info_pages(target.name)[1] then
            info = 1
        else
            local alternatives = ids(target.name, target.fluid)
            recipe = alternatives[1]
        end
    end
    local entry = {
        name = target.name, fluid = target.fluid, recipe = recipe, info = info,
        page = same and current.page or 1, focus = target.focus or false,
        preferred = same and current.preferred or (target.recipe and current and current.name),
    }
    if same and info == current.info and recipe == current.recipe and entry.focus == current.focus then return end
    if current then push(state.back, current) end
    state.current, state.forward = entry, {}
end

function book.pick(player, context, name, recipe)
    -- A catalog choice is independent of the last item viewed. Only a
    -- link from the diagram can supply a preferred group representative.
    visit(context, {name = name, initial = recipe})
    if context.page == page then
        sfinv.set_player_inventory_formspec(player, context)
    else
        sfinv.set_page(player, page)
    end
end

function book.render(player, context)
    local catalog = context.luantorio_inventory_catalog
    if not context.luantorio_inventory_book and catalog.selected then
        local working = context.luantorio_inventory_working
        local row = working and luantorio_inventory.recipes.get(working.recipe)
        local selected = row and row.outputs[1].name == catalog.selected and row.id
        visit(context, {name = catalog.selected, initial = selected})
    end
    local state = context.luantorio_inventory_book
    local actions = {}
    local function bind(key, target)
        local field = prefix .. key
        actions[field] = target
        return field
    end
    context.luantorio_inventory_book_actions = actions
    if not state then return draw.empty() end
    local alternatives, uses = ids(state.current.name, state.current.fluid)
    return draw.render(player, state, alternatives, uses, bind)
end

function book.action(fields)
    local key
    for field in pairs(fields) do
        if field:sub(1, #prefix) == prefix then
            if key then return false end
            key = field
        end
    end
    return key
end

function book.receive(player, view, key)
    local target = view.book and view.book[key]
    if not target then return end
    visit(view.context, target)
    sfinv.set_player_inventory_formspec(player, view.context)
end

return book
