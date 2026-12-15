-- Owns crypt name labels, slain crosses, and the tunnel highlight.
local bosses = require("src/barrows/bosses")
local bossLabel = require("src/ui/components/bossLabel")

local sarcophagus = {}

-- The client gives each sarcophagus a tile footprint but no model height.
-- This box uses that footprint and a fixed height around the stone lid.
local boxHeight = 150
local boxPositions = {
    Vector3.new(-0.5, 0, -0.5), Vector3.new(0.5, 0, -0.5),
    Vector3.new(0.5, 0, 0.5), Vector3.new(-0.5, 0, 0.5),
    Vector3.new(-0.5, 1, -0.5), Vector3.new(0.5, 1, -0.5),
    Vector3.new(0.5, 1, 0.5), Vector3.new(-0.5, 1, 0.5)
}
local boxEdges = {
    0, 1, 1, 2, 2, 3, 3, 0,
    4, 5, 5, 6, 6, 7, 7, 4,
    0, 4, 1, 5, 2, 6, 3, 7
}

local fill = ShapeData.new()
fill.positions = boxPositions
-- Leave the bottom open to avoid another translucent layer over the model.
fill.tris = {
    4, 5, 6, 4, 6, 7,
    0, 1, 5, 0, 5, 4,
    1, 2, 6, 1, 6, 5,
    2, 3, 7, 2, 7, 6,
    3, 0, 4, 3, 4, 7
}

-- Solid edge beams give both renderers the same border width. World lines
-- appeared broad on OpenGL but nearly hairline thin on Vulkan.
local outline = ShapeData.new()
local outlinePositions, outlineTriangles = {}, {}
local beamFaces = {
    0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7,
    0, 1, 5, 0, 5, 4, 1, 2, 6, 1, 6, 5,
    2, 3, 7, 2, 7, 6, 3, 0, 4, 3, 4, 7
}
for index = 1, #boxEdges, 2 do
    local from = boxPositions[boxEdges[index] + 1]
    local to = boxPositions[boxEdges[index + 1] + 1]
    local x0, x1 = math.min(from.x, to.x) - 0.008, math.max(from.x, to.x) + 0.008
    local y0, y1 = math.min(from.y, to.y) - 0.03, math.max(from.y, to.y) + 0.03
    local z0, z1 = math.min(from.z, to.z) - 0.008, math.max(from.z, to.z) + 0.008
    local first = #outlinePositions
    outlinePositions[first + 1] = Vector3.new(x0, y0, z0)
    outlinePositions[first + 2] = Vector3.new(x1, y0, z0)
    outlinePositions[first + 3] = Vector3.new(x1, y0, z1)
    outlinePositions[first + 4] = Vector3.new(x0, y0, z1)
    outlinePositions[first + 5] = Vector3.new(x0, y1, z0)
    outlinePositions[first + 6] = Vector3.new(x1, y1, z0)
    outlinePositions[first + 7] = Vector3.new(x1, y1, z1)
    outlinePositions[first + 8] = Vector3.new(x0, y1, z1)
    for _, face in ipairs(beamFaces) do
        outlineTriangles[#outlineTriangles + 1] = first + face
    end
end
outline.positions = outlinePositions
outline.tris = outlineTriangles

local cross = ShapeData.new()
-- Filled strokes stay broad on Vulkan, where world-space line width appears thin.
cross.positions = {
    Vector3.new(-0.475, 0, -0.425), Vector3.new(-0.425, 0, -0.475),
    Vector3.new(0.425, 0, 0.475), Vector3.new(0.475, 0, 0.425),
    Vector3.new(-0.425, 0, 0.475), Vector3.new(-0.475, 0, 0.425),
    Vector3.new(0.475, 0, -0.425), Vector3.new(0.425, 0, -0.475)
}
cross.tris = { 0, 1, 2, 1, 3, 2, 4, 5, 6, 5, 7, 6 }

local run, selected, marker
local places, names = {}, {}
-- Vertical spacing in fine units above the lid highlight.
local nameClearance = 700
local markerTime = 0
local blinkPeriod = 0.4

-- Match a sarcophagus to its brother using the game's loc config names.
local function brotherFor(sarcophagusLocation)
    local config = sarcophagusLocation.config and sarcophagusLocation.config.configName
    local parent = sarcophagusLocation.parentConfig and sarcophagusLocation.parentConfig.configName
    local name = config and (config:match("^BARROWS_IMP_(%u+)_SARCOPHAGUS$")
        or config:match("^MAH5_BARROW_(%u+)_SARCOPHAGUS$"))
    if name then
        local brother = name:lower()
        if bosses.byId[brother] then return brother end
    end

    -- Linza's Kindred Spirits sarcophagus uses a different config family.
    -- Check its active and parent configs because a multi-loc can change after
    -- the fight, while its displayed object remains a sarcophagus.
    local displayName = sarcophagusLocation.displayName
    local isSarcophagus = displayName
        and displayName:lower():find("sarcophagus", 1, true)
    for _, source in ipairs({ config or "", parent or "" }) do
        if (isSarcophagus or source:find("SARCOPHAGUS", 1, true))
            and (source:find("LINZA", 1, true) or source:find("SISTER_", 1, true)) then
            return "linza"
        end
    end
    return nil
end

-- Turn a loc's tile footprint into a box centred over its stone lid.
local function placeFor(sarcophagusLocation)
    local corner = sarcophagusLocation.coordGrid:ToCoordFine(false).position
    local x = corner.x + sarcophagusLocation.width * 256
    local z = corner.z + sarcophagusLocation.length * 256
    local ground, available = World.GetGroundHeight(sarcophagusLocation.coordGrid.level, x, z)
    if not available then return nil end

    return {
        loc = sarcophagusLocation,
        origin = Vector3.new(x, ground + 30, z),
        nameOrigin = Vector3.new(x, ground + 30 + boxHeight + nameClearance, z),
        size = Vector3.new(sarcophagusLocation.width * 512, boxHeight, sarcophagusLocation.length * 512)
    }
end

-- Collect nearby sarcophagi once for the names and world highlights.
-- The Linza fallback below handles her shared crypt when the config lacks a name.
function sarcophagus.scan()
    places = {}
    selected = run.selected
    if not Player.IsAvailable() then return end
    local player = Player.GetEntity()
    if not player then return end

    local findLinza = run.showLinza or run.slain.linza == true
    local found = LocList.Filter({
        coordGrid = player.coordGrid, range = 25, sameLevel = true,
        func = function(candidate)
            if candidate.isHidden then return false end
            local brother = brotherFor(candidate)
            if brother then return true end
            return findLinza and candidate.displayName
                and candidate.displayName:lower():find("sarcophagus", 1, true) ~= nil
        end
    })
    local unknown = {}
    for _, sarcophagusLocation in ipairs(found) do
        local brother = brotherFor(sarcophagusLocation)
        local place = placeFor(sarcophagusLocation)
        if place then
            if brother then
                places[brother] = place
            else
                unknown[#unknown + 1] = place
            end
        end
    end

    -- Linza shares Ahrim's crypt. If her sarcophagus has no recognizable
    -- config name, the one other sarcophagus beside Ahrim is hers.
    if findLinza and not places.linza and places.ahrim and #unknown == 1 then
        local ahrim = places.ahrim.loc.coordGrid
        local sarcophagusLocation = unknown[1].loc
        local dx = sarcophagusLocation.coordGrid.x - ahrim.x
        local dz = sarcophagusLocation.coordGrid.z - ahrim.z
        if dx * dx + dz * dz <= 20 * 20 then
            places.linza = unknown[1]
        end
    end
end

-- Project the centre above each lid into the plugin layer, as for mound names.
local function drawNames(parent)
    local mapWorld = next(places)
        and ui.Interfaces:GetComponent(id.Component.WORLDMAP_V2__GAME_WORLD)
    local mapOpen = mapWorld and mapWorld.visibleGlobal
    local screenOrigin = parent.xyGlobal
    for brother, label in pairs(names) do
        local place = places[brother]
        local unlocked = (brother ~= "akrisae" or run.showAkrisae)
            and (brother ~= "linza" or run.showLinza)
        local point = not mapOpen and unlocked and place and place.loc.isValid
            and not place.loc.isHidden and ScreenConvert.Vector3ToScreen(place.nameOrigin)
        local onScreen = false
        if point then
            local slain = run.slain[brother] == true
            local tunnel = run.selected == brother and not slain
            local captionSpace = tunnel and bossLabel.captionSpace or 0
            local x = math.floor(point.x - screenOrigin.x - bossLabel.width / 2)
            -- Grow upward for the tunnel caption to preserve clearance above the lid.
            local y = math.floor(point.y - screenOrigin.y - bossLabel.height / 2 - captionSpace)
            onScreen = x >= 0 and x + bossLabel.width <= parent.width
                and y >= 0 and y + bossLabel.height + captionSpace <= parent.height
            if onScreen then
                if label.root.x ~= x or label.root.y ~= y then label.root:SetPos(x, y) end
                bossLabel.update(label, slain, tunnel, run.showCombatStyles)
            end
        end
        if label.root.hidden == onScreen then label.root.hidden = not onScreen end
    end
end

-- Draw red crosses for slain brothers and a filled gold box for the tunnel.
-- The chevron sits above the shared tunnel label when it is visible.
local function draw(drawEvent)
    -- Match the map marker's short visible and hidden intervals.
    markerTime = (markerTime + drawEvent.timeDeltaSecs) % blinkPeriod
    if marker then marker.hidden = true end
    local parent = marker and marker.parent
    if parent then drawNames(parent) end
    for brother, place in pairs(places) do
        if run.slain[brother] and place.loc.isValid then
            ShapeList.Draw({
                shapeData = cross,
                translation = Vector3.new(place.origin.x,
                    place.origin.y + boxHeight, place.origin.z),
                scale = place.size,
                colour = 0xFF3030FF,
                ignoreDepth = false
            })
        end
    end

    local tunnel = places[run.selected]
    if not tunnel or not tunnel.loc.isValid or run.slain[run.selected] then return end

    local origin, size = tunnel.origin, tunnel.size

    -- Let the player and other world geometry occlude the tunnel highlight.
    ShapeList.Draw({
        shapeData = fill,
        translation = origin,
        scale = size,
        colour = 0xF4C15C66,
        ignoreDepth = false
    })

    ShapeList.Draw({
        shapeData = outline,
        translation = origin,
        scale = size,
        colour = 0xF4C15CDD,
        ignoreDepth = false
    })

    if not parent then return end
    local screenOrigin = parent.xyGlobal
    local point = ScreenConvert.Vector3ToScreen(tunnel.nameOrigin)
    if not point then return end
    local x = point.x - screenOrigin.x
    local y = point.y - screenOrigin.y
    local halfMarkerWidth = marker.width / 2
    if x < halfMarkerWidth or x >= parent.width - halfMarkerWidth
        or y < 18 or y >= parent.height then return end

    -- Lift the chevron above the name when both overlays are visible.
    local name = names[run.selected]
    local markerY = y - 18
    if name and not name.root.hidden then markerY = name.root.y - marker.height end
    if markerY < 0 then return end
    marker:SetPos(math.floor(x - halfMarkerWidth), math.floor(markerY))
    marker.hidden = markerTime >= blinkPeriod / 2
end

-- Share the run's tunnel and kill state with the crypt overlay.
function sarcophagus.start(data)
    run = data
    Event.Draw.Subscribe("barrowsTunnelSarcophagusBox", draw)
end

-- Put the crypt labels and markers beneath normal interface windows.
function sarcophagus.update()
    if selected ~= run.selected then sarcophagus.scan() end
    if marker and not ui.Interfaces:GetInterface(marker.interfaceID) then
        marker = nil
        names = {}
    end
    if marker then return end

    local parent = ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_BOTTOM)
    if not parent then return end
    marker = ui.Sprite.new(parent)
    marker:SetSize(38, 28)
    marker.spriteID = id.Sprite.WALK_MARKER_DEFAULT
    marker.clickthrough = true
    marker.hidden = true

    for _, boss in ipairs(bosses.displayOrder) do
        names[boss.id] = bossLabel.new(parent, boss)
    end
end

-- Remove the world overlay and its UI labels on plugin unload.
function sarcophagus.stop()
    Event.Draw.Unsubscribe("barrowsTunnelSarcophagusBox")
    if marker then marker:Destroy() end
    for _, label in pairs(names) do label.root:Destroy() end
    marker = nil
    places, names = {}, {}
end

return sarcophagus
