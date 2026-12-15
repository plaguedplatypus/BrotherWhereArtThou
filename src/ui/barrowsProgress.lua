-- Renders the Barrows boss grid and slain counts for the Hub and floating tracker.
local bossOrder = require("src/barrows/bosses").displayOrder
local progress = {}
local rowHeight = 18

-- Progress labels leave pointer input to their host.
local function text(parent, value, x, y, width, height, font)
    local label = ui.Text.new(parent)
    label:SetPos(x, y)
    label:SetSize(width, height)
    label.content = value
    label.font = font or id.Font.MUSEO_SANS_15PT_REGULAR
    label.maxLines = font and 1 or 2
    label.clickthrough = true
    return label
end

-- Draw the red strike used for slain brothers.
local function redLine(parent, x, centerY, width)
    local thickness = 3
    local strike = ui.Rectangle.new(parent)
    strike:SetPos(x, centerY - math.floor(thickness / 2))
    strike:SetSize(width, thickness)
    strike.fill = true
    strike.rgba = 0xFF2626FF
    strike.clickthrough = true
    return strike
end

-- Divide the progress and overview sections.
function progress.divider(root, width, y)
    local line = ui.Rectangle.new(root)
    line:SetPos(8, y)
    line:SetSize(width - 16, 1)
    line.fill = true
    line.colour = Vector4.new(0.37, 0.34, 0.29, 0.85)
    line.clickthrough = true
    return line
end

function progress.gridHeight(columns)
    return math.ceil(#bossOrder / columns) * rowHeight
end

-- Build the grid and return a refresh function and the divider. The floating
-- tracker keeps these components mounted as kill and quest status change.
function progress.build(root, width, run, status, layout)
    local columns = layout.columns
    local compact = layout.compact
    local cellHeight = compact and 16 or rowHeight
    local cellWidth = math.floor((width - 16) / columns)
    local nameFontID = compact and id.Font.VERDANA_13PT_BOLD or id.Font.NOTO_SANS_13PT_BOLD_OUTLINE
    local nameFont = config.Font.FromID(nameFontID)
    local counterFontID = compact and nameFontID or nil
    local rows = {}
    local highlightPadding = 3
    local maxNameWidth = math.max(1, cellWidth - 2 * highlightPadding)

    for index, boss in ipairs(bossOrder) do
        local x = 8 + ((index - 1) % columns) * cellWidth
        local y = layout.top + math.floor((index - 1) / columns) * cellHeight
        -- The highlight and strike follow the rendered name within its column.
        local nameWidth = math.min(maxNameWidth, nameFont:GetStringWidth(boss.name))
        local nameX = compact and x + math.floor((cellWidth - nameWidth) / 2) or x
        local highlightX = nameX - highlightPadding
        local highlightWidth = nameWidth + 2 * highlightPadding

        local backing = ui.Rectangle.new(root)
        backing:SetPos(highlightX, y + 1)
        backing:SetSize(highlightWidth, cellHeight - 2)
        backing.fill = true
        backing.rgba = compact and 0x483415FF or 0x6B4A0A80
        backing.clickthrough = true

        local outline = ui.Rectangle.new(root)
        outline:SetPos(highlightX, y + 1)
        outline:SetSize(highlightWidth, cellHeight - 2)
        outline.fill = false
        outline.outlineThickness = 1
        outline.rgba = 0xFFC74AFF
        outline.clickthrough = true

        -- Leave one extra pixel of label space for rasterization at the right edge.
        local label = text(root, boss.name, nameX, y, nameWidth + 1, cellHeight, nameFontID)
        label.alignVertical = ui.AlignMode.CENTRE
        local strike = redLine(root, nameX, y + math.floor(cellHeight / 2), nameWidth)
        rows[index] = { label = label, strike = strike, backing = backing, outline = outline }
    end

    local listBottom = layout.top + math.ceil(#bossOrder / columns) * cellHeight
    local separator = progress.divider(root, width, listBottom + 2)
    local countsY = listBottom + (compact and 6 or 8)
    local countHeight = compact and cellHeight or 20
    local brothers = text(root, "", 8, countsY, width - 16, countHeight, counterFontID)
    local creaturesY = compact and countsY or countsY + 21
    local creatures = text(root, "", 8, creaturesY, width - 16, countHeight, counterFontID)
    local barrows, linza
    local killCountRowY = countsY + countHeight
    if compact then
        barrows = text(root, "", 8, killCountRowY, width - 16, countHeight, counterFontID)
        linza = text(root, "", 8, killCountRowY, width - 16, countHeight, counterFontID)
    else
        progress.divider(root, width, countsY + 43)
    end

    -- Keep the right edge fixed as counter values gain digits.
    local function alignRight(counter, y)
        local textWidth = nameFont:GetStringWidth(counter.content) + 1
        counter:SetPos(width - 8 - textWidth, y)
        counter:SetSize(textWidth, countHeight)
    end

    local function update(data, currentStatus)
        local total, slain = 0, 0
        for index, boss in ipairs(bossOrder) do
            local row = rows[index]
            local unlocked = (boss.id ~= "akrisae" or data.showAkrisae)
                and (boss.id ~= "linza" or data.showLinza)
            local selected = unlocked and data.selected == boss.id
            local killed = data.slain[boss.id] == true
            if unlocked then
                total = total + 1
                if killed then slain = slain + 1 end
            end
            row.backing.hidden = not selected
            row.outline.hidden = not selected
            row.strike.hidden = not killed
            row.label.rgba = selected and (compact and killed and 0xCFBD78FF or 0xFFEB8FFF)
                or killed and (compact and 0xC0B6A4FF or 0xA6A19CFF)
                or not unlocked and 0x8C8782FF or 0xFFE6ADFF
        end

        brothers.content = "Brothers slain: " .. slain .. "/" .. (compact and #bossOrder or total)
        creatures.content = "Creatures slain: " .. (currentStatus.creatureCount or "?")
        if compact then
            alignRight(creatures, creaturesY)
            barrows.content = "Barrows KC: " .. (currentStatus.barrowsCount or "?")
            linza.content = "Linza KC: " .. data.linzaKills
            linza.hidden = not data.showLinzaKC
            alignRight(linza, killCountRowY)
        end
    end

    update(run, status)
    return update, separator, killCountRowY
end

return progress
