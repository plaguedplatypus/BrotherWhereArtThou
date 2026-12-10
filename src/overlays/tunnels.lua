-- Renders the next tunnel door returned by navigation as a world-space marker.
local tunnelRoutes = require("src/navigation/tunnelRoutes")
local tunnels = {}
local run
local marker, markerTime = nil, 0
local blinkPeriod = 0.4

-- Place the door marker at the height of the loaded tunnel floor.
local function floorPoint(tile, level)
    local x, z = (tile.x + 0.5) * 512, (tile.z + 0.5) * 512
    local height, available = World.GetGroundHeight(level, x, z)
    if not available then return nil end
    return Vector3.new(x, height + 45, z)
end

-- Keep the marker attached to the plugin world layer and refresh its target.
function tunnels.update()
    if marker and not ui.Interfaces:GetInterface(marker.interfaceID) then marker = nil end
    if not marker then
        local parent = ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_BOTTOM)
        if parent then
            marker = ui.Sprite.new(parent, 1)
            marker:SetSize(38, 28)
            marker.spriteID = id.Sprite.WALK_MARKER_DEFAULT
            marker.colour = Vector4.new(0.2, 1, 0.3, 1)
            marker.clickthrough = true
            marker.hidden = true
        end
    end
    tunnelRoutes.update(run.selected)
end

-- Flash the game's walk chevron above the next door while it is on screen.
local function draw(drawEvent)
    if not marker then return end
    marker.hidden = true
    local nextDoor = tunnelRoutes.currentDoor()
    if not nextDoor then return end
    local tile = tunnelRoutes.playerTile(run.selected)
    if not tile then return end
    local mapWorld = ui.Interfaces:GetComponent(id.Component.WORLDMAP_V2__GAME_WORLD)
    if mapWorld and mapWorld.visibleGlobal then return end
    local position = floorPoint(nextDoor, tile.level)
    if not position then return end
    local point = ScreenConvert.Vector3ToScreen(
        Vector3.new(position.x, position.y + 240, position.z))
    if not point then return end
    local parent = marker.parent
    if not parent then return end
    local origin = parent.xyGlobal
    local x, y = point.x - origin.x, point.y - origin.y
    if x < 19 or x >= parent.width - 19 or y < 28 or y >= parent.height then
        return
    end
    markerTime = (markerTime + drawEvent.timeDeltaSecs) % blinkPeriod
    marker:SetPos(math.floor(x - 19), math.floor(y - 28))
    marker.hidden = markerTime >= blinkPeriod / 2
end

-- Read the shared tunnel choice and draw its next-door marker each frame.
function tunnels.start(data)
    run = data
    Event.Draw.Subscribe("barrowsTunnelDoor", draw)
end

-- Remove the marker and its draw subscription when the plugin unloads.
function tunnels.stop()
    Event.Draw.Unsubscribe("barrowsTunnelDoor")
    if marker then marker:Destroy() end
    marker = nil
end

return tunnels
