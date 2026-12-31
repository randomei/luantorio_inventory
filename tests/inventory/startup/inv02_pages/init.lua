-- Disposable MTG page provider. Inventory setup happens only on first connection.
local mode = core.settings:get("inv02_fixture")
assert(mode == "enabled" or mode == "disabled")
local enabled = mode == "enabled"
local S = core.get_translator("inv02_pages")
local api = rawget(_G, "luantorio_inventory")
assert(enabled == (api ~= nil))
assert(sfinv.enabled and sfinv.pages["sfinv:crafting"] and sfinv.pages["mtg_craftguide:craftguide"])
for _, name in ipairs({"3d_armor", "luantorio_offhand", "luantorio_character", "luantorio_character_mtg"}) do
    assert(not core.get_modpath(name))
end

local function log(p, event)
    core.log("action", "INV02 " .. p:get_player_name() .. " " .. event)
end

local function marker(p)
    return p:get_inventory_formspec():match("luantorio_inventory_view_%d+")
end

local function tool()
    local stack = ItemStack("default:pick_steel")
    stack:set_wear(1234)
    stack:get_meta():set_string("fixture", "saved")
    return stack
end

local function check_stacks(p)
    local inv = p:get_inventory()
    assert(inv:get_size("main") == 32)
    assert(inv:get_stack("main", 1):to_string() == "default:stick 5")
    assert(inv:get_stack("main", 2):equals(tool()))
    assert(inv:get_stack("craft", 1):to_string() == "default:coal_lump")
end

local function enter(self, p, c)
    c.enters = (c.enters or 0) + 1
    log(p, "enter " .. self.name .. " " .. c.enters)
end

local function leave(self, p, c)
    c.leaves = (c.leaves or 0) + 1
    log(p, "leave " .. self.name .. " " .. c.leaves)
end

-- Exercise the registered handler chain with cases a stock client cannot
-- deliberately send. A rejected submission must stop before any page callback.
local function reject(p, fields)
    local form = p:get_inventory_formspec()
    local c = sfinv.contexts[p:get_player_name()]
    local page, count, enters, leaves = c.page, c.count, c.enters, c.leaves
    for _, handler in ipairs(core.registered_on_player_receive_fields) do
        if handler(p, "", fields) then
            assert(p:get_inventory_formspec() == form and c.page == page and c.count == count)
            assert(c.enters == enters and c.leaves == leaves)
            return
        end
    end
    error("unhandled invalid submission")
end

local function check_guards(p, c)
    local token = assert(marker(p))
    for _, value in ipairs({"", "0", "3", "5", "-1", "2.5", "1e0", "01"}) do
        reject(p, {[token] = "1", sfinv_nav_tabs = value})
    end
    c.hidden = "inv02_pages:B"
    reject(p, {[token] = "1", sfinv_nav_tabs = "4"})
    c.hidden = nil
    c.nav[4] = "sfinv:crafting"
    reject(p, {[token] = "1", sfinv_nav_tabs = "4"})
    c.nav[4] = "inv02_pages:B"
    reject(p, {increment = "Count"})
    reject(p, {quit = "true", increment = "Count"})
    reject(p, {[token] = "2", increment = "Count"})
    reject(p, {[token] = "1", quit = "true", sfinv_nav_tabs = "4"})
    log(p, "invalid and hidden targets rejected")
end

local function receive(self, p, c, fields)
    for k in pairs(fields) do assert(not k:match("^luantorio_inventory_view_")) end
    assert(not fields.sfinv_nav_tabs and c.page == self.name)
    if fields.quit then
        if enabled then
            assert(c.last_render ~= marker(p))
            reject(p, {[c.last_render] = "1", increment = "Count"})
            log(p, "closed view rejected")
        end
        log(p, "close " .. c.page .. " " .. (c.count or 0))
    elseif fields.increment then
        local previous = marker(p)
        c.count = (c.count or 0) + 1
        log(p, "increment " .. c.page .. " " .. c.count)
        sfinv.set_player_inventory_formspec(p, c)
        if enabled then
            c.last_render = marker(p)
            assert(c.last_render ~= previous)
            reject(p, {[previous] = "1", increment = "Count"})
            if self.name == "inv02_pages:A" and c.count == 1 then check_guards(p, c) end
            if p:get_player_name() == "Guest" and c.count == 1 then
                local owner = assert(core.get_player_by_name("Owner"))
                local other = assert(sfinv.contexts.Owner)
                assert(other.page == "inv02_pages:A" and other.count == 2)
                reject(p, {[marker(owner)] = "1", increment = "Count"})
                reject(owner, {[marker(p)] = "1", sfinv_nav_tabs = "4"})
                reject(owner, {[marker(p)] = "1", [marker(owner)] = "1", increment = "Count"})
                sfinv.set_player_inventory_formspec(p, other)
                assert(marker(p) == c.last_render)
                log(p, "cross-player events and context rejected")
            end
        end
    elseif fields.arm then
        assert(api.after(p, 6, function() error("expired callback ran") end))
        core.after(6.2, function()
            local replacement = assert(core.get_player_by_name("Owner"))
            assert(replacement ~= p and sfinv.contexts.Owner ~= c)
            assert(sfinv.get_page(replacement) == "sfinv:crafting")
            log(replacement, "old callback cancelled")
        end)
        log(p, "armed")
    end
end

local function render(self, p, c)
    return sfinv.make_formspec(p, c,
        "label[0.4,0.5;" .. self.title .. "]button[0.4,1.3;3,1;increment;" ..
        core.formspec_escape(S("Count @1", c.count or 0)) .. "]button[4,1.3;3,1;arm;" ..
        core.formspec_escape(S("Schedule")) .. "]", true)
end

for _, id in ipairs({"A", "B"}) do
    sfinv.register_page("inv02_pages:" .. id, {
        title = id, get = render, on_enter = enter, on_leave = leave, on_player_receive_fields = receive,
        is_in_nav = function(self, p, c) return c.hidden ~= self.name end,
    })
end

local old_marker
core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity = 0})
    local name = p:get_player_name()
    local c = assert(sfinv.contexts[name])
    assert(c.page == "sfinv:crafting" and not c.count and not c.enters)
    assert(enabled == (marker(p) ~= nil))
    if enabled and not (name == "Owner" and old_marker) then
        local inv = p:get_inventory()
        inv:set_list("main", {"default:stick 5", tool()})
        inv:set_list("craft", {"default:coal_lump"})
    end
    check_stacks(p)
    log(p, "ready " .. table.concat(c.nav, ",") .. " stacks intact")
    if enabled then
        local token = assert(marker(p))
        reject(p, {[token] = "1", sfinv_nav_tabs = "3"})
        reject(p, {[token] = "1", luantorio_inventory_mod_3 = "A"})
        reject(p, {[token] = "1", luantorio_inventory_tab_5 = "Unknown"})
        reject(p, {[token] = "1", luantorio_inventory_tab_2 = "Crafting", luantorio_inventory_tab_3 = "Settings"})
        reject(p, {[token] = "1", luantorio_inventory_tab_2 = "Crafting", quit = "true"})
        local pick = assert(p:get_inventory_formspec():match("luantorio_inventory_catalog_pick_%d+"))
        reject(p, {[token] = "1", [pick] = "true", luantorio_inventory_tab_2 = "Crafting"})
        if name == "Guest" then
            local owner = assert(core.get_player_by_name("Owner"))
            reject(p, {[marker(owner)] = "1", [pick] = "true"})
            log(p, "cross-player catalog click rejected")
        end
        log(p, "invalid workspace links rejected")
        if name == "Owner" and old_marker then
            reject(p, {[old_marker] = "1", sfinv_nav_tabs = "3"})
            log(p, "previous connection rejected")
        end
        assert(api.after(p, 0, function(live)
            assert(live == p)
            log(p, "live callback")
        end))
    end
end)

core.register_on_leaveplayer(function(p)
    if enabled and p:get_player_name() == "Owner" then old_marker = assert(marker(p)) end
    if enabled then
        assert(not api.after(p, 0, function() error("callback scheduled after leave") end))
        assert(not sfinv.contexts[p:get_player_name()])
    end
    log(p, "left")
end)

core.register_on_player_inventory_action(function(p, action, inv, info)
    if not enabled and action == "move" then
        assert(info.from_list == "main" and info.to_list == "main")
        assert(inv:get_stack("main", 3):equals(tool()) and inv:get_stack("main", 2):is_empty())
        log(p, "native move with wear and metadata")
    end
end)
