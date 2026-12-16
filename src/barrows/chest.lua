-- Captures chest inventory snapshots and reconciles them into the current history entry.
local bosses = require("src/barrows/bosses").displayOrder
local trophyId = require("src/barrows/collectionLogItems").trophyId

local chest = {}

local rewardValueID = id.Component.REWARD_CHEST__TOTAL_VALUE
local alternateRewardValueID = id.Component.DUNGEON_DROP_CHEST__TOTAL_VALUE

local function valueFromLabel(label)
    if not label or label.type ~= ui.ComponentType.LABEL or not label.visibleGlobal then return end
    local text = label.content:gsub("<[^>]*>", ""):lower()
    local amount = text:match("^%s*current reward value:%s*([%d,]+)%s*$")
    local value = amount and math.tointeger(tonumber((amount:gsub(",", ""))))
    if value and value >= 0 then return value end
end

local function readRewardValue()
    local label = rewardValueID and ui.Interfaces:GetComponent(rewardValueID)
    local value = valueFromLabel(label)
    if value ~= nil or not alternateRewardValueID then return value end
    return valueFromLabel(ui.Interfaces:GetComponent(alternateRewardValueID))
end

local function updateSlain(entry, run)
    local changed = false
    for _, boss in ipairs(bosses) do
        if run.slain[boss.id] and not entry.slain[boss.id] then
            entry.slain[boss.id] = true
            changed = true
        end
    end
    local showAkrisae = run.showAkrisae or entry.slain.akrisae == true
    local showLinza = run.showLinza or entry.slain.linza == true
    if entry.showAkrisae ~= showAkrisae or entry.showLinza ~= showLinza then
        entry.showAkrisae, entry.showLinza = showAkrisae, showLinza
        changed = true
    end
    return changed
end

-- Keep the largest quantity seen for each reward while the chest is open.
-- Bank All and Take All remove items from BARROWS_INV, so later snapshots
-- must not erase the reward already recorded for this run.
-- Return whether history changed, whether a row was added, and the number of
-- newly recorded trophies for this chest.
function chest.capture(run)
    local inventoryType = config.Inv.BARROWS_INV
    local inventory = inventoryType and Inventory.Find(inventoryType)
    -- The live Inv proxy uses isValid; the published property list also names
    -- valid, but that value is absent in the current client.
    if not inventory or not inventory.isValid then return end

    local found, order = {}, {}
    local slots = inventory:GetSlots() or {}
    for index = 1, inventory.slotCount do
        local slot = slots[index]
        if slot and slot.obj and slot.obj.id > 0 and slot.count > 0 then
            local itemId = slot.obj.id
            if not found[itemId] then order[#order + 1] = itemId end
            found[itemId] = (found[itemId] or 0) + slot.count
        end
    end
    if not next(found) then return end

    local entry
    local newEntry = not run.lootCaptured
    if newEntry then
        entry = { items = {}, slain = {} }
        run.lootRuns[#run.lootRuns + 1] = entry
        run.lootCaptured = true
    else
        entry = run.lootRuns[#run.lootRuns]
        if not entry then return end -- Loot was cleared during this chest visit.
    end

    local items = entry.items
    local changed = updateSlain(entry, run) or #items == 0
    local newTrophies = found[trophyId] or 0
    -- The label can populate after the inventory, then shrink during claims.
    local value = readRewardValue()
    if value and (entry.rewardValue == nil or value > entry.rewardValue) then
        entry.rewardValue = value
        changed = true
    end
    for _, item in ipairs(items) do
        local count = found[item.id]
        if item.id == trophyId then
            newTrophies = math.max(0, newTrophies - item.count)
        end
        if count and count > item.count then
            item.count = count
            changed = true
        end
        found[item.id] = nil
    end
    for _, itemId in ipairs(order) do
        if found[itemId] then
            items[#items + 1] = { id = itemId, count = found[itemId] }
            changed = true
        end
    end
    return changed, newEntry, newTrophies
end

-- A final kill update may follow the chest inventory event. Keep only
-- confirmed kills, and never add a history row for an unrecorded quick loot.
function chest.recordSlain(run)
    if not run.lootCaptured then return end
    local entry = run.lootRuns[#run.lootRuns]
    return entry and updateSlain(entry, run)
end

return chest
