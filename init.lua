local S = core.get_translator("luantorio_inventory")
local conflicts = {}
for _, name in ipairs({"unified_inventory", "i3"}) do
    if core.get_modpath(name) then
        conflicts[#conflicts + 1] = name
    end
end
if #conflicts > 0 then
    local message = S("luantorio_inventory conflicts with @1. Enable only one inventory replacement.",
        table.concat(conflicts, ", "))
    error(core.get_translated_string("en", message))
end

local workspace = dofile(core.get_modpath("luantorio_inventory") .. "/workspace.lua")
local stage = dofile(core.get_modpath("luantorio_inventory") .. "/grid.lua")
local sessions = {}
local serial = 0
local prefix = "luantorio_inventory_view_"

local function current(player)
    if not player or not player:is_player() then return end
    local session = sessions[player:get_player_name()]
    if session and session.player == player then return session end
end

-- A native sink stays empty, even when two players discard items at once.
-- Luanti applies the source inventory's permissions and removes the allowed count.
local trash = core.create_detached_inventory("luantorio_inventory_trash", {
    allow_put = function(_, list, index, _, player)
        local session = current(player)
        local view = session and session.view
        if list ~= "main" or index ~= 1 or not view or view.page ~= "sfinv:crafting"
            or session.grid_busy or view.context ~= sfinv.contexts[player:get_player_name()]
            or view.context.page ~= view.page then return 0 end
        return -1
    end,
    allow_move = function() return 0 end,
    allow_take = function() return 0 end,
})
trash:set_size("main", 1)

-- SFINV publishes the initial inventory from its own join callback, before ours
-- would run. Bind the session at publication, never from a client submission.
local function publish(session, context, form, links, framed)
    serial = serial + 1
    local marker = prefix .. serial
    local view = {
        marker = marker, context = context, page = context.page, grid_revision = session.grid_revision,
        links = links, catalog = framed and context.luantorio_inventory_catalog,
        book = context.page == workspace.book.page and context.luantorio_inventory_book_actions,
        equipment = context.page == "sfinv:crafting" and context.luantorio_inventory_equipment,
        quick = context.page == "sfinv:crafting" and context.luantorio_inventory_quick,
        guide = context.page == "sfinv:crafting" and context.luantorio_inventory_guide,
        preparation = (context.page == "sfinv:crafting" or context.page == workspace.book.page)
            and context.luantorio_inventory_preparation,
        nav = table.copy(context.nav or {}), form = form,
    }
    -- A single-frame image submits its frame on inventory events without taking
    -- keyboard focus. The marker identifies this render, not an item or permission.
    session.view = view
    session.player:set_inventory_formspec(form ..
        "animated_image[-1,-1;0.1,0.1;" .. marker .. ";blank.png;1;1000]")
end

function sfinv.set_player_inventory_formspec(player, context)
    if not player:is_player() then return end
    local name = player:get_player_name()
    if core.get_player_by_name(name) ~= player then return end
    local active = sfinv.get_or_create_context(player)
    if context and context ~= active then return end
    local session = current(player)
    if not session then
        session = {player = player, jobs = {}}
        sessions[name] = session
    end
    local form = sfinv.get_formspec(player, active)
    publish(session, active, workspace.wrap(player, active, form))
end

local function receive(player, formname, fields)
    if formname ~= "" then return false end
    local session = current(player)
    local view = session and session.view
    if not view then return true end
    -- Escape sends only quit, unlike a button_exit submission. Never exempt
    -- a markerless close carrying additional actions.
    local cancel = fields.quit == "true" and next(fields) == "quit" and not next(fields, "quit")
    if not cancel and fields[view.marker] ~= "1" then return true end
    local context = sfinv.contexts[player:get_player_name()]
    if context ~= view.context or context.page ~= view.page then return true end

    fields[view.marker] = nil
    for key in pairs(fields) do
        if key:sub(1, #prefix) == prefix then return true end
    end

    -- Standalone forms have no catalog. Discard invented catalog events
    -- before any automatically submitted values reach global handlers.
    if not view.catalog then
        if fields.key_enter_field == "luantorio_inventory_catalog_query" then return true end
        for key in pairs(fields) do
            if key:match("^luantorio_inventory_catalog_") then return true end
        end
    end

    local control
    for key in pairs(fields) do
        if key == "luantorio_inventory_clear" or key:match("^luantorio_inventory_grid_")
            or key:match("^luantorio_inventory_prepare_") or key:match("^luantorio_inventory_quick_") then
            if control then return true end
            control = key
        end
    end
    if control then
        if view.grid_revision ~= session.grid_revision or session.grid_busy then return true end
        for key in pairs(fields) do
            if key ~= control and key ~= "luantorio_inventory_catalog_query" then return true end
        end
        if control:match("^luantorio_inventory_quick_") then
            if workspace.quick.receive(player, view, control) and current(player) == session
                    and session.view == view and context.page == view.page then
                sfinv.set_player_inventory_formspec(player, context)
            end
            return true
        end
        if control:match("^luantorio_inventory_prepare_") then
            workspace.preparation.receive(player, view, control)
            return true
        end
        if not view.guide then return true end
        if control ~= "luantorio_inventory_clear" then
            workspace.guided.receive(player, view, control)
            return true
        end
        context.luantorio_inventory_notice = nil
        local commit = luantorio_inventory.stage(player, "clear")
        if commit then commit() end
        -- Retire this click even on veto. An observer may already have published a new view.
        if current(player) == session and session.view == view and not session.grid_busy then
            sfinv.set_player_inventory_formspec(player, context)
        end
        return true
    end

    local target = workspace.navigation(player, view, fields)
    local key
    if view.catalog then key = workspace.book.action(fields) end
    if workspace.catalog.receive(player, view, fields, target ~= nil or key ~= nil or session.grid_busy,
        workspace.guided.pick) then return true end
    if key ~= nil then
        if key and not fields.quit and target == nil then workspace.book.receive(player, view, key) end
        return true
    end
    if target ~= nil then
        -- Consume navigation here. A tab click can also submit a provider's inputs.
        if target and target ~= view.page then sfinv.set_page(player, target) end
        return true
    end

    -- An embedded provider receives its own fields through the normal chain.
    -- The catalog search box also submits its value on every provider click.
    fields.luantorio_inventory_catalog_query = nil
    if not workspace.pages[view.page] then
        local page = sfinv.pages[view.page]
        if not page or (page.is_in_nav and not page:is_in_nav(player, context)) then return true end
    end
    if fields.quit then
        -- Reopening has no server callback. Retire this marker without re-entering
        -- the page, then allow its original close handler to run.
        publish(session, context, view.form, view.links, view.catalog)
    end
    -- MTG owns dispatch to the active page. Never invoke its field handler twice.
    return false
end

core.register_on_mods_loaded(function()
    -- Receive-fields handlers run newest first, ahead of ordinary page providers.
    core.register_on_player_receive_fields(receive)
end)

core.register_on_player_inventory_action(function(player, action, inv, info)
    local session = current(player)
    if not session or not session.view then return end
    session.view.context.luantorio_inventory_check = true
    if info.from_list == "craftresult" or info.from_list == "luantorio_offhand"
        or info.to_list == "luantorio_offhand" or action ~= "move" then
        -- Shift can transfer a result or equipment before button release.
        -- Transfers to and from detached armor report take or put.
        -- Let the client finish its native mouse gesture before redrawing.
        session.view.settle = .12
    end
end)

-- Privilege callbacks can run twice and during an auth update. Refresh once
-- after the callbacks finish, respecting the native crafting cursor guard.
local function privileges_changed(name)
    local session = sessions[name]
    if session and session.view and session.view.quick then
        session.view.quick_dirty = true
    end
end
core.register_on_priv_grant(privileges_changed)
core.register_on_priv_revoke(privileges_changed)

-- A main-only change from another mod's set_stack triggers neither player
-- actions nor prediction. Check those snapshots periodically as a fallback.
local elapsed = 0
core.register_globalstep(function(dt)
    elapsed = elapsed + dt
    local poll = elapsed >= .35
    if poll then elapsed = 0 end
    for _, session in pairs(sessions) do
        local view = session.view
        if view and view.settle and view.settle > 0 then
            view.settle = view.settle - dt
        elseif view and (view.preparation or (view.catalog and view.catalog.mode ~= "all"))
            and (poll or view.context.luantorio_inventory_check or view.quick_dirty)
            and not session.grid_busy and view.page == view.context.page then
            view.context.luantorio_inventory_check = nil
            local player = session.player
            local inv = player:get_inventory()
            local preview = view.guide and view.guide.preview
            -- Rebuilding the form with a native result on the cursor can
            -- swallow the first placement click on Luanti 5.18.1.
            if (not view.guide or inv:is_empty("craftresult")) and
                (workspace.quick.changed(player, view) or view.grid_revision ~= session.grid_revision
                or workspace.preparation.changed(player, view)
                or workspace.catalog.changed(inv, view)
                or (view.equipment and workspace.equipment.changed(player, view.equipment))
                or (preview and not preview:equals(inv:get_stack("craftpreview", 1)))) then
                sfinv.set_player_inventory_formspec(player, view.context)
            end
        end
    end
end)

local path = core.get_modpath("luantorio_inventory")
luantorio_inventory = dofile(path .. "/recipes.lua")
luantorio_inventory.register_quick_access = workspace.quick.register
luantorio_inventory.register_filter = workspace.catalog.register_filter
luantorio_inventory.register_category = workspace.catalog.register_filter
luantorio_inventory.register_classifier = workspace.catalog.register_classifier
luantorio_inventory.plan = dofile(path .. "/planner.lua")

function luantorio_inventory.stage(player, action, recipe)
    return stage(current, player, action, recipe)
end

function luantorio_inventory.after(player, delay, callback)
    local session = current(player)
    if not session or type(callback) ~= "function" then return false end
    local job
    job = core.after(delay, function()
        session.jobs[job] = nil
        if current(player) == session then callback(player) end
    end)
    session.jobs[job] = true
    return true
end

core.register_on_leaveplayer(function(player)
    local name = player:get_player_name()
    local session = sessions[name]
    if not session or session.player ~= player then return end
    sessions[name] = nil
    session.view = nil
    for job in pairs(session.jobs) do job:cancel() end
end)

dofile(core.get_modpath("luantorio_inventory") .. "/completion.lua")(current, stage)
