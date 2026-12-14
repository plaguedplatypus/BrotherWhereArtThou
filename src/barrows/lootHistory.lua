-- Provides historical loot operations on the character's saved run list.
local lootHistory = {}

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

-- Keep lootCaptured while the chest is open so the remaining rewards
-- cannot immediately restore the history the player cleared.
function lootHistory.clear(data)
    data.lootRuns = {}
end

return lootHistory
