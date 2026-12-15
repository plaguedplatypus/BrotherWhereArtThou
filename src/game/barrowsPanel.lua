local hiddenPanel

-- Read the game's Barrows overlay and report whether it is active. Hide it
-- only after its labels confirm the expected layout.
local function read()
    local panel = ui.Interfaces:GetComponent(id.Component.BARROWS_OVERLAY__KILLS_LAYER)
    local header = ui.Interfaces:GetComponent(id.Component.BARROWS_OVERLAY__BROTHERS_SLAIN_TITLE)
    local brothers = ui.Interfaces:GetComponent(id.Component.BARROWS_OVERLAY__BROTHERS_KILLED)
    local creatures = ui.Interfaces:GetComponent(id.Component.BARROWS_OVERLAY__CREATURE_KILLS)
    if hiddenPanel ~= panel then hiddenPanel = nil end
    if not panel or not header or not brothers or not creatures
        or header.type ~= ui.ComponentType.LABEL
        or brothers.type ~= ui.ComponentType.LABEL
        or creatures.type ~= ui.ComponentType.LABEL
        or header.content ~= "Brothers slain:" then return nil end

    if header.visibleGlobal and not panel.hidden then
        panel.hidden = true
        hiddenPanel = panel
    end
    -- Our hide flag masks the header's global visibility. Check the parent
    -- tree separately so a hidden game interface does not leave a floating tracker.
    local parent = panel.parent
    local active = hiddenPanel ~= nil and header.visible and (not parent or parent.visibleGlobal)
    -- After looting, the hidden game panel can leave 9999 in this field.
    -- Keep the last real count until the game starts reporting a new run.
    if creatures.content == "9999" then return nil, active end
    return creatures.content, active
end

-- Return control of the built-in panel to the game when the plugin unloads.
local function restore()
    if not hiddenPanel then return end
    local panel = ui.Interfaces:GetComponent(id.Component.BARROWS_OVERLAY__KILLS_LAYER)
    if panel == hiddenPanel and panel.hidden then panel.hidden = false end
    hiddenPanel = nil
end

return { read = read, restore = restore }
