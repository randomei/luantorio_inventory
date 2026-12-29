-- Only opt in the mineral deposits. Mapgen also registers dirt, sand and clay.
return function(api)
    if not core.get_modpath("default") then return end
    for _, mineral in ipairs({"coal", "iron", "copper", "tin", "gold", "mese", "diamond"}) do
        api.register_ore_info("default:stone_with_" .. mineral)
    end
    api.register_ore_info("default:mese")
end
