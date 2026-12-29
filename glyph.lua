-- Texture names for the workspace. Mirror a single chevron for both directions.
return function(name)
    if name == "prev" then return "luantorio_inventory_next.png^[transformFX" end
    return "luantorio_inventory_" .. name .. ".png"
end
