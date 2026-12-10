-- Stores room centres, passages, and scan bounds from the client's tunnel map.
-- Barrows has eight outer rooms around the chest. These tile centres and door
-- positions come from the client's Barrows door locations, not the minimap.
local rooms = {
    { x = 3534.5, z = 9711.5 }, -- northwest
    { x = 3551.5, z = 9711.5 }, -- north
    { x = 3568.5, z = 9711.5 }, -- northeast
    { x = 3568.5, z = 9694.5 }, -- east
    { x = 3568.5, z = 9677.5 }, -- southeast
    { x = 3551.5, z = 9677.5 }, -- south
    { x = 3534.5, z = 9677.5 }, -- southwest
    { x = 3534.5, z = 9694.5 }  -- west
}
-- Each letter is the game's parent config for a passage. A, B, H and P
-- connect corner rooms through the outer corridors, bypassing a middle room.
local passages = {
    { id = "D", from = 1, to = 2, points = { { x = 3543, z = 9711.5 } } },
    { id = "F", from = 2, to = 3, points = { { x = 3560, z = 9711.5 } } },
    { id = "G", from = 3, to = 4, points = { { x = 3568.5, z = 9703 } } },
    { id = "M", from = 4, to = 5, points = { { x = 3568.5, z = 9686 } } },
    { id = "O", from = 5, to = 6, points = { { x = 3560, z = 9677.5 } } },
    { id = "N", from = 6, to = 7, points = { { x = 3543, z = 9677.5 } } },
    { id = "K", from = 7, to = 8, points = { { x = 3534.5, z = 9686 } } },
    { id = "C", from = 8, to = 1, points = { { x = 3534.5, z = 9703 } } },
    { id = "A", from = 1, to = 3, points = {
        { x = 3534.5, z = 9718 }, { x = 3534.5, z = 9721 },
        { x = 3568.5, z = 9721 }, { x = 3568.5, z = 9718 }
    } },
    { id = "B", from = 1, to = 7, points = {
        { x = 3528, z = 9711.5 }, { x = 3525, z = 9711.5 },
        { x = 3525, z = 9677.5 }, { x = 3528, z = 9677.5 }
    } },
    { id = "H", from = 3, to = 5, points = {
        { x = 3575, z = 9711.5 }, { x = 3578, z = 9711.5 },
        { x = 3578, z = 9677.5 }, { x = 3575, z = 9677.5 }
    } },
    { id = "P", from = 7, to = 5, points = {
        { x = 3534.5, z = 9671 }, { x = 3534.5, z = 9668 },
        { x = 3568.5, z = 9668 }, { x = 3568.5, z = 9671 }
    } }
}
-- These four doors lead from an outer room into the chest room.
local centreDoors = {
    E = { room = 2, x = 3551.5, z = 9703 },
    J = { room = 4, x = 3560, z = 9694.5 },
    L = { room = 6, x = 3551.5, z = 9686 },
    I = { room = 8, x = 3543, z = 9694.5 }
}

-- Bounds of the four bypass corridors and their walking centre lines.
local corridors = {
    { passage = passages[9], minX = 3530, maxX = 3573, minZ = 9718, lineZ = 9721 },
    { passage = passages[10], maxX = 3528, minZ = 9673, maxZ = 9716, lineX = 3525 },
    { passage = passages[11], minX = 3575, minZ = 9673, maxZ = 9716, lineX = 3578 },
    { passage = passages[12], minX = 3530, maxX = 3573, maxZ = 9671, lineZ = 9668 },
}

return {
    rooms = rooms,
    passages = passages,
    centreDoors = centreDoors,
    corridors = corridors,
    chestRoom = { x = 3551.5, z = 9694.5 },
    scanCentre = { x = 3551, z = 9694 },
    bounds = { minX = 3500, maxX = 3600, minZ = 9600, maxZ = 9800 },
}
