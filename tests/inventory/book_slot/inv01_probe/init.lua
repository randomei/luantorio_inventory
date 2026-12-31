-- Test world only. One native torch recipe with a missing stick in craft[5].
assert(core.settings:get_bool("inv01_disposable_world"), "Run inv01_probe only through book_slot/run.sh")
local S = core.get_translator("inv01_probe")
local F = core.formspec_escape

local sessions = {}
local function snapshot(player, event)
    local state = sessions[player]
    local inv = player:get_inventory()
    local lists = {}
    for _, name in ipairs({"main", "craft", "craftpreview", "craftresult"}) do
        local items = {}
        for i, stack in ipairs(inv:get_list(name)) do
            if not stack:is_empty() then items[tostring(i)] = stack:to_string() end
        end
        if next(items) then lists[name] = items end
    end
    core.log("action", "INV01 " .. core.write_json({
        user = player:get_player_name(), event = event, selected = state.selected,
        view = state.view, opens = state.opens, moves = state.moves, crafts = state.crafts,
        lists = lists,
    }))
end

local header = [[formspec_version[12]size[10.5,7.5]no_prepend[]
bgcolor[#242e38;false]
box[0,0;10.5,0.93;#344351]
box[0,0.93;10.5,0.045;#ffbd55]
listcolors[#1a242e45;#b8daff35;#8293a3]
style_type[label;textcolor=#f6f7fa]
]]
local function inventory(player)
    local missing = player:get_inventory():get_stack("craft", 5):is_empty()
    local base = header .. "label[0.45,0.47;" .. F(S("Inventory")) .. "]" ..
        "label[0.45,1.42;" .. F(S("Crafting grid")) .. "]" ..
        "label[6.15,1.42;" .. F(S("Torch")) .. "]" ..
        "label[6.15,2.1;" .. (missing and F(S("Missing 1 Stick")) or F(S("Ready to craft"))) .. "]" ..
        "label[0.45,5.83;" .. F(S("Hotbar")) .. "]"
    if missing then
        base = base .. [[
box[1.7,3.05;1,1;#ff9bb6]
item_image[1.72,3.18;0.82,0.82;default:stick]
box[4.55,3.05;1,1;#ff9bb6]
item_image[4.55,3.05;1,1;default:torch 4]
]] .. "tooltip[1.7,3.05;1,1;" .. F(S("Missing 1 Stick")) .. "]" ..
            "tooltip[4.55,3.05;1,1;" .. F(S("Unavailable result")) .. "]"
    end
    base = base .. [[
list[current_player;craft;0.45,1.8;3,3;]
label[4.12,3.55;→]
list[current_player;craftpreview;4.55,3.05;1,1;]
list[current_player;main;0.45,6.1;8,1;]
]]
    if missing then
        base = base .. [[
box[2.3,3.05;0.4,0.4;#78e2ed]
image_button[2.3,3.05;0.4,0.4;default_book.png;book_stick;;false;false;default_book.png]
]] .. "tooltip[book_stick;" .. F(S("View recipe")) .. "]"
    end
    return base
end

local function acquisition()
    return header .. "label[0.45,0.47;" .. F(S("Crafting")) .. "]" ..
        "label[0.45,1.42;" .. F(S("Stick")) .. "]" ..
        "box[0.45,2;1,1;#17232d]item_image[0.45,2;1,1;default:wood]" ..
        "label[1.78,2.5;→]box[2.45,2;1,1;#17232d]item_image[2.45,2;1,1;default:stick 4]" ..
        "button[0.45,6.1;2.5,0.9;back;" .. F(S("Back")) .. "]"
end

local function refresh(player)
    local state = sessions[player]
    player:set_inventory_formspec(state.view == "grid" and inventory(player) or acquisition())
end

core.register_on_joinplayer(function(player)
    player:set_physics_override({gravity = 0})
    local inv = player:get_inventory()
    inv:set_list("main", {"default:stick 5"})
    inv:set_list("craft", {"", "default:coal_lump"})
    sessions[player] = {view = "grid", selected = "default:torch", opens = 0, moves = 0, crafts = 0}
    core.after(0.3, function()
        if not sessions[player] then return end
        refresh(player)
        snapshot(player, "ready")
    end)
end)

core.register_on_player_receive_fields(function(player, formname, fields)
    if formname ~= "" then return end
    local state = sessions[player]
    if fields.book_stick then
        state.opens = state.opens + 1
        state.view = "default:stick"
        refresh(player)
        snapshot(player, "book")
    elseif fields.back then
        state.view = "grid"
        refresh(player)
        snapshot(player, "back")
    elseif fields.key_up then
        snapshot(player, "inspect")
    end
    return true
end)

core.register_on_player_inventory_action(function(player)
    local state = sessions[player]
    state.moves = state.moves + 1
    core.after(0, function()
        if sessions[player] == state then
            refresh(player)
            snapshot(player, "move")
        end
    end)
end)

core.register_on_craft(function(_, player)
    sessions[player].crafts = sessions[player].crafts + 1
    snapshot(player, "craft")
end)

core.register_on_leaveplayer(function(player)
    sessions[player] = nil
end)

-- Coal alone normally yields black dye in MTG. A virtual torch must never collect that result.
core.register_craft_predict(function(stack, player)
    local state = sessions[player]
    if state and stack:get_name() ~= state.selected then return ItemStack("") end
end)
