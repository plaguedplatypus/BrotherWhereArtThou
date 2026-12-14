-- Owns the floating Barrows tracker and its drag lifecycle outside the Hub.
local progress = require("src/ui/components/barrowsProgress")
local dragCapture = require("src/ui/components/dragCapture")
local modal = require("src/ui/components/modal")

local tracker = {}
local window, refreshProgress, divider
local dragStartX, dragStartY
local appliedTransparency
local dirty = true
local width, height = 308, 88
local sideInset, topGap = 12, 2

local function buildContent(data, status)
    local top = window.contentTop + topGap
    local contentWidth = width - 2 * sideInset
    local content = ui.Layer.new(window.frame)
    content:SetPos(sideInset, top)
    content:SetSize(contentWidth, height - top - modal.borderWidth)
    content.clickthrough = true
    refreshProgress, divider = progress.build(content, contentWidth, data, status, {
        columns = 4,
        top = 0,
        compact = true,
    })
    dirty = false
end

function tracker.invalidate()
    dirty = true
end

function tracker.destroy()
    if window then window:destroy() end
    window, refreshProgress, divider = nil, nil, nil
    appliedTransparency = nil
    dragStartX, dragStartY = nil, nil
    dirty = true
end

-- Call after dragCapture.update. Return true only when a completed drag
-- changes the saved position so the caller can persist it once.
function tracker.update(data, status)
    if not data.showSlainTracker or not status.trackerActive then
        if window then tracker.destroy() end
        return false
    end
    if window and not window.isAttached() then tracker.destroy() end
    if not window then
        -- Use the same screen layer as Barrows Loot so Hub visibility does
        -- not control this window.
        local host = ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_TOP)
        local position = data.slainTrackerPosition
        window = modal.new(host, {
            style = "stone",
            titleBar = false,
            dragAnywhere = true,
            width = width,
            height = height,
            x = position and position.x or 24,
            y = position and position.y or 96,
            closeButton = false,
            resizable = false,
        })
        if not window then return false end
        buildContent(data, status)
    end

    if appliedTransparency ~= data.slainTrackerTransparency then
        appliedTransparency = data.slainTrackerTransparency
        local opacity = 1 - appliedTransparency / 100
        window:setDecorationOpacity(opacity)
        divider.alpha = 0.55 * opacity
    end
    if not window.isOpen then
        window:show()
    end

    if dirty then
        refreshProgress(data, status)
        dirty = false
    end
    local x, y = window.frame.x, window.frame.y
    window:update()
    if dragCapture.isActive(window.moveGrip) then
        if not dragStartX then dragStartX, dragStartY = x, y end
    elseif dragStartX then
        local moved = x ~= dragStartX or y ~= dragStartY
        dragStartX, dragStartY = nil, nil
        if moved then
            data.slainTrackerPosition = { x = x, y = y }
            return true
        end
    end
    return false
end

return tracker
