-- Sets the Barrows Loot position and content viewport on the shared modal.
local modal = require("src/ui/components/modal")
local lootWindow = {}

local contentTopGap = 4
local minHeight, initialHeight = 180, 400

function lootWindow.new(onClose, minContentWidth)
    -- This host keeps the window's own move and resize controls available
    -- while the player's game interfaces are locked.
    local host = ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_TOP)
    if not host then return nil end
    local sideInsets = 2 * modal.borderWidth
    local window = modal.new(host, {
        title = "Barrows Loot",
        style = "stone",
        titleBar = true,
        closeButton = true,
        x = host.width // 2 - 220,
        y = host.height // 2 - 200,
        width = minContentWidth + sideInsets,
        height = initialHeight,
        minHeight = minHeight,
        onClose = onClose,
    })
    if not window then return nil end

    -- Reserve both rims in the frame width so the grid keeps its usable space.
    local contentTop = window.contentTop + contentTopGap
    local viewport = ui.Layer.new(window.frame)
    viewport:SetPos(modal.borderWidth, contentTop)
    viewport:SetSize(-sideInsets, -contentTop - modal.borderWidth, 1, 1)
    window.viewport = viewport
    -- Give the resize grip clearance below the scrollbar only.
    window.scrollbarBottomInset = math.max(0, modal.resizeGripSize - modal.borderWidth)
    return window
end

return lootWindow
