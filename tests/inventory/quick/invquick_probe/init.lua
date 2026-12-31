assert(core.settings:get_bool("invquick_disposable_world"))
local inv = luantorio_inventory
local phase, calls = 0, 0
local function log(s) core.log("action", "INVQUICK " .. s) end
local function has(form, id)
    return form:find("luantorio_inventory_quick_" .. id .. ";", 1, true) ~= nil
end
local function submit(player, fields)
    for _, handler in ipairs(core.registered_on_player_receive_fields) do
        if handler(player, "", fields) then return end
    end
    error("unhandled quick access action")
end

local def = {
    icon="default_apple.png", tooltip="Demo",
    visible=function() return phase == 4 end,
    active=function() return calls > 0 end,
    on_click=function(_, active)
        assert(not active)
        calls = calls + 1
    end,
}
inv.register_quick_access("invquick_probe:apple", def)
for i = 1, 13 do
    inv.register_quick_access("invquick_probe:extra_" .. i, {
        icon="default_apple.png", tooltip="Extra " .. i,
        visible=function() return phase == 6 end,
        on_click=function() calls = calls + i end,
    })
end
assert(not pcall(inv.register_quick_access, "invquick_probe:apple", def))
assert(not pcall(inv.register_quick_access, "bad", {}))
core.register_on_joinplayer(function(p)
    assert(not pcall(inv.register_quick_access, "late", def))
    phase, calls = 0, 0
    p:set_physics_override({gravity=0})
    core.set_timeofday(.5)
    log("ready " .. p:get_player_name())
end)
core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    local name = p:get_player_name()
    local form = p:get_inventory_formspec()
    local marker = assert(form:match("luantorio_inventory_view_%d+"))
    local gift, sun = "luantorio_inventory_quick_1", "luantorio_inventory_quick_2"
    if fields.key_down then
        phase = phase + 1
        if phase == 1 then
            submit(p, {[marker]="1",[gift]="true"})
            submit(p, {[marker]="1",[sun]="true"})
            assert(not core.get_player_privs(name).give and core.get_timeofday() == .5)
            core.change_player_privs(name, {privs=true})
        elseif phase == 2 then
            core.change_player_privs(name, {privs=false, settime=true})
            submit(p, {[marker]="1",[gift]="true"})
            assert(not core.get_player_privs(name).give)
        elseif phase == 3 then
            core.change_player_privs(name, {privs=true})
        elseif phase == 4 then
            submit(p, {[marker]="1",[gift]="true",[sun]="true"})
            assert(not core.get_player_privs(name).give and core.get_timeofday() == .25)
            core.set_timeofday(.5)
            core.change_player_privs(name, {settime=false})
            submit(p, {[marker]="1",[sun]="true"})
            assert(core.get_timeofday() == .5)
            sfinv.set_player_inventory_formspec(p)
            submit(p, {[marker]="1",[gift]="true"})
            assert(not core.get_player_privs(name).give)
        elseif phase == 5 then
            core.change_player_privs(name, {privs=false})
        elseif phase == 6 then
            sfinv.set_player_inventory_formspec(p)
        elseif phase == 7 then
            core.change_player_privs(name, {privs=true})
        elseif phase == 8 then
            core.change_player_privs(name, {give=true})
            submit(p, {[marker]="1",[gift]="true"})
            assert(core.get_player_privs(name).give)
            core.change_player_privs(name, {give=false, privs=false})
        end
        return true
    end
    if not fields.key_up then return end
    local privs = core.get_player_privs(name)
    assert(privs.interact and p:get_inventory():is_empty("craft"))
    log("sample " .. core.write_json({user=name, gift=has(form,1), sun=has(form,2), demo=has(form,3),
        more=has(form,"more"), last=has(form,16),
        give=privs.give or false, time=math.floor(core.get_timeofday()*24000+.5), calls=calls}))
    return true
end)
