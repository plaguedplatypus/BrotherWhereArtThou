-- Owns the Barrows Loot tabs, scroll positions, and display of chest history and the collection log.
local attachment = require("src/ui/components/attachment")
local bosses = require("src/barrows/bosses").displayOrder
local collectionLog = require("src/barrows/collectionLog")
local compactTooltip = require("src/ui/components/compactTooltip")
local lootHistory = require("src/barrows/lootHistory")
local lootBossTip = require("src/ui/panels/lootBossTip")
local lootWindow = require("src/ui/windows/lootWindow")
local scrollView = require("src/ui/components/scrollView")

local loot = {}
local window, tooltip, panel, panelAttached, view, runs, clearedTrophyCount
local dirty = false
local activeTab, nextTab = "perRun", nil
local tabs = {
    { key = "perRun", label = "Per Run" },
    { key = "combined", label = "Combined" },
    { key = "log", label = "Log" },
}
local scrollY = { perRun = 0, combined = 0, log = 0 }
local shownWidth, shownHeight
local resizeWait = 0
local resizeQuietTicks = 3
local rows, rowLayer, firstMounted, lastMounted
local slotSize, columnGap, rowGap = 40, 9, 2
local gridInset, maxColumns = 9, 5
local gridWidth = maxColumns * slotSize + (maxColumns - 1) * columnGap + gridInset * 2
local minContentWidth = gridWidth + scrollView.barWidth
local titleHeight, tabsHeight = 24, 28
local scrollStep = 36

-- Queue a refresh after recorded chest history changes.
function loot.invalidate()
    dirty = true
end

-- Queue a redraw of the selected Log tab after its cached counts change.
function loot.invalidateLog()
    if activeTab == "log" then dirty = true end
end

-- Start a new chest or a replaced history at the top of the history tabs.
function loot.resetScroll()
    scrollY.perRun, scrollY.combined = 0, 0
    if activeTab ~= "log" and view and view.isAttached() then view:SetScrollPosition(0) end
end

-- Release the mounted tab and remember its scroll position.
local function clearPanel()
    if tooltip then tooltip:hide() end
    if view then
        scrollY[activeTab] = view.scrollY
        view:destroy()
    end
    if panelAttached and panelAttached() then panel:Destroy() end
    panel, panelAttached, view = nil, nil, nil
    rows, rowLayer, firstMounted, lastMounted = nil, nil, nil, nil
end

-- Release the window and discard references to its content.
local function clearWindow()
    clearPanel()
    if tooltip then tooltip:destroy(); tooltip = nil end
    if window then window:destroy() end
    window, runs, clearedTrophyCount = nil, nil, nil
    nextTab = nil
    dirty = false
    shownWidth, shownHeight, resizeWait = nil, nil, 0
end

-- Account changes and unload discard the old character's view state.
function loot.destroy()
    clearWindow()
    activeTab = "perRun"
    scrollY.perRun, scrollY.combined, scrollY.log = 0, 0, 0
end

-- Summarize the slain bosses in a saved run heading.
local function runTitle(entry, index)
    local title = "Run " .. index
    local slain = entry.slain
    local count = 0
    for _, boss in ipairs(bosses) do
        if slain[boss.id] then count = count + 1 end
    end
    if count == 1 and slain.linza then return title .. "  -  Linza Run" end

    local total = 6 + ((entry.showAkrisae or slain.akrisae) and 1 or 0)
        + ((entry.showLinza or slain.linza) and 1 or 0)
    return title .. "  -  Brothers slain: " .. count .. "/" .. total
end

-- Format a reward value with thousands separators and its gp unit.
local function formatCoins(value)
    local separated = string.format("%d", value):reverse():gsub("(%d%d%d)", "%1,")
    return separated:gsub(",$", ""):reverse() .. " gp"
end

-- Record logical rows first. Only visible rows need native components,
-- including when a long saved history exceeds the client's component budget.
local function makeRows(columns)
    local result, y = {}, 4
    local showLogCounts = activeTab == "log"
    local function add(row, height, gap)
        row.y, row.bottom = y, y + height
        result[#result + 1] = row
        y = row.bottom + (gap or 0)
    end
    local function grid(items)
        for first = 1, #items, columns do
            local rowColumns = showLogCounts and math.min(columns, #items - first + 1) or columns
            add({ items = items, firstItem = first, columns = rowColumns, showLogCounts = showLogCounts }, slotSize, rowGap)
        end
    end

    local empty = "No Barrows chest loot recorded yet."
    if showLogCounts then
        local sections, totalItems, collected, available = collectionLog.snapshot(runs, clearedTrophyCount)
        if available > 0 then
            add({ title = ("Collected: %d / %d"):format(collected, totalItems) }, titleHeight)
        end
        if available < totalItems then
            local message = available == 0 and "Collection log counts unavailable." or "Some item counts are unavailable."
            add({ title = message, plain = true }, titleHeight)
        end
        for index, section in ipairs(sections) do
            if index > 1 then
                y = y + 5
                add({ divider = true }, 1, 2)
            end
            add({ title = section.title }, titleHeight)
            grid(section.items)
        end
    elseif activeTab == "combined" then
        add({ title = "Current runs: " .. #runs }, titleHeight)
        local items, rewardValue, valuedRuns = lootHistory.combine(runs)
        if #runs == 0 then
            add({ title = empty, plain = true }, titleHeight)
        elseif valuedRuns == 0 then
            add({ title = "Reward value unavailable", plain = true }, titleHeight)
        else
            add({ title = "Total value: " .. formatCoins(rewardValue), plain = true }, titleHeight)
            if valuedRuns < #runs then
                add({ title = "Values recorded for " .. valuedRuns .. " of " .. #runs .. " runs", plain = true },
                    titleHeight)
            end
        end
        grid(items)
    elseif #runs == 0 then
        add({ title = empty, plain = true }, titleHeight)
    else
        for index = #runs, 1, -1 do
            local entry = runs[index]
            add({ title = runTitle(entry, index), entry = entry }, titleHeight)
            if entry.rewardValue ~= nil then
                add({ title = "Reward value: " .. formatCoins(entry.rewardValue), plain = true }, titleHeight)
            end
            grid(entry.items)
            if index > 1 then
                y = y + 10
                add({ divider = true }, 1, 11)
            end
        end
    end
    return result, y + 12
end

-- Create a text row label using the loot window's standard font.
local function text(parent, value, x, y, width, height)
    local label = ui.Text.new(parent)
    label:SetPos(x, y)
    label:SetSize(width, height)
    label.content = value
    label.font = id.Font.MUSEO_SANS_15PT_REGULAR
    label.alignVertical = ui.AlignMode.CENTRE
    label.clickthrough = true
    return label
end

-- Draw one row of item slots and bind its quantity tooltips.
local function drawGrid(canvas, row, y)
    for column = 1, row.columns do
        local x = gridInset + (column - 1) * (slotSize + columnGap)
        canvas:AddSprite(x, y, slotSize, slotSize, id.Sprite.RS3_INVENTORY_SLOT, 0xFFFFFFFF)
        local item = row.items[row.firstItem + column - 1]
        local itemConfig = item and config.Obj.FromID(math.floor(item.id))
        if itemConfig then
            local slot = ui.Layer.new(rowLayer)
            slot:SetPos(x, y)
            slot:SetSize(slotSize, slotSize)
            slot.clickthrough = false
            local sprite = ui.Sprite.new(slot)
            sprite:SetPos(4, 4)
            sprite:SetSize(32, 32)
            sprite:SetAssociatedObject(math.tointeger(itemConfig.id))
            local quantity = item.count and math.tointeger(item.count)
            if row.showLogCounts then
                if quantity and quantity > 0 then
                    sprite.associatedObjectQuantity = quantity
                    sprite.associatedObjectQuantityMode = ui.ObjectQuantityDisplayMode.ALWAYS
                else
                    sprite.associatedObjectQuantityMode = ui.ObjectQuantityDisplayMode.NEVER
                    sprite.alpha = 0.35
                end
            else
                sprite.associatedObjectQuantity = quantity
                sprite.associatedObjectQuantityMode = ui.ObjectQuantityDisplayMode.MULTIPLE
            end
            sprite.clickthrough = true

            local label = itemConfig.name or "Unknown item"
            if item.recorded then
                label = label .. " (recorded x" .. item.count .. ")"
            elseif item.count ~= nil then
                label = label .. " x" .. item.count
            else
                label = label .. " (count unavailable)"
            end
            if item.drops then
                local kcField = item.linza and "linzaKc" or "kc"
                local kcLabel = item.linza and "Linza KC" or "Barrows KC"
                local first = item.drops[1][kcField]
                local latest = item.drops[#item.drops][kcField]
                label = label .. "<br>First recorded " .. kcLabel .. ": " .. (first or "Unknown")
                    .. "<br>Latest recorded " .. kcLabel .. ": " .. (latest or "Unknown")
            end
            view:BindWheel(slot)
            tooltip:bindText(slot, label, {
                maxWidth = 190, gap = 3, centerText = true,
                anchor = function()
                    local origin = view.viewport.xyGlobal
                    return origin.x + x, origin.y + row.y - view.scrollY, slotSize, slotSize
                end,
            })
        end
    end
end

-- Draw a section heading and attach the slain-boss tooltip for saved runs.
local function drawTitle(row, y)
    local height = row.bottom - row.y
    local label = text(rowLayer, row.title, gridInset, y,
        math.max(1, view.contentWidth - gridInset * 2), height)
    label.rgba = row.plain and 0xF4E7D0FF or 0xF2CC79FF
    if row.entry then
        label.clickthrough = false
        label.enabled = true
        view:BindWheel(label)
        lootBossTip.bind(tooltip, label, function()
            local origin = view.viewport.xyGlobal
            return origin.x + gridInset, origin.y + row.y - view.scrollY, label.width, height
        end, row.entry)
    end
end

-- Find the first visible row by its bottom edge. A thumb drag can jump
-- anywhere in the history, so this search does not walk the skipped rows.
local function firstVisible(y)
    local low, high = 1, #rows + 1
    while low < high do
        local middle = (low + high) // 2
        if rows[middle].bottom <= y then low = middle + 1 else high = middle end
    end
    return low
end

-- Mount the rows that intersect the viewport and move them with the scroll position.
local function renderVisibleRows()
    local top, bottom = view.scrollY, view.scrollY + view.viewport.height
    local first = firstVisible(top)
    local last = first - 1
    while last < #rows and rows[last + 1].y < bottom do last = last + 1 end
    if first ~= firstMounted or last ~= lastMounted then
        tooltip:hide()
        if rowLayer then rowLayer:Destroy() end
        rowLayer = nil
        firstMounted, lastMounted = first, last
        if last < first then return end

        local origin = rows[first].y
        local height = rows[last].bottom - origin
        rowLayer = ui.Layer.new(view.content)
        rowLayer:SetSize(view.contentWidth, height)
        view:BindWheel(rowLayer)
        local canvas = ui.Canvas.new(rowLayer)
        canvas:SetSize(view.contentWidth, height)
        canvas.clickthrough = true
        for index = first, last do
            local row = rows[index]
            local y = row.y - origin
            if row.items then
                drawGrid(canvas, row, y)
            elseif row.divider then
                canvas:AddLine(gridInset, y, math.max(gridInset, view.contentWidth - gridInset), y, 1, 0x77654BFF)
            else
                drawTitle(row, y)
            end
        end
    end
    if rowLayer then rowLayer:SetPos(0, rows[first].y - top) end
end

-- Rebuild the tab bar and active tab within the current viewport dimensions.
local function build(width, height)
    local wheelTarget = view and not nextTab and view.wheelTarget or nil
    clearPanel()
    activeTab = nextTab or activeTab
    nextTab = nil
    panel = ui.Layer.new(window.viewport)
    panelAttached = attachment.track(panel)
    panel:SetSize(width, height)
    local tabGap = 4
    local buttonWidth = math.max(1, (width - tabGap * (#tabs + 1)) // #tabs)
    for index, tab in ipairs(tabs) do
        local button = ui.Button.new(panel)
        button:SetPos(tabGap + (index - 1) * (buttonWidth + tabGap), 0)
        button:SetSize(buttonWidth, 24)
        button.stylesheetID = id.StyleSheet.BUTTON_DEFAULT
        button.label = tab.label
        if tab.key == activeTab then
            local selected = ui.Rectangle.new(panel)
            selected:SetPos(button.x + 4, 22)
            selected:SetSize(math.max(1, buttonWidth - 8), 2)
            selected.fill = true
            selected.rgba = 0xD9B56EFF
            selected.clickthrough = true
        end
        button:Subscribe(ui.Hook.ONBUTTONPRESSED, function()
            nextTab = tab.key ~= activeTab and tab.key or nil
        end)
    end

    view = scrollView.new(panel, {
        y = tabsHeight, width = width, height = height - tabsHeight, scrollStep = scrollStep, virtual = true,
        barBottomInset = window.scrollbarBottomInset,
        onScroll = function() tooltip:hide() end,
    }, window.surface, window.isAttached)
    -- Leave space for the scrollbar when sizing the grid to avoid reflow
    -- when a new chest makes a previously short list scrollable.
    local availableWidth = width - scrollView.barWidth - gridInset * 2
    local columns = math.max(1, math.min(maxColumns, (availableWidth + columnGap) // (slotSize + columnGap)))
    local contentHeight
    rows, contentHeight = makeRows(columns)
    view:SetContentHeight(contentHeight)
    view:SetScrollPosition(scrollY[activeTab], wheelTarget)
    shownWidth, shownHeight = width, height
    resizeWait, dirty = 0, false
end

-- Clear transient input and tooltips while the loot window is hidden.
local function close(closedWindow)
    if window ~= closedWindow then return end
    nextTab = nil
    tooltip:hide()
    if view then view:updateInput() end
end

-- The backpack button opens a draggable, resizable window outside the Hub.
function loot.open(savedRuns, savedClearedTrophyCount)
    if window and not window.isAttached() then clearWindow() end
    if not window then
        window = lootWindow.new(close, minContentWidth)
        if not window then return end
        tooltip = compactTooltip.new(window.surface, window.isAttached)
        runs, clearedTrophyCount, dirty = savedRuns, savedClearedTrophyCount, true
    end
    window:show()
    loot.update(savedRuns, savedClearedTrophyCount)
end

-- Resize after dragging settles. Process tab changes and row rebuilds on
-- Logic so a panel never destroys the controls dispatching their own hooks.
function loot.update(savedRuns, savedClearedTrophyCount)
    if not window then return end
    if not window.isAttached() then
        clearWindow()
        return
    end
    if runs ~= savedRuns or clearedTrophyCount ~= savedClearedTrophyCount then
        runs, clearedTrophyCount = savedRuns, savedClearedTrophyCount
        loot.resetScroll()
        dirty = true
    end
    if not window.isOpen then return end

    window:update()
    local width, height = window.viewport.width, window.viewport.height
    if width < 1 or height <= tabsHeight then return end
    if width ~= shownWidth or height ~= shownHeight then
        shownWidth, shownHeight = width, height
        resizeWait = resizeQuietTicks
        dirty = true
    elseif resizeWait > 0 then
        resizeWait = resizeWait - 1
    end
    if not view or not view.isAttached() or nextTab or (resizeWait == 0 and dirty) then
        build(width, height)
    end
    view:updateInput()
    renderVisibleRows()
end

return loot
