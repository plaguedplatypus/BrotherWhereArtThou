-- Provides historical loot operations on the character's saved run list.
local trophyId = require("src/barrows/collectionLogItems").trophyId
local lootHistory = {}

-- Count Barrows chest trophies in the supplied history.
function lootHistory.countTrophies(runs)
    local count = 0
    for _, run in ipairs(runs) do
        for _, item in ipairs(run.items) do
            if item.id == trophyId then count = count + item.count end
        end
    end
    return count
end

-- Return fresh item totals in newest-first order, the sum of known reward
-- values, and the number of runs that contributed a value.
function lootHistory.combine(runs)
    local items, byId = {}, {}
    local rewardValue, valuedRuns = 0, 0
    for runIndex = #runs, 1, -1 do
        local run = runs[runIndex]
        if run.rewardValue ~= nil then
            rewardValue = rewardValue + run.rewardValue
            valuedRuns = valuedRuns + 1
        end
        for _, item in ipairs(run.items) do
            local total = byId[item.id]
            if total then
                total.count = total.count + item.count
            else
                total = { id = item.id, count = item.count }
                byId[item.id] = total
                items[#items + 1] = total
            end
        end
    end
    return items, rewardValue, valuedRuns
end

-- Carry the trophy count forward when deleting its history rows.
-- Keep lootCaptured while the chest is open so the remaining rewards
-- cannot immediately restore the history the player cleared.
function lootHistory.clear(data)
    data.clearedTrophyCount = data.clearedTrophyCount + lootHistory.countTrophies(data.lootRuns)
    data.lootRuns = {}
end

return lootHistory
