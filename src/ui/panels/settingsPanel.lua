-- Builds the Hub controls and requests settings changes on the Logic queue.
local settings = {}

-- Add a saved dock option. Queue the change so the current page can be rebuilt
-- after the checkbox hook finishes.
local function option(root, width, y, label, value, queue, change)
    local check = ui.Check.new(root)
    check:SetPos(8, y)
    check:SetSize(width - 16, 28)
    check.stylesheetID = id.StyleSheet.CHECKBOX_DEFAULT
    check.label = label
    check.value = value == true
    check.alignment = ui.CheckAlignMode.LEFT
    check.buttonSize = 18
    check:Subscribe(ui.Hook.ONBUTTONPRESSED, function()
        local checked = check.value
        queue(function() change(checked) end)
    end)
end

local function trackerTransparency(root, width, value, queue, change)
    local label = ui.Text.new(root)
    label:SetPos(8, 137)
    label:SetSize(width - 16, 20)
    label.content = "Window transparency"
    label.font = id.Font.MUSEO_SANS_15PT_REGULAR
    label.clickthrough = true

    local slider = ui.Slider.new(root)
    slider:SetPos(8, 158)
    slider:SetSize(width - 16, 50)
    slider.stylesheetID = id.StyleSheet.SLIDER_DEFAULT
    local minPercent, maxPercent, displayDivisor, stepPercent = 0, 100, 1, 1
    slider:Setup(minPercent, maxPercent, value, displayDivisor, stepPercent)

    -- A drag can emit multiple changes before Logic. Save only the latest.
    local latestValue
    slider:Subscribe(ui.Hook.ONSELECTIONCHANGED, function()
        local selected = slider.value
        latestValue = selected
        queue(function()
            if selected == latestValue then change(selected) end
        end)
    end)
end

-- Show presentation settings and saved-data controls; optional bosses follow quests.
function settings.build(root, width, data, queue, actions)
    option(root, width, 35, "Show Linza KC", data.showLinzaKC, queue, actions.setShowLinzaKC)
    option(root, width, 70, "Show combat styles", data.showCombatStyles, queue, actions.setShowCombatStyles)
    option(root, width, 105, "Show slain tracker", data.showSlainTracker, queue, actions.setShowSlainTracker)
    trackerTransparency(root, width, data.slainTrackerTransparency, queue, actions.setSlainTrackerTransparency)

    local reset = ui.Button.new(root)
    reset:SetPos(8, 215)
    reset:SetSize(width - 16, 26)
    reset.stylesheetID = id.StyleSheet.BUTTON_DEFAULT
    reset.label = "Reset Linza KC"
    local confirming = false
    reset:Subscribe(ui.Hook.ONBUTTONPRESSED, function()
        if not confirming then
            -- Arm the reset on the first click; leaving settings discards it.
            confirming = true
            reset.label = "Confirm Reset?"
            return
        end
        queue(actions.resetLinzaKills)
    end)

    local count = ui.Text.new(root)
    count:SetPos(8, 255)
    count:SetSize(width - 16, 20)
    count.content = "Current Linza KC: " .. data.linzaKills
    count.font = id.Font.MUSEO_SANS_15PT_REGULAR
    count.clickthrough = true

    local clearLoot = ui.Button.new(root)
    clearLoot:SetPos(8, 291)
    clearLoot:SetSize(width - 16, 26)
    clearLoot.stylesheetID = id.StyleSheet.BUTTON_DEFAULT
    clearLoot.label = "Clear loot"
    local confirmingLoot = false
    clearLoot:Subscribe(ui.Hook.ONBUTTONPRESSED, function()
        if not confirmingLoot then
            -- A page rebuild cancels confirmation, just like Reset Linza KC.
            confirmingLoot = true
            clearLoot.label = "Confirm Clear?"
            return
        end
        queue(actions.clearLoot)
    end)
end

return settings
