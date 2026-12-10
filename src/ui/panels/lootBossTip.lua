-- Builds the boss names and slain marks for a Per Run loot heading.
local bosses = require("src/barrows/bosses").displayOrder
local lootBossTip = {}

-- Create the reusable rows for the current tooltip layer.
local function buildRows(layer)
    local rows = {}
    local font = config.Font.MUSEO_SANS_11PT_REGULAR
    for index, boss in ipairs(bosses) do
        local x = 10 + ((index - 1) % 2) * 88
        local y = 12 + ((index - 1) // 2) * 17
        local name = ui.Text.new(layer)
        name:SetPos(x, y)
        name:SetSize(78, 16)
        name.content = boss.name
        name.font = id.Font.MUSEO_SANS_11PT_REGULAR
        name.maxLines = 1
        name.clickthrough = true

        local strike = ui.Line.new(layer)
        strike:SetPos(x, y + 8)
        strike:SetSize(math.min(76, font:GetStringWidth(boss.name, false)), 1)
        strike.width = 1
        strike.rgba = 0xFF2626FF
        strike.clickthrough = true
        rows[index] = { name = name, strike = strike }
    end

    return function(entry)
        for index, boss in ipairs(bosses) do
            local row = rows[index]
            local unlocked = (boss.id ~= "akrisae" or entry.showAkrisae)
                and (boss.id ~= "linza" or entry.showLinza)
            row.name.rgba = not unlocked and 0x807A73FF
                or entry.slain[boss.id] and 0xA6A19CFF or 0xFFE6ADFF
            row.strike.hidden = not entry.slain[boss.id]
        end
    end
end

function lootBossTip.bind(tooltip, target, anchor, entry)
    tooltip:bindContent(target, {
        anchor = anchor, width = 188, height = 92, gap = 3, preferBelow = true,
    }, buildRows, entry)
end

return lootBossTip
