-- Owns the Hub overview and Settings pages, including their shared scroll position.
local progress = require("src/ui/components/barrowsProgress")
local attachment = require("src/ui/components/attachment")
local compactTooltip = require("src/ui/components/compactTooltip")
local scrollView = require("src/ui/components/scrollView")
local settings = require("src/ui/panels/settingsPanel")

local dock = {}
local run, status, queue, openLoot, settingsActions
local contentParent, contentRoot, contentView
local tooltip
local hasContentParent, hasContentRoot
local contentScroll = 0
local contentWheelTarget
local page = "overview"
local contentDirty = true
local seenWidth, seenHeight
local resizeWait = 0
local resizeQuietTicks = 3
local contentMissingTicks = 0
local killCountRowHeight = 20
local killCountDividerSpace = 8

-- Make dock text click through so it cannot intercept nearby controls.
local function text(parent, value, x, y, width, height)
    local label = ui.Text.new(parent)
    label:SetPos(x, y)
    label:SetSize(width, height)
    label.content = value
    label.font = id.Font.MUSEO_SANS_15PT_REGULAR
    label.maxLines = 2
    label.clickthrough = true
    return label
end

-- Measure the icon in viewport coordinates so the tooltip follows scrolling.
local function infoIcon(view, width, y, name, message)
    local root = view.content
    local x = width - 29
    y = y + 1
    local icon = ui.Layer.new(root)
    icon:SetPos(x, y)
    icon:SetSize(18, 18)
    local sprite = ui.Sprite.new(icon)
    sprite:SetSize(18, 18)
    sprite.spriteID = id.Sprite.RS3_ICON_INFO
    sprite.clickthrough = true
    local label = name .. "<br>" .. message
    if tooltip then
        tooltip:bindText(icon, label, {
            maxWidth = 190, gap = 3, centerText = true,
            anchor = function()
                local point = view.viewport.xyGlobal
                return point.x + x, point.y + y - view.scrollY, 18, 18
            end,
        })
    end
end

-- Show quest status for the optional bosses when the game supplies it.
local function overviewPage(view, width, columns, rowOffset)
    local root = view.content
    progress.build(root, width, run, status, { columns = columns, top = 35 })
    local akrisaeStatus = "Unknown"
    if status.akrisaeQuestKnown then
        akrisaeStatus = run.showAkrisae and "Unlocked" or "Missing quest"
    end
    text(root, "Akrisae: " .. akrisaeStatus, 8, 146 + rowOffset, width - 43, 23)
    local linzaStatus = "Unknown"
    if status.linzaQuestKnown then
        linzaStatus = run.showLinza and "Unlocked" or "Missing quest"
    end
    text(root, "Linza: " .. linzaStatus, 8, 169 + rowOffset, width - 43, 23)
    progress.divider(root, width, 194 + rowOffset)
    text(root, "Barrows KC: " .. (status.barrowsCount or "?"),
        8, 200 + rowOffset, width - 16, 18)
    if run.showLinza then
        local linzaSectionY = 200 + rowOffset + killCountRowHeight
        progress.divider(root, width, linzaSectionY + 2)
        text(root, "Linza KC: " .. run.linzaKills, 8, linzaSectionY + killCountDividerSpace, width - 16, 18)
    end
    infoIcon(view, width, 146 + rowOffset, "Akrisae", "Requires Ritual of the Mahjarrat.")
    infoIcon(view, width, 169 + rowOffset, "Linza",
        "Requires Kindred Spirits.")
end

-- The Hub can replace its content child without unloading the interface.
local function hasContentUi()
    return hasContentRoot and hasContentRoot() and contentRoot.parent == contentParent
end

local function clearContent()
    if tooltip then tooltip:destroy(); tooltip = nil end
    -- The scroll grip may still be on the screen after the Hub replaces the page.
    if contentView then contentView:destroy() end
    if hasContentUi() then contentRoot:Destroy() end
    contentRoot, contentView, hasContentRoot = nil, nil, nil
end

-- Rebuild the dock after state or size changes. UI actions are queued so the
-- old component tree is never destroyed from one of its own callbacks.
local function buildContent()
    if not contentParent then return end
    if contentParent.width < 1 or contentParent.height < 1 then return end
    clearContent()
    local root = ui.Layer.new(contentParent, 0)
    root:SetSize(contentParent.width, contentParent.height)
    contentRoot = root
    hasContentRoot = attachment.track(root)
    -- The Hub clips a short dock. Scroll the page while its navigation stays put.
    local capture = ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_TOP)
    local tooltipHost = capture or ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__GAME_AREA)
    if page == "overview" and tooltipHost then
        -- The tooltip lives outside the clipped dock and can be detached separately.
        local tipAttached
        tooltip = compactTooltip.new(tooltipHost, function() return tipAttached() end)
        tipAttached = attachment.track(tooltip.layer)
    end
    local view = scrollView.new(root, {
        width = contentParent.width, height = math.max(1, contentParent.height - 32), scrollStep = 24,
        onScroll = function()
            if tooltip then tooltip:hide() end
        end,
    }, capture)
    contentView = view
    -- Classic's narrow fixed panel needs another row for the eight brothers.
    local columns = contentParent.width < 285 and 2 or 3
    local rowOffset = progress.gridHeight(columns) - progress.gridHeight(3)
    local linzaSpace = run.showLinza and killCountDividerSpace + killCountRowHeight or 0
    local pageHeight = page == "settings" and 288 or 224 + rowOffset + linzaSpace
    view:SetContentHeight(pageHeight)
    local width = view.contentWidth
    local owner = view.content
    local title = text(owner,
        page == "settings" and "SETTINGS" or "BROTHER WHERE ART THOU",
        8, 5, width - 8, 18)
    title.font = id.Font.CINZEL_12PT_BOLD
    title.colour = Vector4.new(0.95, 0.75, 0.38, 1)
    title.alignVertical = ui.AlignMode.CENTRE
    title.maxLines = 1
    -- Account changes clear the shared queue. Also drop actions if the Hub
    -- has replaced, hidden, or rebuilt the page that queued them.
    local function queueForPage(action)
        queue(function()
            if contentRoot == root and hasContentUi() and root.visibleGlobal then action() end
        end)
    end
    if page == "settings" then
        settings.build(owner, width, run, queueForPage, settingsActions)
    else
        overviewPage(view, width, columns, rowOffset)
    end
    view:BindWheel()
    view:SetScrollPosition(contentScroll, contentWheelTarget)

    -- The backpack opens a separate loot window; the settings cog still
    -- changes pages inside the Hub and becomes a back arrow there.
    local function addNavigationButton(x, spriteId, action)
        local button = ui.Button.new(root)
        button:SetPos(x, contentParent.height - 30)
        button:SetSize(26, 26)
        button.stylesheetID = id.StyleSheet.BUTTON_DEFAULT
        button:Subscribe(ui.Hook.ONBUTTONPRESSED, function()
            queueForPage(action)
        end)
        -- Buttons are not containers, so the icon sits on top and clicks through.
        local icon = ui.Sprite.new(root)
        icon:SetPos(x + 3, contentParent.height - 27)
        icon:SetSize(20, 20)
        icon.spriteID = spriteId
        icon.clickthrough = true
    end
    addNavigationButton(4, id.Sprite.RS3_MENU_ICON_BACKPACK_NORMAL, openLoot)
    addNavigationButton(contentParent.width - 30, page == "settings" and id.Sprite.RS3_ICON_BACK_32PX_0
        or id.Sprite.RS3_ICON_PLUGIN_HUB_SETTINGS_ACTIVE, function()
        page = page == "settings" and "overview" or "settings"
        contentScroll = 0
        contentWheelTarget = nil
        contentDirty = true
    end)
    contentDirty = false
end

-- Read shared run state and status when rebuilding. Queue UI actions so they
-- can run after the current hook returns.
function dock.start(data, overviewStatus, queueAction, showLoot, actions)
    run, status, queue, openLoot, settingsActions = data, overviewStatus, queueAction, showLoot, actions
end

-- Remember the old page's scroll before account changes or queued actions.
function dock.rememberScroll()
    if contentView and hasContentUi() then
        contentScroll = contentView.scrollY
        contentWheelTarget = contentView.wheelTarget
    else
        contentWheelTarget = nil
    end
end

function dock.reset()
    page = "overview"
    contentScroll = 0
    contentWheelTarget = nil
    contentDirty = true
end

function dock.invalidate()
    contentDirty = true
end

function dock.open(parent)
    dock.rememberScroll()
    clearContent()
    contentWheelTarget = nil
    contentParent = parent
    hasContentParent = attachment.track(parent)
    contentDirty = true
    seenWidth, seenHeight = contentParent.width, contentParent.height
    resizeWait = 0
    contentMissingTicks = 0
    -- The Hub has already cleared this layer, so redraw it immediately.
    buildContent()
end

function dock.update()
    -- A switched Hub page can leave its old parent alive after our dock is
    -- cleared. A brief child lookup miss during resize should not close it.
    if hasContentParent and not hasContentParent() then
        dock.stop()
    elseif contentRoot and not hasContentUi() then
        contentMissingTicks = contentMissingTicks + 1
        if contentMissingTicks >= resizeQuietTicks then
            dock.stop()
        end
    else
        contentMissingTicks = 0
    end
    -- The Hub can keep this parent alive after switching plugins. Only resize
    -- our dock while its child still belongs to the active content layer.
    if contentParent and (not contentRoot or hasContentUi()) then
        local width, height = contentParent.width, contentParent.height
        if width ~= seenWidth or height ~= seenHeight then
            seenWidth, seenHeight = width, height
            resizeWait = resizeQuietTicks
            contentDirty = true
            -- Keep an owned dock visible while the Hub changes its size.
            if contentRoot and width > 0 and height > 0 then
                contentRoot:SetSize(width, height)
            end
        elseif resizeWait > 0 then
            resizeWait = resizeWait - 1
        end
        if not contentRoot or (resizeWait == 0 and (contentDirty
            or contentRoot.width ~= width or contentRoot.height ~= height)) then
            buildContent()
        end
    end
    if contentView then contentView:updateInput() end
end

-- The Hub owns the parent and may have already cleared the dock.
function dock.stop()
    clearContent()
    contentParent, hasContentParent = nil, nil
end

return dock
