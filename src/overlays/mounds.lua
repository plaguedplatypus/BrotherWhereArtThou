-- Owns the hovering surface labels, combat style icons, and tunnel markers.
local bosses = require("src/barrows/bosses").byId
local bossLabel = require("src/ui/components/bossLabel")

local mounds = {}

local moundOrder = { "verac", "dharok", "ahrim", "torag", "guthan", "karil" }
local labelMounds = {
    { id = "verac", mound = "verac" },
    { id = "akrisae", mound = "verac" },
    { id = "dharok", mound = "dharok" },
    { id = "ahrim", mound = "ahrim" },
    { id = "linza", mound = "ahrim" },
    { id = "torag", mound = "torag" },
    { id = "guthan", mound = "guthan" },
    { id = "karil", mound = "karil" }
}
local labelWidth, labelHeight, captionSpace = bossLabel.width, bossLabel.height, bossLabel.captionSpace
local stackGap, moundGap = 2, 12
local chevronLift, chevronClearance = 18, 20

local run, moundTiles, labelsRoot, labels
local markerTime = 0
local blinkPeriod = 0.4

-- Find the six surface spades and assign their tile positions to the original
-- brothers. Akrisae and Linza share Verac's and Ahrim's mounds respectively.
function mounds.scan()
    moundTiles = nil
    if not Player.IsAvailable() then return end
    local entity = Player.GetEntity()
    if not entity then return end
    local player = entity.coordGrid
    -- The Barrows surface is at 3566,3287. Crypts and other spades are excluded.
    if player.level ~= 0 or math.abs(player.x - 3566) > 45
        or math.abs(player.z - 3287) > 45 then return end

    local spades = LocList.Filter({
        coordGrid = player, range = 50, sameLevel = true,
        func = function(spade)
            local tile = spade.coordGrid
            if tile.x < 3548 or tile.x > 3583
                or tile.z < 3270 or tile.z > 3303 then return false end
            for _, operationName in pairs(spade.config.opNames) do
                if operationName:find("Dig-with", 1, true) then return true end
            end
            return false
        end
    })
    if #spades ~= 6 then return end

    -- North to south gives two northern mounds, Ahrim, two southern
    -- mounds, then Karil. Sort each pair west to east for their names.
    table.sort(spades, function(a, b)
        local left, right = a.coordGrid, b.coordGrid
        return left.z == right.z and left.x < right.x or left.z > right.z
    end)
    if spades[1].coordGrid.x > spades[2].coordGrid.x then
        spades[1], spades[2] = spades[2], spades[1]
    end
    if spades[4].coordGrid.x > spades[5].coordGrid.x then
        spades[4], spades[5] = spades[5], spades[4]
    end
    moundTiles = {}
    for index, id in ipairs(moundOrder) do
        moundTiles[id] = spades[index].coordGrid
    end
end

-- Build one reusable label per boss on the plugin's bottom layer so normal
-- interface windows draw above the names.
local function buildLabels()
    local parent = ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_BOTTOM)
    if not parent then return end
    local root = ui.Layer.new(parent)
    root:SetSize(0, 0, 1, 1)
    root.clickthrough = true
    local built = {}
    for _, entry in ipairs(labelMounds) do
        local label = bossLabel.new(root, bosses[entry.id])
        -- The game's walk chevron points at the tunnel name.
        local marker = ui.Sprite.new(root)
        marker:SetSize(38, 28)
        marker.spriteID = id.Sprite.WALK_MARKER_DEFAULT
        marker.clickthrough = true
        marker.hidden = true

        label.marker = marker
        built[entry.id] = label
    end
    labels = built
    labelsRoot = root
end

-- Project each mound into the current camera view. Shared mounds stack two
-- labels, and the selected one reserves room for its chevron and caption.
local function draw(drawEvent)
    if not labelsRoot or not labels then return end
    local parent = labelsRoot.parent
    if not parent then return end
    -- The full world map's game-world component is absent when the map closes,
    -- even though its other UI components stay loaded for the minimap.
    local mapWorld = ui.Interfaces:GetComponent(id.Component.WORLDMAP_V2__GAME_WORLD)
    local mapOpen = mapWorld and mapWorld.visibleGlobal or false
    labelsRoot.hidden = mapOpen
    if mapOpen then return end
    local screenOrigin = parent.xyGlobal
    local halfWidth = labelWidth / 2
    -- Match the map marker's short visible and hidden intervals.
    markerTime = (markerTime + drawEvent.timeDeltaSecs) % blinkPeriod
    for _, entry in ipairs(labelMounds) do
        local label = labels[entry.id]
        local moundTile = moundTiles and moundTiles[entry.mound]
        local point = moundTile and ScreenConvert.CoordGridToScreen(moundTile, 600)
        local pointX = point and point.x - screenOrigin.x
        local unlocked = entry.id ~= "akrisae" or run.showAkrisae
        unlocked = unlocked and (entry.id ~= "linza" or run.showLinza)
        local selected = run.selected == entry.id
        local above = (entry.id == "verac" and run.showAkrisae)
            or (entry.id == "ahrim" and run.showLinza)
        -- Reserve space for the chevron and tunnel caption on shared mounds.
        local lowerSelected = (entry.id == "verac" and run.selected == "akrisae")
            or (entry.id == "ahrim" and run.selected == "linza")
        local lift = labelHeight + moundGap
        if above then
            lift = lift + labelHeight + stackGap
            if lowerSelected then lift = lift + chevronClearance end
        end
        if selected or lowerSelected then lift = lift + captionSpace end
        local y = point and math.floor(point.y - screenOrigin.y - lift)
        local onScreen = unlocked and pointX ~= nil and pointX >= halfWidth
            and pointX < parent.width - halfWidth and y >= 0
            and y + labelHeight + (selected and captionSpace or 0) <= parent.height
        if label.root.hidden == onScreen then label.root.hidden = not onScreen end
        if not onScreen then label.marker.hidden = true end
        if onScreen then
            local x = math.floor(pointX - halfWidth)
            if label.root.x ~= x or label.root.y ~= y then
                label.root:SetPos(x, y)
            end
            local slain = run.slain[entry.id] == true
            if selected and y >= chevronLift then
                local markerX = x + halfWidth - label.marker.width / 2
                local markerY = y - chevronLift
                if label.marker.x ~= markerX or label.marker.y ~= markerY then
                    label.marker:SetPos(markerX, markerY)
                end
                label.marker.hidden = markerTime >= blinkPeriod / 2
            else
                label.marker.hidden = true
            end
            bossLabel.update(label, slain, selected, run.showCombatStyles)
        end
    end
end

-- Use the shared run for labels and subscribe to drawing them.
function mounds.start(data)
    run = data
    Event.Draw.Subscribe("barrowsTunnelLabels", draw)
end

-- Rebuild labels after the game replaces their parent interface.
function mounds.update()
    if labelsRoot and not ui.Interfaces:GetInterface(labelsRoot.interfaceID) then
        labelsRoot, labels = nil, nil
    end
    if not labelsRoot then buildLabels() end
end

-- Remove mound hooks and labels when the plugin unloads.
function mounds.stop()
    Event.Draw.Unsubscribe("barrowsTunnelLabels")
    if labelsRoot then labelsRoot:Destroy() end
    labelsRoot, labels = nil, nil
end

return mounds
