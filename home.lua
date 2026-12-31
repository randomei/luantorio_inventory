local S = core.get_translator("luantorio_inventory")
local F = core.formspec_escape
local privs = {home = true}

local function home(player, replace)
    if not core.check_player_privs(player, privs) then return end
    local name = player:get_player_name()
    if replace or sethome.get(name) == nil then
        if sethome.set(name, player:get_pos()) then
            core.chat_send_player(name, S("Home set!"))
            return
        end
    elseif sethome.go(name) then
        core.chat_send_player(name, S("Teleported home!"))
        return
    end
    core.chat_send_player(name, S("Home is unavailable."))
end

sfinv.register_page("luantorio_inventory:home", {
    title = S("Home"),
    is_in_nav = function(_, player)
        return core.check_player_privs(player, privs)
    end,
    get = function(_, player, context)
        local body = ("button[0.2,0.5;3.7,1;li_home;%s]" ..
            "button[3.9,0.5;3.7,1;li_set_home;%s]"):format(F(S("Home")), F(S("Set Home")))
        return sfinv.make_formspec(player, context, body, false)
    end,
    on_player_receive_fields = function(_, player, context, fields)
        if fields.quit or (not fields.li_home) == (not fields.li_set_home) then return end
        home(player, fields.li_set_home)
    end,
})

return {
    icon = "luantorio_inventory_home.png",
    privs = privs,
    tooltip = function(player)
        return sethome.get(player:get_player_name()) and S("Home") or S("Set Home")
    end,
    on_click = function(player) home(player, false) end,
}
