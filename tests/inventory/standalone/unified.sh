#!/usr/bin/env bash
# Server-only compatibility check for the alternative inventory provider.
set -euo pipefail
repo=$(cd "$(dirname "$0")/../../../../luantorio" && pwd)
root=$(mktemp -d)
echo "Output $root"
export LUANTI_USER_PATH="$root/server"
mods="$root/world/worldmods"
mkdir -p "$LUANTI_USER_PATH/games" "$mods/inv20_probe"
ln -s "${MTG_PATH:-$HOME/.minetest/games/minetest_game}" "$LUANTI_USER_PATH/games/minetest_game"
ln -s "$repo" "$mods/luantorio"
ln -s "${UNIFIED_INVENTORY_PATH:-$repo/../unified_inventory}" "$mods/unified_inventory"
printf '%s\n' 'gameid = minetest' 'backend = sqlite3' 'mod_storage_backend = sqlite3' \
    'auth_backend = sqlite3' 'player_backend = sqlite3' > "$root/world/world.mt"
printf '%s\n' 'bind_address = 127.0.0.1' 'server_announce = false' 'mg_name = singlenode' > "$root/config"
printf '%s\n' 'name = inv20_probe' 'depends = luantorio, unified_inventory' > "$mods/inv20_probe/mod.conf"
cat > "$mods/inv20_probe/init.lua" <<'LUA'
core.register_on_mods_loaded(function()
    core.after(1, function()
        assert(not core.get_modpath("luantorio_inventory"))
        local families = {}
        for id in pairs(unified_inventory.registered_craft_types) do
            local family = id:match("^luantorio_([a-z]+)")
            if family then families[family] = true end
        end
        local list = {}
        for name in pairs(families) do list[#list+1] = name end
        table.sort(list)
        assert(#list == 13, table.concat(list, ", "))
        core.log("action", "INV20 PASS Unified Inventory alone with Luantorio, " .. table.concat(list, ", "))
        core.request_shutdown("Test complete", false, 0)
    end)
end)
LUA
timeout 30s luantiserver --world "$root/world" --config "$root/config" \
    --port "${LUANTI_TEST_PORT:-32765}" --logfile "" --color never > "$root/server.log" 2>&1
grep 'INV20 PASS' "$root/server.log"
echo COMPLETE
