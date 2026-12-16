-- Caches the active character's Barrows collection log and refreshes it on variable updates.
local catalog = require("src/barrows/collectionLogItems").items
local lootHistory = require("src/barrows/lootHistory")
local collectionLog = {}

local items, sections, counters, indicesByVariable = {}, {}, {}, {}

-- Associate an item with a VarBit or its packed base variable.
local function track(variable, index)
    local indices = indicesByVariable[variable.id]
    if not indices then
        indices = {}
        indicesByVariable[variable.id] = indices
    end
    indices[#indices + 1] = index
end

local section
for index, item in ipairs(catalog) do
    if item.section then
        section = { title = item.section, items = {} }
        sections[#sections + 1] = section
    end
    local entry = { id = item.id, recorded = item.recorded }
    items[index] = entry
    section.items[#section.items + 1] = entry
    local counter = item.counter and var.VarPlayer["ITEMLOG_ITEM_BARROWS_" .. item.counter]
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

-- Return display sections and official progress, with the trophy count from
-- current and cleared chest history. Treat the returned item records as read-only.
function collectionLog.snapshot(runs, clearedTrophyCount)
    local total, collected, available = 0, 0, 0
    for _, item in ipairs(items) do
        if item.recorded then
            item.count = clearedTrophyCount + lootHistory.countTrophies(runs)
        else
            total = total + 1
            local count = item.count
            if count ~= nil then
                available = available + 1
                if count > 0 then collected = collected + 1 end
            end
        end
    end
    return sections, total, collected, available
end

return collectionLog
