local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local glyph = dofile(core.get_modpath("luantorio_inventory") .. "/glyph.lua")
local hand = "luantorio_offhand"
local has_hand = core.get_modpath(hand)
local has_armor = core.get_modpath("3d_armor")
local equipment = {}

-- The MTG pack uses the player's mesh for the head and attaches the rest
-- of the body. A formspec model can only draw a single mesh.
local bodies = {
    ["luantorio_character_mtg_head.b3d"] = "character.b3d",
    ["luantorio_character_3darmor_head.b3d"] = "3d_armor_character.b3d",
}

local function preview(player)
    local props = player:get_properties()
    if props.visual ~= "mesh" or props.mesh == "" then return "" end
    local textures = {}
    for i, texture in ipairs(props.textures) do textures[i] = F(texture) end
    local mesh = bodies[props.mesh] or props.mesh
    -- The armor mesh has wider bounds. Leave room on the right for the shield.
    local x, width = 1.41, 1.71
    if mesh == "3d_armor_character.b3d" then x, width = 1.21, 1.99 end
    return ("model[%g,1.36;%g,4.13;avatar;%s;%s;-5,160;false;false;0,0;0]"):
        format(x, width, F(mesh), table.concat(textures, ","))
end

local icons = {"helmet", "chestplate", "leggings", "boots", "shield", "accessory"}
local positions = {head = 1, torso = 2, legs = 3, feet = 4, shield = 5}

-- The six detached indices are interchangeable. Bind each occupied element
-- first, then assign the remaining real indices to unused positions. The sign
-- records whether to draw an empty-slot hint. Zero means no native list.
local function read(player)
    local state = {model = preview(player), hand = 0}
    if has_hand and player:get_inventory():get_size(hand) == 1 then
        state.hand = player:get_inventory():is_empty(hand) and -1 or 1
    end
    local name = player:get_player_name() .. "_armor"
    local inv = has_armor and core.get_inventory({type = "detached", name = name})
    if not inv then return state end
    local spare = {}
    for i, stack in ipairs(inv:get_list("armor") or {}) do
        if i > #icons then break end
        local empty = stack:is_empty()
        local slot = not empty and (positions[armor:get_element(stack:get_name())] or 6)
        if slot and not state[slot] then
            state[slot] = i
        else
            spare[#spare + 1] = empty and -i or i
        end
    end
    local next_index = 1
    for i = 1, #icons do
        if not state[i] then
            state[i] = spare[next_index]
            next_index = next_index + 1
        end
    end
    return state
end

function equipment.changed(player, previous)
    local current = read(player)
    if current.model ~= previous.model or current.hand ~= previous.hand then return true end
    for i = 1, #icons do
        if previous[i] ~= current[i] then return true end
    end
    return false
end

function equipment.render(player, context)
    local state = read(player)
    context.luantorio_inventory_equipment = state
    local t = {"image[1.46,1.25;1.61,4.4;luantorio_inventory_bg_avatar.png]", state.model}
    local detached = "detached:" .. F(player:get_player_name()) .. "_armor;armor"
    local function slot(x, y, icon, index, list, provider)
        if index and index ~= 0 then
            t[#t + 1] = ("list[%s;%g,%g;1,1;%d]"):format(list, x, y, math.abs(index) - 1)
            if index > 0 then return end
            local tip = provider == hand and S("Offhand") or S("Armor slot")
            t[#t + 1] = ("tooltip[%g,%g;1,1;%s]"):format(x, y, F(tip))
        else
            t[#t + 1] = ("image[%g,%g;1,1;luantorio_inventory_bg_equipment.png]tooltip[%g,%g;1,1;%s]"):
                format(x, y, x, y, F(S("Requires @1", provider)))
        end
        t[#t + 1] = ("image[%g,%g;0.7,0.7;%s]"):format(x + .15, y + .15, glyph(icon))
    end
    for i, icon in ipairs(icons) do
        local x = i <= 4 and .3 or 3.23
        slot(x, 1.25 + (i - 1) % 4 * 1.13, icon, state[i], detached, "3d_armor")
    end
    slot(3.23, 4.65, "offhand", state.hand, "current_player;" .. hand, hand)
    -- Keep main → craft → main first. A Shift-click from either equipment
    -- list should return the item to main without routing crafts into it.
    local rings = ""
    if state[1] then rings = "listring[current_player;main]listring[" .. detached .. "]" end
    if state.hand ~= 0 then rings = rings .. "listring[current_player;main]listring[current_player;" .. hand .. "]" end
    return table.concat(t), rings
end

return equipment
