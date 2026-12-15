-- Interprets live door states, confirms the puzzle entrance, and caches the
-- next door until a scan or the player's position invalidates the route.
local tunnelMap = require("src/navigation/tunnelMap")
local tunnelRoutes = {}
local rooms, passages, centreDoors = tunnelMap.rooms, tunnelMap.passages, tunnelMap.centreDoors
local mazeCentre
local states, target, routePosition, nextDoor, pendingDoor

-- Limit route work to a Barrows run inside the underground map area.
function tunnelRoutes.playerTile(selected)
    if not selected or not Player.IsAvailable() then return nil end
    local player = Player.GetEntity()
    -- IsAvailable can briefly precede the entity during a game load.
    if not player then return nil end
    local tile = player.coordGrid
    local bounds = tunnelMap.bounds
    if tile.x < bounds.minX or tile.x > bounds.maxX
        or tile.z < bounds.minZ or tile.z > bounds.maxZ then return nil end
    return tile
end

-- Match the player's tile to an outer room; exclude the chest room.
local function nearestRoom(tile)
    local closest, distance
    for index, place in ipairs(rooms) do
        local dx, dz = tile.x - place.x, tile.z - place.z
        local squared = dx * dx + dz * dz
        if not distance or squared < distance then
            closest, distance = index, squared
        end
    end

    local dx, dz = tile.x - tunnelMap.chestRoom.x, tile.z - tunnelMap.chestRoom.z
    if dx * dx + dz * dz < distance then return nil end
    return closest
end

-- Measure tile distance in the flat maze for route costs.
local function distance(a, b)
    local dx, dz = a.x - b.x, a.z - b.z
    return math.sqrt(dx * dx + dz * dz)
end

-- Include corridor bends so outer bypasses cost their full walking distance.
local function passageLength(passage)
    local length, previous = 0, rooms[passage.from]
    for _, point in ipairs(passage.points) do
        length = length + distance(previous, point)
        previous = point
    end
    return length + distance(previous, rooms[passage.to])
end
local lengths = {}
for _, passage in ipairs(passages) do
    lengths[passage.id] = passageLength(passage)
end

-- Find the first door on the shortest known-open route to the puzzle door's
-- room. A corridor containing the player can be excluded separately.
local function routeFrom(start, excluded)
    local costs, previous, visited = { [start] = 0 }, {}, {}

    -- Eight rooms are small enough to search directly. Corridor distance keeps
    -- a long outer passage from winning over a shorter path through open doors.
    for _ = 1, #rooms do
        local current
        for index = 1, #rooms do
            if not visited[index] and costs[index]
                and (not current or costs[index] < costs[current]) then
                current = index
            end
        end
        if not current or current == target.room then break end
        visited[current] = true

        for _, passage in ipairs(passages) do
            if passage.id ~= excluded and states[passage.id] == true then
                local nextRoom
                if passage.from == current then nextRoom = passage.to end
                if passage.to == current then nextRoom = passage.from end
                if nextRoom then
                    local cost = costs[current] + lengths[passage.id]
                    if not costs[nextRoom] or cost < costs[nextRoom] then
                        costs[nextRoom] = cost
                        previous[nextRoom] = { room = current, passage = passage }
                    end
                end
            end
        end
    end
    if not costs[target.room] then return nil end

    local first, index = nil, target.room
    while index ~= start do
        local step = previous[index]
        local passage = step.passage
        first = passage.points[step.room == passage.from and 1 or #passage.points]
        index = step.room
    end
    return first or target, costs[target.room]
end

-- Identify a bypass corridor whose middle tiles are outside the rooms.
local function outerCorridor(tile)
    for _, corridor in ipairs(tunnelMap.corridors) do
        if (not corridor.minX or tile.x >= corridor.minX)
            and (not corridor.maxX or tile.x <= corridor.maxX)
            and (not corridor.minZ or tile.z >= corridor.minZ)
            and (not corridor.maxZ or tile.z <= corridor.maxZ) then
            return corridor.passage, { x = corridor.lineX or tile.x, z = corridor.lineZ or tile.z }
        end
    end
end

-- From an outer corridor, compare both exits; otherwise mark the first door
-- on the room route. The chest entrance itself is marked from its adjacent room.
local function findDoor(current, passage, corridorPoint)
    if passage then
        -- When already in an outer corridor, compare the routes from both ends.
        local bestCost, choice
        for _, endRoom in ipairs({ passage.from, passage.to }) do
            local _, cost = routeFrom(endRoom, passage.id)
            if cost then
                local outer = passage.points[endRoom == passage.from and 2 or 3]
                local door = passage.points[endRoom == passage.from and 1 or 4]
                local total = distance(corridorPoint, outer) + distance(outer, door)
                    + distance(door, rooms[endRoom]) + cost
                if not bestCost or total < bestCost then
                    bestCost, choice = total, door
                end
            end
        end
        return choice
    end
    return routeFrom(current)
end

-- Group both halves of each door by parent config and read their current lock
-- states. Accept the puzzle entrance only after the same unique open door
-- appears on consecutive scans.
function tunnelRoutes.scan(selected)
    if not tunnelRoutes.playerTile(selected) then
        tunnelRoutes.reset()
        return
    end

    if not mazeCentre then
        local centre = tunnelMap.scanCentre
        mazeCentre = CoordGrid.new(0, Vector3.new(centre.x * 512, 0, centre.z * 512))
    end
    local found = {}
    local doors = LocList.Filter({
        coordGrid = mazeCentre, range = 45, sameLevel = true,
        func = function(doorLocation)
            local parent = doorLocation.parentConfig
            return parent and parent.configName:match("^BARROWS_DOOR_([A-P])_[LR]$") ~= nil
        end
    })
    for _, door in ipairs(doors) do
        local letter = door.parentConfig.configName:match("^BARROWS_DOOR_([A-P])_[LR]$")
        local config = door.config and door.config.configName
        local unlocked = config and config:match("^BARROWS_DOOR_UNLOCKED_[LR]$") ~= nil
        local locked = config and config:match("^BARROWS_DOOR_LOCKED_[LR]$") ~= nil
        if unlocked or locked then
            local previous = found[letter]
            if previous == nil then
                found[letter] = unlocked
            elseif previous ~= unlocked then
                found[letter] = "mixed"
            end
        end
    end

    -- Exactly one of the four centre entrances must be open. The client can
    -- briefly show the previous door states while loading a new run.
    local entrance, entranceLetter
    for letter, door in pairs(centreDoors) do
        if found[letter] == nil or found[letter] == "mixed" then
            entrance, entranceLetter = nil, nil
            break
        end
        if found[letter] then
            if entrance then
                entrance, entranceLetter = nil, nil
                break
            end
            entrance, entranceLetter = door, letter
        end
    end
    states, routePosition, nextDoor = found, nil, nil
    target = entranceLetter == pendingDoor and entrance or nil
    pendingDoor = entranceLetter
end

-- Refresh the cached door when the player enters a room or corridor tile.
function tunnelRoutes.update(selected)
    local tile = tunnelRoutes.playerTile(selected)
    if not tile or not target then
        routePosition, nextDoor = nil, nil
        return
    end
    local passage, corridorPoint = outerCorridor(tile)
    local current = passage and (passage.id .. ":" .. tile.x .. "," .. tile.z)
        or nearestRoom(tile)
    if current ~= routePosition then
        routePosition = current
        nextDoor = current and findDoor(current, passage, corridorPoint) or nil
    end
end

-- Nil means the entrance is unconfirmed, unreachable, or already reached.
function tunnelRoutes.currentDoor()
    return nextDoor
end

function tunnelRoutes.reset()
    states, target, routePosition, nextDoor, pendingDoor = nil, nil, nil, nil, nil
end

return tunnelRoutes
