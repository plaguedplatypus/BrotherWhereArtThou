-- Renders the shared hovering boss label for mounds and sarcophagi.
local bossLabel = {}

local styleSprites = {
    melee = id.Sprite.RS3_RIBBON_ICON_ABILITY_MELEE_60_72_0,
    ranged = id.Sprite.RS3_RIBBON_ICON_ABILITY_RANGED_60_72_0,
    magic = id.Sprite.RS3_RIBBON_ICON_ABILITY_MAGIC_ABILITY_60_72_0
}
local slainSprite = id.Sprite.RS_MINIGAME_BARROWS_BULLET_GRAVESTONE

local cornerWidth, cornerHeight = 10, 10
local contentWidth, iconSize = 85, 18
local iconGap = 4
local captionGap, captionHeight = 2, 14
bossLabel.width = contentWidth + 2 * cornerWidth
bossLabel.height = iconSize + 2 * cornerHeight
bossLabel.captionSpace = captionGap + captionHeight

local frameSprites = {
    { id.Sprite.AIF_EXAMINE_TEXT_FRAME_1_0, id.Sprite.AIF_EXAMINE_TEXT_FRAME_1_1, id.Sprite.AIF_EXAMINE_TEXT_FRAME_1_2 },
    { id.Sprite.AIF_EXAMINE_TEXT_FRAME_1_3, id.Sprite.AIF_EXAMINE_TEXT_FRAME_1_4, id.Sprite.AIF_EXAMINE_TEXT_FRAME_1_5 },
    { id.Sprite.AIF_EXAMINE_TEXT_FRAME_1_6, id.Sprite.AIF_EXAMINE_TEXT_FRAME_1_7, id.Sprite.AIF_EXAMINE_TEXT_FRAME_1_8 }
}
local bronzeTrim, goldTrim = 0xAF9023, 0xFFE897
local tunnelBackgroundColour = Vector4.new(0.42, 0.29, 0.04, 0.50)
local nameFontID = id.Font.MENU_FONT_SMALL

-- Parent-relative edges keep the corners fixed when the caption adds height.
local function buildFrame(root)
    local fillInsetX, fillInsetY = cornerWidth - 1, cornerHeight - 1
    local background = ui.Rectangle.new(root)
    background:SetPos(fillInsetX, fillInsetY)
    background:SetSize(-2 * fillInsetX, -2 * fillInsetY, 1, 1)
    background.fill = true
    background.colour = tunnelBackgroundColour
    background.clickthrough = true
    background.hidden = true

    local x = { 0, cornerWidth, -cornerWidth }
    local y = { 0, cornerHeight, -cornerHeight }
    local widths = { cornerWidth, -2 * cornerWidth, cornerWidth }
    local heights = { cornerHeight, -2 * cornerHeight, cornerHeight }
    local trim = {}
    for row, sprites in ipairs(frameSprites) do
        for column, spriteID in ipairs(sprites) do
            if spriteID then
                local piece = ui.Sprite.new(root)
                piece:SetPos(x[column], y[row], column == 3 and 1 or 0, row == 3 and 1 or 0)
                piece:SetSize(widths[column], heights[row], column == 2 and 1 or 0, row == 2 and 1 or 0)
                piece.spriteID = spriteID
                piece.clickthrough = true
                piece.rgb = bronzeTrim
                trim[#trim + 1] = piece
            end
        end
    end
    return trim, background
end

local function text(root, content)
    local label = ui.Text.new(root)
    label.content = content
    label.font = nameFontID
    label:AlignTo(ui.AlignMode.CENTRE)
    label.maxLines = 1
    label.isShadowed = true
    label.clickthrough = true
    return label
end

-- The caller owns the root's screen position, visibility, and lifetime.
function bossLabel.new(parent, boss)
    local root = ui.Layer.new(parent)
    root:SetSize(bossLabel.width, bossLabel.height)
    root.clickthrough = true
    root.hidden = true
    local trim, background = buildFrame(root)

    local icon = ui.Sprite.new(root)
    icon:SetSize(iconSize, iconSize)
    icon.clickthrough = true
    local styleSprite = styleSprites[boss.style]
    icon.spriteID = styleSprite

    local name = text(root, boss.name)
    local font = config.Font.FromID(nameFontID)
    local nameWidth = math.min(contentWidth - iconSize - iconGap - 1, font:GetStringWidth(boss.name))
    name:SetSize(nameWidth + 1, iconSize)

    local strike = ui.Line.new(root)
    strike:SetSize(nameWidth, 1)
    strike.invert = false
    strike.width = 2
    strike.colour = Vector4.new(1, 0.15, 0.15, 1)
    strike.clickthrough = true
    strike.hidden = true

    local tunnel = text(root, "*Tunnel*")
    tunnel:SetPos(cornerWidth, cornerHeight + iconSize + captionGap)
    tunnel:SetSize(contentWidth, captionHeight)
    tunnel.colour = Vector4.new(1, 0.86, 0.48, 1)
    tunnel.hidden = true

    return {
        root = root, name = name, nameWidth = nameWidth, trim = trim, background = background,
        icon = icon, styleSprite = styleSprite, strike = strike, tunnel = tunnel
    }
end

-- Refresh the existing components only when the displayed state changes.
function bossLabel.update(label, slain, selected, showCombatStyles)
    if label.slain == slain and label.selected == selected
        and label.showCombatStyles == showCombatStyles then return end

    if label.selected ~= selected then
        local tint = selected and goldTrim or bronzeTrim
        for _, piece in ipairs(label.trim) do piece.rgb = tint end
        label.background.hidden = not selected
        label.tunnel.hidden = not selected
        label.root:SetHeight(bossLabel.height + (selected and bossLabel.captionSpace or 0))
    end
    label.slain, label.selected, label.showCombatStyles = slain, selected, showCombatStyles
    label.name.colour = selected and Vector4.new(1, 0.92, 0.56, 1)
        or slain and Vector4.new(0.65, 0.63, 0.61, 1)
        or Vector4.new(1, 0.90, 0.68, 1)

    -- Tombstones represent slain status even when combat style icons are hidden.
    local showIcon = slain or showCombatStyles
    label.icon.spriteID = slain and slainSprite or label.styleSprite
    label.icon.hidden = not showIcon
    local iconSpace = showIcon and iconSize + iconGap or 0
    local groupX = math.floor((bossLabel.width - label.nameWidth - iconSpace) / 2)
    local nameX = groupX + iconSpace
    label.icon:SetPos(groupX, cornerHeight)
    label.name:SetPos(nameX, cornerHeight)
    label.strike:SetPos(nameX, bossLabel.height / 2)
    label.strike.hidden = not slain
end

return bossLabel
