assert(core.settings:get_bool("inv12_disposable_world"), "Use equipment/run.sh")
local hand = "luantorio_offhand"
local has_hand = core.get_modpath(hand)
local has_armor = core.get_modpath("3d_armor")
local pack = core.get_modpath("luantorio_character_mtg")
local initial, moves, vetoes = {}, 0, 0
local function log(s) core.log("action", "INV12 " .. s) end

core.register_on_joinplayer(function(player)
    player:set_physics_override({gravity = 0})
    local inv = player:get_inventory()
    inv:set_list("main", {})
    local function seed(index, name, count)
        assert(core.registered_items[name], name)
        local stack = ItemStack(name)
        stack:set_count(count or 1)
        if stack:get_definition().type == "tool" then stack:set_wear(index * 987) end
        stack:get_meta():set_string("serial", tostring(index))
        initial[index] = stack
        inv:set_stack("main", index, stack)
    end
    seed(9, "default:pick_steel")
    seed(10, "default:stone", 7)
    seed(17, "default:torch", 11)
    if has_armor then
        for i, element in ipairs({"helmet", "chestplate", "leggings", "boots"}) do
            seed(10 + i, "3d_armor:" .. element .. "_steel")
        end
        seed(15, "shields:shield_steel")
        seed(16, "3d_armor:helmet_bronze")
        seed(18, "shields:shield_steel")
    end
    log("ready " .. player:get_player_name())
end)

core.register_allow_player_inventory_action(function(_, action, inv, info)
    if action == "move" and info.to_list == hand and info.from_index == 10 then
        vetoes = vetoes + 1
        return 0
    end
end)
core.register_on_player_inventory_action(function() moves = moves + 1 end)

core.register_on_player_receive_fields(function(player, formname, fields)
    if formname ~= "" then return end
    if fields.key_down and not pack and not has_armor then
        player_api.set_textures(player, {"character.png^[colorize:#22bbff:125"})
        return true
    end
    if not fields.key_up then return end
    local name = player:get_player_name()
    local inv = player:get_inventory()
    local form = player:get_inventory_formspec()
    local props = player:get_properties()
    local preview = assert(form:match(";avatar;([^;]+);"))
    local model = has_armor and "3d_armor_character.b3d" or "character.b3d"
    local live = pack and (has_armor and "luantorio_character_3darmor_head.b3d" or "luantorio_character_mtg_head.b3d")
        or model
    assert(preview == model and props.mesh == live, preview .. " / " .. props.mesh)
    assert(player_api.get_animation(player).model == model)
    for _, texture in ipairs(props.textures) do
        assert(form:find(core.formspec_escape(texture), 1, true), texture)
    end

    local seen = {}
    local function serial(stack, location)
        if stack:is_empty() then return false end
        local id = tonumber(stack:get_meta():get_string("serial"))
        assert(initial[id] and initial[id]:equals(stack), stack:to_string())
        assert(not seen[id], "duplicate stack " .. id)
        seen[id] = location
        return id
    end
    for i, stack in ipairs(inv:get_list("main")) do serial(stack, "main" .. i) end
    for i, stack in ipairs(inv:get_list("craft")) do serial(stack, "craft" .. i) end
    assert(inv:is_empty("craftresult"))
    local binding = {}
    local armor_inv = core.get_inventory({type = "detached", name = name .. "_armor"})
    local slots = 0
    for x, y, offset in form:gmatch("list%[detached:" .. name .. "_armor;armor;([%d%.]+),([%d%.]+);1,1;(%d+)%]") do
        local index = tonumber(offset) + 1
        assert(index <= 6 and not binding[index])
        local row = math.floor((tonumber(y) - 1.25) / 1.13 + .5)
        assert(tonumber(x) == .3 or tonumber(x) == 3.23)
        binding[index] = (tonumber(x) == .3 and 1 or 5) + row
        slots = slots + 1
    end
    assert(slots == (has_armor and 6 or 0))
    if has_armor then
        local saved = armor:deserialize_inventory_list(player:get_meta():get_string("3d_armor_inventory"))
        for i, stack in ipairs(armor_inv:get_list("armor")) do
            assert(binding[i])
            if not stack:is_empty() then assert(stack:equals(saved[i])) end
            serial(stack, "armor" .. binding[i])
        end
    else
        assert(not armor_inv)
    end
    local bound = form:find("list[current_player;luantorio_offhand;3.23,4.65;1,1;0]", 1, true)
    assert((bound ~= nil) == (has_hand ~= nil))
    if has_hand then serial(inv:get_stack(hand, 1), "hand") else assert(inv:get_size(hand) == 0) end
    local body, wield, left = 0, 0, 0
    for _, child in ipairs(player:get_children()) do
        local entity = child:get_luaentity().name
        if entity == "luantorio_offhand:held_item" then
            left = left + 1
        else
            assert(entity == "luantorio_character:cosmetic", entity)
            if child:get_properties().visual == "wielditem" then
                wield = wield + 1
            else
                body = body + 1
            end
        end
    end
    assert(body == (pack and 5 or 0))
    assert(wield == (pack and not player:get_wielded_item():is_empty() and 1 or 0))
    assert(left == (has_hand and not inv:is_empty(hand) and 1 or 0))
    local where = {}
    for id in pairs(initial) do where[tostring(id)] = assert(seen[id], "lost stack " .. id) end
    log("sample " .. core.write_json({user = name, moves = moves, vetoes = vetoes, at = where,
        live = live, preview = preview, layers = props.textures, indices = binding, children = {body = body, wield = wield, hand = left}}))
    return true
end)
