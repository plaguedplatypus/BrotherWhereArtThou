-- Loads and saves each character's Barrows settings, run state, and loot.
local bosses = require("src/barrows/bosses").byId
local logItems = require("src/barrows/collectionLogItems").items

local accountStore = {}
local storageName = "barrowsTunnelV1"

-- Restore drop records for known log items in the order they were recorded.
-- A record with no KC still preserves the observed item quantity.
local function loadCollectionDrops(drops, savedDrops)
    if type(savedDrops) ~= "table" then return end
    for _, item in ipairs(logItems) do
        local itemKey = tostring(item.id)
        local savedItemDrops = item.counter and savedDrops[itemKey]
        if type(savedItemDrops) == "table" then
            local itemDrops = {}
            -- Earlier Linza entries may only have a Barrows KC. Preserve the drop
            -- quantity and leave its Linza KC unknown in that case.
            local kcField = item.linza and "linzaKc" or "kc"
            for _, drop in ipairs(savedItemDrops) do
                if type(drop) == "table" then
                    local quantity = math.tointeger(drop.quantity)
                    if quantity and quantity > 0 then
                        local kc = math.tointeger(drop[kcField])
                        if kc and kc < 0 then kc = nil end
                        itemDrops[#itemDrops + 1] = { quantity = quantity, [kcField] = kc }
                    end
                end
            end
            if #itemDrops > 0 then drops[itemKey] = itemDrops end
        end
    end
end

-- The self player's display name separates local saves.
-- A name change starts a new save because no stable ID is available here.
function accountStore.currentKey()
    if not Player.IsAvailable() then return nil end
    local player = Player.GetEntity()
    if not player or not player.isValid then return nil end
    local displayName = player.displayName
    if type(displayName) ~= "string" or displayName == "" then return nil end
    return storageName .. ":name:" .. displayName:lower()
end

-- Reset the shared table in place because every world overlay holds it.
-- A nil key loads only the default values.
function accountStore.load(data, key)
    data.selected, data.slain = nil, {}
    data.showAkrisae, data.showLinza = false, false
    data.chestOpen, data.linzaKills, data.linzaCounted = false, 0, false
    data.waitingForBarrowsReset = false
    data.showLinzaKC, data.showCombatStyles = true, true
    data.showSlainTracker, data.slainTrackerPosition = true, nil
    data.slainTrackerTransparency = 0
    data.lootRuns, data.lootCaptured = {}, false
    data.collectionDrops = {}
    data.clearedTrophyCount = 0
    if not key then return end

    local saved = PersistentDB:GetStructuredData(key)
    if type(saved) ~= "table" then return end
    loadCollectionDrops(data.collectionDrops, saved.collectionDrops)
    if bosses[saved.selected] and saved.selected ~= "linza" then
        data.selected = saved.selected
    end
    -- Keep quest-derived visibility while the game reloads quest status so
    -- active marks survive.
    data.showAkrisae = saved.showAkrisae == true
    data.showLinza = saved.showLinza == true
    data.chestOpen = saved.chestOpen == true
    if type(saved.linzaKills) == "number" and saved.linzaKills >= 0
        and saved.linzaKills < math.huge then
        data.linzaKills = math.floor(saved.linzaKills)
    end
    data.linzaCounted = saved.linzaCounted == true
    if type(saved.clearedTrophyCount) == "number" then
        local count = math.tointeger(saved.clearedTrophyCount)
        if count and count >= 0 then data.clearedTrophyCount = count end
    end
    -- Keep saved loot and kill details as plain data, never game proxies.
    if type(saved.lootRuns) == "table" then
        for _, run in ipairs(saved.lootRuns) do
            if type(run) == "table" and type(run.items) == "table"
                and type(run.slain) == "table" then
                local items = {}
                for _, item in ipairs(run.items) do
                    if type(item) == "table" and type(item.id) == "number"
                        and item.id > 0 and item.id % 1 == 0
                        and type(item.count) == "number" and item.count > 0
                        and item.count % 1 == 0 then
                        items[#items + 1] = { id = item.id, count = item.count }
                    end
                end
                if #items > 0 then
                    local entry = {
                        items = items, slain = {},
                        showAkrisae = run.showAkrisae == true,
                        showLinza = run.showLinza == true
                    }
                    if type(run.rewardValue) == "number" and run.rewardValue >= 0 then
                        entry.rewardValue = math.tointeger(run.rewardValue)
                    end
                    for id in pairs(bosses) do
                        if run.slain[id] == true then entry.slain[id] = true end
                    end
                    data.lootRuns[#data.lootRuns + 1] = entry
                end
            end
        end
    end
    data.lootCaptured = saved.lootCaptured == true
    data.waitingForBarrowsReset = saved.waitingForBarrowsReset == true
    data.showLinzaKC = saved.showLinzaKC ~= false
    data.showCombatStyles = saved.showCombatStyles ~= false
    if type(saved.showSlainTracker) == "boolean" then
        data.showSlainTracker = saved.showSlainTracker
    end
    local transparency = saved.slainTrackerTransparency
    if type(transparency) == "number" and transparency >= 0 and transparency <= 100
        and transparency % 1 == 0 then
        data.slainTrackerTransparency = transparency
    end
    local position = saved.slainTrackerPosition
    if type(position) == "table" then
        local x, y = position.x, position.y
        -- The native component position accepts non-negative screen coordinates as integers.
        local maxCoordinate = 0x7FFFFFFF
        if type(x) == "number" and x >= 0 and x <= maxCoordinate and x % 1 == 0
            and type(y) == "number" and y >= 0 and y <= maxCoordinate and y % 1 == 0 then
            data.slainTrackerPosition = { x = x, y = y }
        end
    end
    if type(saved.slain) == "table" then
        for id in pairs(bosses) do
            if saved.slain[id] == true then data.slain[id] = true end
        end
    end
    if not data.showAkrisae then
        if data.selected == "akrisae" then data.selected = nil end
        data.slain.akrisae = nil
    end
end

-- Persist the character's record when a save key is available.
function accountStore.save(key, data)
    if key then PersistentDB:SetStructuredData(key, data) end
end

return accountStore
