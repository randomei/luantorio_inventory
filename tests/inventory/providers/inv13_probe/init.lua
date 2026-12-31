assert(core.settings:get_bool("inv13_disposable_world"), "Use providers/run.sh")
local S = core.get_translator("inv13_probe")
local F = core.formspec_escape
local prefix, mods = "inv13_probe:", "luantorio_inventory:mods"
local hand, armor_page = "luantorio_offhand:settings", "3d_armor:armor"
local key = "luantorio_offhand:shortcut"
local context, working, grid, tool, helmet
local events, guards, calls = {}, {}, 0
local function log(s) core.log("action", "INV13 " .. s) end

local function event(self, p, c, kind)
    assert(c == context and c.page == self.name and sfinv.get_page(p) == self.name)
    local label = kind .. " " .. self.name:sub(#prefix + 1)
    events[#events + 1] = label
    log(label)
end

local function render(self, p, c)
    assert(c == context and c.active == self.name)
    local label = F(S("Count @1", c.count or 0))
    if self.name == prefix .. "wide" then
        return "formspec_version[6]size[12,5]label[0.5,0.65;" .. self.title .. "]" ..
            "button[8,1;3,0.85;increment;" .. label .. "]list[current_player;main;0.5,3;8,1;]"
    end
    return sfinv.make_formspec(p, c, "label[0.3,0.4;" .. F(S("Test [A;B]")) .. "]" ..
        "button[0.3,1;3,1;increment;" .. label .. "]dropdown[0.3,2.4;4,0.8;choice;A,B;1;true]", self.name == prefix .. "second")
end

local titles = {first = S("Counter"), second = S("Details"), wide = S("Wide view"), hidden = S("Hidden")}
for _, id in ipairs({"first", "second", "wide", "hidden"}) do
    sfinv.register_page(prefix .. id, {
        title = titles[id], get = render,
        is_in_nav = function(self, _, c) return self.name ~= prefix .. "hidden" and self.name ~= c.hide end,
        on_enter = function(self, p, c)
            assert(not c.active)
            c.active = self.name
            event(self, p, c, "enter")
        end,
        on_leave = function(self, p, c)
            assert(c.active == self.name)
            c.active = nil
            event(self, p, c, "leave")
        end,
        on_player_receive_fields = function(self, p, c, fields)
            assert(not fields.luantorio_inventory_catalog_query and not fields.sfinv_nav_tabs)
            if fields.quit then return end
            calls = calls + 1
            assert(fields.increment and c.active == self.name)
            if self.name ~= prefix .. "wide" then assert(fields.choice == "1") end
            event(self, p, c, "click")
            c.count = (c.count or 0) + 1
            sfinv.set_player_inventory_formspec(p, c)
            return true
        end,
    })
end
sfinv.register_page("empty_demo:never", {
    title = S("Hidden"), get = function() error("hidden page rendered") end,
    is_in_nav = function() return false end,
})

core.register_on_newplayer(function(p)
    local privs = core.get_player_privs(p:get_player_name())
    privs.creative = true
    core.set_player_privs(p:get_player_name(), privs)
end)

core.register_on_joinplayer(function(p)
    p:set_physics_override({gravity = 0})
    local inv = p:get_inventory()
    context = sfinv.contexts[p:get_player_name()]
    tool = ItemStack("default:pick_steel 1 1732")
    tool:get_meta():set_string("serial", "pick")
    helmet = ItemStack("3d_armor:helmet_steel 1 3456")
    helmet:get_meta():set_string("serial", "helm")
    inv:set_list("main", {tool, helmet, "default:coal_lump", "default:stick"})
    local id = luantorio_inventory.recipes.acquisitions("default:torch")[1]
    assert(assert(luantorio_inventory.stage(p, "select", id))())
    working = assert(context.luantorio_inventory_working)
    grid = inv:get_list("craft")
    sfinv.set_player_inventory_formspec(p)
    log("ready " .. p:get_player_name())
end)

local function dispatch(p, fields)
    for _, handler in ipairs(core.registered_on_player_receive_fields) do
        if handler(p, "", fields) then return end
    end
    error("unhandled test action")
end

local function check_guards(p, form, marker)
    local c = context
    if guards[c.page] then return end
    guards[c.page] = true
    if c.page == mods then
        local i = table.indexof(c.nav, prefix .. "second")
        assert(i > 0)
        local button = "luantorio_inventory_mod_" .. i
        c.hide = c.nav[i]
        dispatch(p, {[marker]="1", [button]="true"})
        c.hide = nil
        local old = c.nav[i]
        c.nav[i] = hand
        dispatch(p, {[marker]="1", [button]="true"})
        c.nav[i] = old
        dispatch(p, {[marker]="1", luantorio_inventory_mod_2="true", luantorio_inventory_tab_2="true"})
        assert(c.page == mods and form == p:get_inventory_formspec())
        log("PASS hidden, remapped and mixed targets rejected")
    elseif c.page == prefix .. "wide" then
        local before, previous = calls, p:get_meta():get_string(key)
        dispatch(p, {[marker]="1", luantorio_inventory_catalog_clear="true", offhand_shortcut="6", increment="true"})
        assert(calls == before and p:get_meta():get_string(key) == previous and p:get_inventory_formspec() == form)
        log("PASS standalone rejected unrendered catalog action")
    elseif c.page == hand or c.page == prefix .. "first" then
        local page, before, previous = c.page, calls, p:get_meta():get_string(key)
        dispatch(p, {[marker]="1", luantorio_inventory_catalog_search="true",
            luantorio_inventory_catalog_query="torch", offhand_shortcut="6", offhand_swap="true",
            increment="true", choice="2"})
        assert(c.page == page and c.luantorio_inventory_catalog.query == "torch")
        assert(calls == before and p:get_meta():get_string(key) == previous)
        assert(form ~= p:get_inventory_formspec() and p:get_inventory():get_stack("main", 1):equals(tool))
        dispatch(p, {[marker]="1", luantorio_inventory_return="true"})
        assert(c.page == page)
        log("PASS catalog isolated provider fields and retired marker " .. page)
    end
end

core.register_on_player_receive_fields(function(p, formname, fields)
    if formname ~= "" then return end
    if fields.key_down then
        local form = p:get_inventory_formspec()
        check_guards(p, form, assert(form:match("luantorio_inventory_view_%d+")))
        return true
    end
    if not fields.key_up then return end
    local c, inv = context, p:get_inventory()
    assert(c == sfinv.contexts[p:get_player_name()] and c.luantorio_inventory_working == working)
    assert(working.mode == "ordinary" and inv:get_stack("craftpreview", 1):get_name() == "default:torch")
    for i, stack in ipairs(grid) do assert(inv:get_stack("craft", i):equals(stack)) end
    local form = p:get_inventory_formspec()
    local cat, shown = c.luantorio_inventory_catalog, form:find("luantorio_inventory_catalog_query", 1, true)
    assert((shown ~= nil) == (c.page ~= prefix .. "wide"))
    assert(not form:find("sfinv_nav_tabs", 1, true))
    local wants_main = c.page ~= mods and c.page ~= prefix .. "first" and c.page ~= "luantorio_inventory:crafting"
    assert((form:find("list[current_player;main;", 1, true) ~= nil) == wants_main)
    if c.page == prefix .. "first" then
        assert(not form:find("list[", 1, true) and not form:find("gui_hb_bg.png", 1, true))
    end
    local rows = {}
    if c.page == mods then
        for y, i in form:gmatch("container%[0,(%d+)%].-;luantorio_inventory_mod_(%d+);") do
            rows[c.nav[tonumber(i)]] = tonumber(y)
        end
        for _, name in ipairs({"mtg_craftguide:craftguide", "creative:all", "creative:nodes",
                "creative:tools", "creative:craftitems"}) do
            assert(table.indexof(c.nav, name) > 0 and not rows[name], name)
        end
        local n = 0
        for _ in pairs(rows) do n = n + 1 end
        assert(n == 5 and rows[hand] and rows[armor_page] and rows[prefix.."first"] and
            rows[prefix.."second"] and rows[prefix.."wide"])
        assert(not form:find("Empty Demo", 1, true))
    end
    local detached = core.get_inventory({type = "detached", name = p:get_player_name() .. "_armor"})
    local equipped = detached:get_stack("armor", 1)
    local off = inv:get_stack("luantorio_offhand", 1)
    assert(off:is_empty() and inv:get_stack("main", 1):equals(tool) or
        off:equals(tool) and inv:get_stack("main", 1):is_empty())
    assert(equipped:is_empty() and inv:get_stack("main", 2):equals(helmet) or
        equipped:equals(helmet) and inv:get_stack("main", 2):is_empty())
    local shown_items = {}
    for item in form:gmatch("item_image_button%[[^;]+;[^;]+;([^;]+);luantorio_inventory_catalog_pick_%d+;") do
        shown_items[#shown_items+1] = item
    end
    log("sample " .. core.write_json({user=p:get_player_name(), tab=c.page, query=cat.query,
        selected=cat.selected, category=cat.category, page=cat.page, shown=shown_items,
        current=c.luantorio_inventory_provider, directory=rows, events=events, calls=calls,
        count=c.count or 0, off=not off:is_empty(), armor=not equipped:is_empty(),
        shortcut=p:get_meta():get_string(key), marker=form:match("luantorio_inventory_view_%d+")}))
    return true
end)
