-- Compare the catalog shortcut against assigning one supplied unit at a time.
local covers = dofile("allocation.lua").covers
local function possible(slot, masks, counts)
    if slot == 0 then return true end
    for name, mask in pairs(masks) do
        if counts[name] > 0 and bit.band(mask, 2^(slot-1)) ~= 0 then
            counts[name] = counts[name] - 1
            local ok = possible(slot-1, masks, counts)
            counts[name] = counts[name] + 1
            if ok then return true end
        end
    end
    return false
end

local runs = 0
local function check(n, masks, counts)
    local available = {}
    for id, count in pairs(counts) do if count > 0 then available[id] = count end end
    assert(covers(masks, 2^n-1, available) == possible(n, masks, counts))
    runs = runs + 1
end
for mask=0,511 do
    local masks = {bit.band(mask, 7), bit.band(bit.rshift(mask, 3), 7), bit.rshift(mask, 6)}
    for a=0,3 do
        for b=0,3 do
            for c=0,3 do check(3, masks, {a,b,c}) end
        end
    end
end
math.randomseed(16)
for n=4,9 do
    for i=1,300 do
        local masks, counts = {}, {}
        for j=1,4 do
            masks[j], counts[j] = math.random(1,2^n-1), math.random(0,n)
        end
        check(n, masks, counts)
    end
end
print("PASS", runs, "ingredient allocations including overlapping groups")
