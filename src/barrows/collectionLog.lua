-- Caches the active character's Barrows collection log and refreshes it on variable updates.
local catalog = require("src/barrows/collectionLogItems")
local collectionLog = {}

local items, counters, indicesByVariable = {}, {}, {}

-- Associate an item with a VarBit or its packed base variable.
local function track(variable, index)
    local indices = indicesByVariable[variable.id]
    if not indices then
        indices = {}
        indicesByVariable[variable.id] = indices
    end
    indices[#indices + 1] = index
end

for index, item in ipairs(catalog) do
    items[index] = { id = item.id }
    local counter = var.VarPlayer["ITEMLOG_ITEM_BARROWS_" .. item.counter]
    if counter then
        counters[index] = counter
        track(counter, index)
        -- A transmission can identify the packed base variable shared by several items.
        local base = counter.baseVar
        if base then track(base, index) end
    end
end

-- Read the extracted VarBit count. A nil result means the game data is unavailable.
local function readCount(counter)
    local count = counter and math.tointeger(counter.value)
    if count and count >= 0 then return count end
end

-- Seed the cache once when a character loads and clear it on logout.
function collectionLog.reset(characterLoaded)
    for index, item in ipairs(items) do
        item.count = characterLoaded and readCount(counters[index]) or nil
    end
end

-- Refresh only the counters associated with this transmission and report a cache change.
function collectionLog.onVarTransmit(variable)
    if variable.typeName ~= "VarPlayer" then return false end
    local indices = indicesByVariable[variable.id]
    if not indices then return false end

    local changed = false
    for _, index in ipairs(indices) do
        local count = readCount(counters[index])
        local item = items[index]
        if count ~= item.count then
            item.count = count
            changed = true
        end
    end
    return changed
end

-- Return the cached items and progress for display. Callers must treat items as read-only.
function collectionLog.snapshot()
    local collected, available = 0, 0
    for _, item in ipairs(items) do
        local count = item.count
        if count ~= nil then
            available = available + 1
            if count > 0 then collected = collected + 1 end
        end
    end
    return items, collected, available
end

return collectionLog
