-- Provides historical loot operations on the character's saved run list.
local lootHistory = {}

-- Sum each run's recorded rewards in newest-first item order. Return fresh
-- item records so callers cannot change the saved chest entries.
function lootHistory.combine(runs)
    local items, byId = {}, {}
    for runIndex = #runs, 1, -1 do
        for _, item in ipairs(runs[runIndex].items) do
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
    return items
end

-- Keep lootCaptured while the chest is open so the remaining rewards
-- cannot immediately restore the history the player cleared.
function lootHistory.clear(data)
    data.lootRuns = {}
end

return lootHistory
