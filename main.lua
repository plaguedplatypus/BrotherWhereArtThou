-- Coordinates Barrows tracking, account changes, interface updates, and plugin cleanup.
local accountStore = require("src/storage/accountStore")
local collectionLog = require("src/barrows/collectionLog")
local lootHistory = require("src/barrows/lootHistory")
local run = require("src/barrows/run")
local barrowsPanel = require("src/game/barrowsPanel")
local dock = require("src/ui/panels/dock")
local compactTooltip = require("src/ui/components/compactTooltip")
local dragCapture = require("src/ui/components/dragCapture")
local loot = require("src/ui/panels/lootPanel")
local mounds = require("src/overlays/mounds")
local puzzle = require("src/game/puzzle")
local sarcophagus = require("src/overlays/sarcophagus")
local slainTracker = require("src/ui/windows/slainTracker")
local tunnelRoutes = require("src/navigation/tunnelRoutes")
local tunnels = require("src/overlays/tunnels")

-- One saved record is loaded in place on account changes. The tracker and
-- history operations own their fields while UI consumers read the record.
local data = {}
accountStore.load(data)
local accountKey
local gameReady = Player.IsAvailable()

local pending = {}

-- Refresh the dock and floating tracker after run state changes.
local function invalidateTrackers()
    dock.invalidate()
    slainTracker.invalidate()
end

-- Persist the shared run and refresh its UI on the next logic tick.
local function save()
    accountStore.save(accountKey, data)
    invalidateTrackers()
end

-- Rescan Barrows objects and the tunnel route for the current run.
local function scanOverlays()
    mounds.scan()
    sarcophagus.scan()
    tunnelRoutes.scan(data.selected)
end

-- Swap accounts before reading kill flags or processing queued dock actions.
-- Clearing overlay scans also removes the previous character's world marks.
local function setAccount(key)
    if key == accountKey then return end
    loot.destroy()
    slainTracker.destroy()
    accountKey = key
    accountStore.load(data, key)
    collectionLog.reset(key ~= nil, data.collectionDrops)
    pending = {}
    dock.reset()
    run.reset(key ~= nil)
    scanOverlays()
end

-- UI callbacks queue changes so a component is never destroyed in its own hook.
local function queue(action)
    pending[#pending + 1] = action
end

-- Record trophy KC before saving the chest and refresh Barrows Loot.
local function onLootChanged(newEntry, newTrophies)
    if newTrophies and newTrophies > 0 then
        collectionLog.recordTrophy(newTrophies, run.readBarrowsCount())
    end
    if newEntry then loot.resetScroll() end
    loot.invalidate()
end

-- Open Barrows Loot from the dock or floating tracker.
local function openLoot()
    loot.open(data.lootRuns, data.clearedTrophyCount)
end

run.start(data, save, invalidateTrackers, onLootChanged)
slainTracker.start(queue, openLoot)
dock.start(data, run.status, queue, openLoot, {
    setShowLinzaKC = function(checked)
        data.showLinzaKC = checked
        save()
    end,
    setShowCombatStyles = function(checked)
        data.showCombatStyles = checked
        save()
    end,
    setShowSlainTracker = function(checked)
        data.showSlainTracker = checked
        save()
    end,
    setSlainTrackerTransparency = function(percent)
        if percent == data.slainTrackerTransparency then return end
        data.slainTrackerTransparency = percent
        -- Keep the Settings page mounted while the player drags its slider.
        accountStore.save(accountKey, data)
    end,
    resetLinzaKills = run.resetLinzaKills,
    clearLoot = function()
        lootHistory.clear(data)
        save()
    end,
})
mounds.start(data)
sarcophagus.start(data)
tunnels.start(data)

-- Capture reward inventory updates for the current character.
local function onLootInventory(event)
    if accountKey then run.onLootInventory(event) end
end
Event.InventoryAdded.Subscribe("barrowsLootAdded", onLootInventory)
Event.InventoryUpdated.Subscribe("barrowsLootUpdated", onLootInventory)

Event.VarTransmit.Subscribe("barrowsTunnelKills", function(event)
    run.onVarTransmit(event, queue)
    if not accountKey then return end
    local changed, dropRecorded = collectionLog.onVarTransmit(event.var, run.readBarrowsCount, run.readLinzaCount)
    if dropRecorded then accountStore.save(accountKey, data) end
    if changed then loot.invalidateLog() end
end)
Event.MiniMenuEntrySelected.Subscribe("barrowsTunnelSarcophagus", run.onMenuSelected)
Event.GameStateChanged.Subscribe("barrowsTunnelGameState", function(event)
    if event.newState == GameState.GAME then
        gameReady = true
        run.requestSync()
    else
        gameReady = false
        setAccount(nil)
    end
end)
Event.ContentLayerReady.Subscribe("barrowsTunnelContent", function(event)
    dock.open(event.component)
end)
Event.Logic.Subscribe("barrowsTunnelLogic", function()
    dock.rememberScroll()
    setAccount(gameReady and accountStore.currentKey() or nil)
    if accountKey then
        if run.update() then scanOverlays() end
        local actions = pending
        pending = {}
        for _, action in ipairs(actions) do action() end
        run.captureOpenChest()
    else
        pending = {}
    end
    dock.update()
    loot.update(data.lootRuns, data.clearedTrophyCount)
    dragCapture.update()
    if slainTracker.update(data, run.status) then accountStore.save(accountKey, data) end
    compactTooltip.update()
    mounds.update()
    puzzle.update()
    sarcophagus.update()
    tunnels.update()
end)

-- Release event hooks and restore the game's Barrows panel on unload.
function PluginShutdown()
    barrowsPanel.restore()
    Event.InventoryAdded.Unsubscribe("barrowsLootAdded")
    Event.InventoryUpdated.Unsubscribe("barrowsLootUpdated")
    Event.VarTransmit.Unsubscribe("barrowsTunnelKills")
    Event.MiniMenuEntrySelected.Unsubscribe("barrowsTunnelSarcophagus")
    Event.GameStateChanged.Unsubscribe("barrowsTunnelGameState")
    Event.ContentLayerReady.Unsubscribe("barrowsTunnelContent")
    Event.Logic.Unsubscribe("barrowsTunnelLogic")
    mounds.stop()
    puzzle.stop()
    sarcophagus.stop()
    tunnels.stop()
    tunnelRoutes.reset()
    loot.destroy()
    slainTracker.destroy()
    dock.stop()
end
