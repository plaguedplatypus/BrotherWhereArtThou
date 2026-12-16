-- Caches the active character's Barrows collection log and refreshes it on variable updates.
local catalog = require("src/barrows/collectionLogItems")
local lootHistory = require("src/barrows/lootHistory")
local collectionLog = {}

local items, sections, counters, indicesByVariable = {}, {}, {}, {}
local collectionDrops

-- Associate an item with a VarBit or its packed base variable.
local function track(variable, index)
    local indices = indicesByVariable[variable.id]
    if not indices then
        indices = {}
        indicesByVariable[variable.id] = indices
    end
    indices[#indices + 1] = index
end

local section, trophy
for index, item in ipairs(catalog.items) do
    if item.section then
        section = { title = item.section, items = {} }
        sections[#sections + 1] = section
    end
    local entry = { id = item.id, recorded = item.recorded, linza = item.linza }
    if item.id == catalog.trophyId then trophy = entry end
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

-- Seed the counter cache and use this character's saved drop history.
function collectionLog.reset(characterLoaded, savedDrops)
    collectionDrops = savedDrops
    for index, item in ipairs(items) do
        item.count = characterLoaded and readCount(counters[index]) or nil
        item.drops = savedDrops[tostring(item.id)]
    end
end

-- Record the observed increase against the appropriate boss counter.
local function recordDrop(item, quantity, kcField, kc)
    if not item.drops then
        item.drops = {}
        collectionDrops[tostring(item.id)] = item.drops
    end
    item.drops[#item.drops + 1] = { quantity = quantity, [kcField] = kc }
end

-- Record new trophies from chest capture alongside the counter-based drop history.
function collectionLog.recordTrophy(quantity, barrowsKc)
    recordDrop(trophy, quantity, "kc", barrowsKc)
end

-- Refresh affected counters and report whether the cache or saved history changed.
-- Read each relevant KC once per transmission that records a drop.
function collectionLog.onVarTransmit(variable, readBarrowsCount, readLinzaCount)
    if variable.typeName ~= "VarPlayer" then return false end
    local indices = indicesByVariable[variable.id]
    if not indices then return false end

    local changed, dropRecorded = false, false
    local killCounts
    for _, index in ipairs(indices) do
        local count = readCount(counters[index])
        local item = items[index]
        local previousCount = item.count
        if count ~= previousCount then
            item.count = count
            changed = true
            if previousCount ~= nil and count ~= nil and count > previousCount then
                local kcField = item.linza and "linzaKc" or "kc"
                if not killCounts then killCounts = {} end
                if killCounts[kcField] == nil then
                    local readCountForDrop = item.linza and readLinzaCount or readBarrowsCount
                    killCounts[kcField] = readCountForDrop() or false
                end
                recordDrop(item, count - previousCount, kcField, killCounts[kcField] or nil)
                dropRecorded = true
            end
        end
    end
    return changed, dropRecorded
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
