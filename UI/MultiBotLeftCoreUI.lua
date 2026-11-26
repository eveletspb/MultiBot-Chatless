if not MultiBot then return end

local MODE_FRAME_NAME = "Mode"
local MODE_BUTTON_NAME = "Mode"
local MODE_BUTTON_ICON = "Interface\\AddOns\\MultiBot\\Icons\\mode_passive.blp"
local GRIND_ICON = "Interface\\AddOns\\MultiBot\\Icons\\mode_grind.blp"
local PASSIVE_COMMAND = "co +passive,?"
local GRIND_COMMAND = "nc +grind,-passive,-stay,?"
local MODE_FRAME_X = -172
local MODE_FRAME_Y = 34
local MOVEMENT_ICON = "ability_rogue_sprint"

local TANK_MODES = {
    { name = "Attack", command = "@tank do attack my target", icon = "ability_warrior_shieldbash" },
    { name = "PullBack", command = "@tank pull back", icon = "ability_hunter_disengage" },
}

local function runModeCommand(button, command, onApplied)
    button.commandError = nil
    local sent = MultiBot.ActionToGroup(command, function(result)
        if result.status == "ok" or result.status == "legacy" then
            onApplied()
        else
            button.commandError = MultiBot.Comm.GetBridgeCommandReasonText(result.reason)
        end
    end)
    if not sent then
        button.commandError = string.format(MultiBot.L("strategy.warning.refused", "Strategy command refused - %s"), command)
    end
    return sent
end

local function createTankerUI(tLeft)
    local button = tLeft.addButton("Tanker", -238, 0, TANK_MODES[1].icon, "")
    local menu = tLeft.addFrame("Tanker", -240, 34)
    menu:Hide()

    local function selectMode(mode)
        button.setButton(mode.icon, MultiBot.L("tips.tanker." .. mode.name))
        button.doLeft = function()
            MultiBot.ActionToGroup(mode.command)
        end
        menu:Hide()
        if MultiBot.RequestClickBlockerUpdate then
            MultiBot.RequestClickBlockerUpdate(menu)
        end
    end

    button.doRight = function()
        MultiBot.ShowHideSwitch(menu)
    end

    selectMode(TANK_MODES[1])
    for index, mode in ipairs(TANK_MODES) do
        local option = menu.addButton(mode.name, 0, (index - 1) * 30, mode.icon, MultiBot.L("tips.tanker." .. mode.name))
        option.doLeft = function()
            selectMode(mode)
            MultiBot.SetSavedMainBarValue("TankerMode", mode.name)
        end
    end
end

local function createModeUI(tLeft)
    local modeButton = tLeft.addButton(MODE_BUTTON_NAME, -170, 0, MODE_BUTTON_ICON, MultiBot.L("tips.mode.master")).setDisable()

    local function applyMode(grind, enabled)
        if grind == nil then grind = modeButton.grind end
        modeButton.grind = grind
        modeButton.setTexture(grind and GRIND_ICON or MODE_BUTTON_ICON)
        if enabled then
            modeButton.setEnable()
        else
            modeButton.setDisable()
        end
    end
    tLeft.applyGroupMode = applyMode

    modeButton.doRight = function(button)
        MultiBot.ShowHideSwitch(button.parent.frames[MODE_FRAME_NAME])
    end

    modeButton.doLeft = function(button)
        local grind, enabled = button.grind, not button.state
        local command = grind and (enabled and GRIND_COMMAND or "follow")
            or (enabled and PASSIVE_COMMAND or "co -passive,?")
        runModeCommand(button, command, function()
            applyMode(grind, enabled)
        end)
    end
    local modeFrame = tLeft.addFrame(MODE_FRAME_NAME, MODE_FRAME_X, MODE_FRAME_Y)
    modeFrame:Hide()

    modeFrame.addButton("Passive", 0, 0, MODE_BUTTON_ICON, MultiBot.L("tips.mode.passive")).doLeft = function(button)
        runModeCommand(modeButton, PASSIVE_COMMAND, function()
            MultiBot.Select(tLeft, MODE_FRAME_NAME, button.texture)
            applyMode(false, true)
        end)
    end

    modeFrame.addButton("Grind", 0, 30, GRIND_ICON, MultiBot.L("tips.mode.grind")).doLeft = function(button)
        runModeCommand(modeButton, GRIND_COMMAND, function()
            MultiBot.Select(tLeft, MODE_FRAME_NAME, button.texture)
            applyMode(true, true)
        end)
    end
end

local function createStayFollowUI(tLeft)
    local stay = tLeft.addButton("Stay", -136, 0, MOVEMENT_ICON, MultiBot.L("tips.stallow.stay")).setEnable(false)
    local follow = tLeft.addButton("Follow", -136, 0, MOVEMENT_ICON, MultiBot.L("tips.stallow.follow")).setDisable(false).doHide()
    local expandStay = tLeft.addButton("ExpandStay", -136, 0, MOVEMENT_ICON, MultiBot.tips.expand.stay).setEnable(false).doHide()
    local expandFollow = tLeft.addButton("ExpandFollow", -170, 0, MOVEMENT_ICON, MultiBot.tips.expand.follow).setEnable().doHide()

    local function applyFollowing(following)
        tLeft.following = following
        if following then
            expandStay.setDisable().setEnable(false)
            expandFollow.setEnable()
        else
            expandStay.setEnable().setDisable(false)
            expandFollow.setDisable()
        end
        if not expandStay:IsShown() then
            if following then
                follow.doHide()
                stay.doShow()
            else
                stay.doHide()
                follow.doShow()
            end
        end
    end
    tLeft.applyFollowing = applyFollowing

    local function changeMovement(button, command)
        runModeCommand(button, command, function()
            applyFollowing(command == "follow")
        end)
    end

    stay.doLeft = function(button) changeMovement(button, "stay") end
    expandStay.doLeft = stay.doLeft
    follow.doLeft = function(button) changeMovement(button, "follow") end
    expandFollow.doLeft = follow.doLeft
end

local function hasStrategy(list, name)
    for strategy in list:gmatch("[^,]+") do
        if strategy:match("^%s*(.-)%s*$") == name then
            return true
        end
    end
    return false
end

local function applyGroupStrategies(tLeft, states)
    local raidCount = GetNumRaidMembers()
    local prefix, count = "raid", raidCount
    if raidCount == 0 then
        prefix, count = "party", GetNumPartyMembers()
    end

    local bots, grinding, passive, staying, following = 0, 0, 0, 0, 0
    for index = 1, count do
        local name = UnitName(prefix .. index)
        local state = name and states[name:lower()]
        if state then
            bots = bots + 1
            if hasStrategy(state.normal, "grind") then grinding = grinding + 1 end
            if hasStrategy(state.combat, "passive") then passive = passive + 1 end
            if hasStrategy(state.normal, "stay") then
                staying = staying + 1
            elseif hasStrategy(state.normal, "follow") then
                following = following + 1
            end
        end
    end
    if bots == 0 then return end
    if grinding == bots then
        tLeft.applyGroupMode(true, true)
    elseif passive == bots then
        tLeft.applyGroupMode(false, true)
    else
        tLeft.applyGroupMode(nil, false)
    end
    if staying == bots or following == bots then
        tLeft.applyFollowing(following == bots)
    end
end

function MultiBot.InitializeLeftCoreUI(tLeft)
    if not tLeft or not tLeft.addButton or not tLeft.addFrame then
        return nil
    end

    if MultiBot.BuildBotRTIActionUI then
        MultiBot.BuildBotRTIActionUI(tLeft, -306, 0)
    end

    if MultiBot.BuildDisperseUI then
        MultiBot.BuildDisperseUI(tLeft)
    end

    if MultiBot.BuildLootUI then
        MultiBot.BuildLootUI(tLeft)
    end

    createTankerUI(tLeft)

    createModeUI(tLeft)
    createStayFollowUI(tLeft)
    MultiBot.OnBridgeGroupStrategies = function(states)
        applyGroupStrategies(tLeft, states)
    end

    if MultiBot.BindShiftRightSwapButtons then
        MultiBot.BindShiftRightSwapButtons(tLeft, "LeftRoot", {
            { name = "BotRTI", id = "BotRTIActionButton", frameName = "BotRTIAction" },
            { name = "Disperse", frameName = "DisperseMenu" },
            { name = "Loot", frameName = "LootMenu" },
            { name = "Tanker", frameName = "Tanker" },
            { name = "Mode", frameName = "Mode" },
            { name = "Stay" },
            { name = "Follow" },
        })
    end

    return tLeft
end
