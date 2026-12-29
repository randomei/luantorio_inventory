-- Each manual recipe consumes one item per occupied position. A position
-- needs a single exact stack identity, even when it accepts a whole group.
local band = bit.band
local size = {[0] = 0}
for mask = 1, 511 do size[mask] = 1 + size[band(mask, mask - 1)] end

local function matches(name, selector)
    if selector:sub(1, 6) ~= "group:" then return name == selector end
    for group in selector:sub(7):gmatch("[^,]+") do
        if core.get_item_group(name, group) <= 0 then return false end
    end
    return true
end

-- Shapeless recipes can already occupy any cells. Match those cells to
-- distinct inputs, rerouting earlier matches if the next one has less choice.
local function shapeless(inputs, grid, conflicts)
    local taken, layout = {}, {}
    local function assign(slot, seen)
        for i, input in ipairs(inputs) do
            if not seen[i] and matches(grid[slot]:get_name(), input.name) then
                seen[i] = true
                if not taken[i] or assign(taken[i], seen) then
                    taken[i] = slot
                    return true
                end
            end
        end
    end
    for slot, stack in ipairs(grid) do
        if not stack:is_empty() and not assign(slot, {}) then conflicts[slot] = "extra" end
    end
    for i, slot in pairs(taken) do layout[slot] = inputs[i].name end
    local vacant = {}
    -- Place unresolved requirements over empty cells first. If the grid is
    -- blocked, a conflicting cell can also have a missing requirement.
    for pass = 1, 2 do
        for i = 1, 9 do
            if not layout[i] and (pass == 1) == grid[i]:is_empty() then vacant[#vacant + 1] = i end
        end
    end
    local next_slot = 1
    for i, input in ipairs(inputs) do
        if not taken[i] then
            layout[vacant[next_slot]] = input.name
            next_slot = next_slot + 1
        end
    end
    return layout
end

local function layout(row, grid, conflicts)
    if row.width == 0 then return shapeless(row.inputs, grid, conflicts) end
    local required = {}
    for _, input in ipairs(row.inputs) do
        local offset = input.slot - 1
        local slot = 1 + offset % row.width + 3 * math.floor(offset / row.width)
        if slot > 9 then return end
        required[slot] = input.name
    end
    for slot, stack in ipairs(grid) do
        if not stack:is_empty() then
            if not required[slot] then conflicts[slot] = "extra"
            elseif not matches(stack:get_name(), required[slot]) then conflicts[slot] = "incompatible" end
        end
    end
    return required
end

local function supplies(lists, required, conflicts)
    local empty_meta = ItemStack():get_meta()
    local pools, full, specific = {}, 0, 0
    for slot, selector in pairs(required) do
        full = full + 2^(slot - 1)
        if selector:sub(1, 6) ~= "group:" then specific = specific + 2^(slot - 1) end
    end
    local function include(stack, slot, in_grid)
        local unit = stack:peek_item()
        local pool
        for _, other in ipairs(pools) do
            if other.unit:equals(unit) then pool = other; break end
        end
        if not pool then
            local mask = 0
            for i, selector in pairs(required) do
                if matches(unit:get_name(), selector) then mask = mask + 2^(i - 1) end
            end
            if mask == 0 then return end
            pool = {unit = unit, mask = mask, grid = 0, held = 0, total = 0, main = {},
                limit = unit:get_stack_max(), plain = unit:get_wear() == 0 and unit:get_meta():equals(empty_meta)}
            pools[#pools + 1] = pool
        end
        pool.total = pool.total + stack:get_count()
        if in_grid then
            pool.grid = pool.grid + stack:get_count()
            pool.held = pool.held + 2^(slot - 1)
        else
            table.insert(pool.main, slot)
        end
    end
    for slot, stack in ipairs(lists.craft) do
        if not conflicts[slot] and not stack:is_empty() then include(stack, slot, true) end
    end
    for slot, stack in ipairs(lists.main) do
        if not stack:is_empty() then include(stack, slot, false) end
    end
    for _, pool in ipairs(pools) do
        -- Consume smaller stacks first to free as many destinations as possible.
        table.sort(pool.main, function(a, b)
            local ca, cb = lists.main[a]:get_count(), lists.main[b]:get_count()
            if ca ~= cb then return ca < cb end
            return a < b
        end)
    end
    return pools, full, specific
end

-- Change in occupied main slots for an exact quantity left in the grid.
-- Count only slots actually emptied, without compacting unrelated stacks.
local function space(pool, amount, main)
    local delta = amount - pool.grid
    if delta < 0 then
        local free = #pool.main * pool.limit - (pool.total - pool.grid)
        return math.max(0, math.ceil((-delta - free) / pool.limit))
    end
    local freed = 0
    for _, i in ipairs(pool.main) do
        delta = delta - main[i]:get_count()
        if delta < 0 then break end
        freed = freed + 1
    end
    return -freed
end

-- At most 512 subsets of the nine grid positions. Process each identity
-- once. A choice of k cells supports min(stack_max, floor(total / k))
-- crafts. For a fixed batch the cost instead minimizes main slots needed.
local function solve(pools, full, specific, fixed, constrained_main)
    local states = {[0] = {batch = fixed or 65535, cost = 0, preference = 0}}
    for _, pool in ipairs(pools) do
        local capacity, cost = {}, {}
        for k = 1, size[pool.mask] do
            capacity[k] = math.min(pool.limit, math.floor(pool.total / k))
            if constrained_main then
                cost[k] = space(pool, k * fixed, constrained_main) - space(pool, 0, constrained_main)
            end
        end
        -- Descending traversal prevents reusing this pool's newly made states.
        for mask = full - 1, 0, -1 do
            local prev = states[mask]
            if prev then
                local available = band(pool.mask, full - mask)
                local add = available
                while add > 0 do
                    local n = size[add]
                    local batch = math.min(prev.batch, capacity[n])
                    if batch >= (fixed or 1) then
                        local next_mask = mask + add
                        local old = states[next_mask]
                        local slots = prev.cost + (cost[n] or 0)
                        -- One retained position outweighs all nine plain-stack tie breaks.
                        local pref = prev.preference + 10 * size[band(add, pool.held)] + (pool.plain and n or 0)
                        if not old or batch > old.batch or (batch == old.batch and
                                (slots < old.cost or (slots == old.cost and pref > old.preference))) then
                            states[next_mask] = {batch = batch, cost = slots, preference = pref,
                                prev = prev, pool = pool, assigned = add}
                        end
                    end
                    add = band(add - 1, available)
                end
            end
        end
    end
    if states[full] then return states[full], full end
    -- For a partial placement, cover the largest number of positions.
    -- Break ties by retaining occupied cells, then by covering exact inputs.
    local best, score = 0, 0
    for mask = 1, full do
        if states[mask] then
            local retained = math.floor(states[mask].preference / 10)
            local priority = 10 * retained + size[band(mask, specific)]
            if size[mask] > size[best] or (size[mask] == size[best] and priority > score) then
                best, score = mask, priority
            end
        end
    end
    return states[best], best
end

local function fit_batch(pools, full, specific, main, result)
    local free, needed, occupied = 0, 0, 0
    for _, stack in ipairs(main) do if stack:is_empty() then free = free + 1 end end
    for _, pool in ipairs(pools) do
        needed = needed + space(pool, 0, main)
        occupied = occupied + size[pool.held]
    end
    -- Once a scarce ingredient sets the maximum, a smaller stack already
    -- on the grid may be just as good as a larger alternative in main.
    if occupied > math.floor(result.preference / 10) then
        result = solve(pools, full, specific, result.batch)
    end
    local used, part = needed, result
    while part.pool do
        local amount = size[part.assigned] * result.batch
        used = used + space(part.pool, amount, main) - space(part.pool, 0, main)
        part = part.prev
    end
    if used <= free then return result end

    -- Try more space-efficient assignments, largest first. For a fixed
    -- assignment smaller batches only leave more items to return. Only a
    -- new per-identity capacity can admit a different assignment.
    local candidates, amounts = {}, {}
    for _, pool in ipairs(pools) do
        for k = 1, size[pool.mask] do
            local n = math.min(pool.limit, math.floor(pool.total / k))
            if n > 0 and n <= result.batch then candidates[n] = true end
        end
    end
    for n in pairs(candidates) do amounts[#amounts + 1] = n end
    table.sort(amounts)
    for i = #amounts, 1, -1 do
        local choice = solve(pools, full, specific, amounts[i], main)
        if needed + choice.cost <= free then return choice end
    end
end

local function allocate(lists, required, conflicts, maximum)
    local pools, full, specific = supplies(lists, required, conflicts)
    local result, filled = solve(pools, full, specific, not maximum and 1)
    local missing = {}
    for slot, selector in pairs(required) do
        if band(filled, 2^(slot - 1)) == 0 then missing[slot] = {name = selector, count = 1} end
    end
    if maximum and filled == full and not next(conflicts) then
        result = fit_batch(pools, full, specific, lists.main, result)
    end
    return result, missing
end

-- Catalog availability only needs one unit per position. Stack identity
-- within a name cannot affect that test. There is no physical placement.
local function covers(masks, full, counts)
    local covered, sufficient, units = 0, 0, 0
    for name, mask in pairs(masks) do
        local count = counts[name]
        if count then
            covered = bit.bor(covered, mask)
            units = units + math.min(count, size[mask])
            if count >= size[mask] then sufficient = bit.bor(sufficient, mask) end
        end
    end
    -- Most recipes either have a missing input or can fill every cell
    -- without competing for a scarce ingredient. Only ambiguous cases
    -- need the same subset solver as physical placement.
    if sufficient == full then return true end
    if covered ~= full or units < size[full] then return false end
    local pools = {}
    for name, mask in pairs(masks) do
        if counts[name] then
            pools[#pools + 1] = {mask = mask, total = counts[name], limit = 1, held = 0}
        end
    end
    local _, filled = solve(pools, full, 0, 1)
    return filled == full
end

return {layout = layout, allocate = allocate, covers = covers}
