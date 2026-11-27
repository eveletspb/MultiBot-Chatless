-- Run from the addon root: luajit tests/tank_pull_modes.lua
local sent, saved, notices = {}, {}, {}
local raidMembers, partyMembers = 0, 4
GetNumRaidMembers = function() return raidMembers end
GetNumPartyMembers = function() return partyMembers end
GetTime = function() return 1 end
SendChatMessage = function() error("Unexpected chat fallback") end

MultiBot = { tips = { expand = {} } }
dofile("Core/MultiBotEngine.lua")
dofile("Core/MultiBotComm.lua")
MultiBot.L = function(key) return key end
MultiBot.SetSavedMainBarValue = function(key, value) saved[key] = value end
MultiBot.NotifyBridgeCommandResult = function(result) notices[#notices + 1] = result end
MultiBot.Comm.Send = function(opcode, payload)
    assert(opcode == "RUN")
    sent[#sent + 1] = payload
    return true
end
MultiBot.bridge.connected = true
MultiBot.bridge.groupOrderCapable = true

local function newFrame(parent)
    local frame = { parent = parent, buttons = {}, frames = {}, shown = true }
    function frame:Hide() self.shown = false end
    function frame:Show() self.shown = true end
    function frame:IsVisible() return self.shown end
    frame.addButton = function(name, x, y, icon, tip)
        local button = { parent = frame, texture = icon, tip = tip, shown = true }
        button.setButton = function(texture, tooltip)
            button.texture, button.tip = texture, tooltip
        end
        button.setTexture = function(texture) button.texture = texture end
        button.setEnable = function() button.state = true; return button end
        button.setDisable = function() button.state = false; return button end
        button.IsShown = function() return button.shown end
        button.doHide = function() button.shown = false; return button end
        button.doShow = function() button.shown = true; return button end
        frame.buttons[name] = button
        return button
    end
    frame.addFrame = function(name)
        local child = newFrame(frame)
        frame.frames[name] = child
        return child
    end
    return frame
end

MultiBot.BindShiftRightSwapButtons = function(_, _, entries)
    for _, entry in ipairs(entries) do
        if entry.name == "Tanker" then assert(entry.frameName == "Tanker") end
    end
end
dofile("UI/MultiBotLeftCoreUI.lua")
local left = newFrame()
MultiBot.InitializeLeftCoreUI(left)
local shield, menu = left.buttons.Tanker, left.frames.Tanker
assert(not menu.shown and #sent == 0)
assert(menu.buttons.Pull == nil, "Only the original shield and Pull back belong in this menu")
assert(shield.texture == "ability_warrior_shieldbash")
assert(menu.buttons.PullBack.texture ~= shield.texture)
shield.doLeft()
assert(sent[1]:find("~@tank do attack my target$"))
MultiBot.bridge.groupOrderCommands = {}

for _, mode in ipairs({ { "PullBack", "pull back" }, { "Attack", "do attack my target" } }) do
    local before = #sent
    shield.doRight()
    assert(menu.shown)
    menu.buttons[mode[1]].doLeft()
    assert(not menu.shown and #sent == before, "Selecting a mode must not attack")
    assert(saved.TankerMode == mode[1])
    assert(shield.tip == "tips.tanker." .. mode[1])
    assert(shield.texture == menu.buttons[mode[1]].texture)
    shield.doLeft()
    assert(#sent == before + 1)
    assert(sent[#sent]:find("^GROUP_ORDER~PARTY~"))
    assert(sent[#sent]:find("~@tank " .. mode[2] .. "$"))
    local token, command = sent[#sent]:match("^GROUP_ORDER~PARTY~~([^~]+)~(.+)$")
    assert(MultiBot.Comm.HandleGroupOrderAddonMessage("GROUP_ORDER_ACK",
        "PARTY~~" .. token .. "~" .. command .. "~1~1~0~OK"))
    assert(not MultiBot.bridge.groupOrderCommands[token])
    assert(notices[#notices].status == "ok")
end

raidMembers = 10
menu.buttons.PullBack.doLeft()
shield.doLeft()
assert(sent[#sent]:find("^GROUP_ORDER~RAID~"))
local before = #sent
shield.doLeft()
assert(#sent == before, "An outstanding identical order must not be duplicated")
MultiBot.bridge.groupOrderCommands = {}
assert(not MultiBot.Comm.RunGroupOrderCommand("PARTY", "", "@tank pull back; follow"))
assert(not MultiBot.Comm.RunGroupOrderCommand("BOT", "", "@tank pull back"))

MultiBot.bridge.connected = false
MultiBot.allowLegacyChatFallback = true
assert(not MultiBot.ActionToGroup("@tank pull"))
assert(not MultiBot.ActionToGroup("@tank pull back"))
assert(notices[#notices].reason == "BRIDGE_UNAVAILABLE")
MultiBot.bridge.connected = true
raidMembers, partyMembers = 0, 0
assert(not MultiBot.ActionToGroup("@tank pull back"))
assert(notices[#notices].reason == "NO_GROUP")
assert(#sent == before)

partyMembers = 4
MultiBot.bridge.strategyMutationCapable = true
local finishStrategy
MultiBot.Comm.RunStrategyCommand = function(_, _, _, _, callback)
    finishStrategy = callback
    return "test-strategy"
end
MultiBot.Comm.RequestStates = function() return true end
local mode = left.buttons.Mode
local feedback = {}
UIErrorsFrame = { AddMessage = function(_, message) feedback[#feedback + 1] = message end }
DEFAULT_CHAT_FRAME = { AddMessage = function() error("Unexpected command feedback in chat") end }
mode.doLeft(mode)
assert(mode.state == false, "Sending a strategy command does not enable the mode")
finishStrategy({ status = "failed", reason = "FORBIDDEN" })
assert(mode.state == false, "Rejected strategy leaves the button off")
assert(mode.commandError and #feedback == 0, "Rejection stays on the button")
left.frames.Mode.buttons.Passive.doLeft(left.frames.Mode.buttons.Passive)
assert(mode.state == false, "Selecting Passive waits for the bridge")
finishStrategy({ status = "ok" })
assert(mode.state == true and not mode.commandError, "An accepted strategy enables the mode")
mode.doLeft(mode)
assert(mode.state == true, "Disabling also waits for the bridge")
finishStrategy({ status = "ok" })
assert(mode.state == false, "An accepted disable clears the mode")

UnitName = function(unit) return unit == "party1" and "Bot" or nil end
MultiBot.OnBridgeGroupStrategies({
    bot = { combat = "", normal = "loot, grind, stay, follow" },
})
assert(mode.state and mode.grind, "Initial Grind state comes from the bot snapshot")
assert(left.buttons.Follow.shown and not left.buttons.Follow.state, "Stay takes precedence over follow")
assert(left.buttons.Stay.texture == left.buttons.Follow.texture, "Both movement states show the same boot")
MultiBot.OnBridgeGroupStrategies({ bot = { combat = "", normal = "follow" } })
assert(not mode.state and left.buttons.Stay.shown and left.buttons.Stay.state)

local grind = left.frames.Mode.buttons.Grind
grind.doLeft(grind)
assert(not mode.state, "Sending Grind does not enable the mode")
finishStrategy({ status = "ok" })
assert(mode.state and mode.grind, "Accepted Grind enables the mode")

raidMembers, partyMembers = 5, 0
local stay, follow = left.buttons.Stay, left.buttons.Follow
for _, movement in ipairs({ { stay, "stay", follow }, { follow, "follow", stay } }) do
    local button, command, nextButton = unpack(movement)
    button.doLeft(button)
    local token = sent[#sent]:match("^GROUP_ORDER~RAID~~([^~]+)~" .. command .. "$")
    assert(token, "A five-player raid must route movement through the RAID bridge scope")
    assert(button.shown, "The indicator stays put until the bridge replies")
    assert(MultiBot.Comm.HandleGroupOrderAddonMessage("GROUP_ORDER_ACK",
        "RAID~~" .. token .. "~" .. command .. "~4~4~0~OK"))
    assert(nextButton.shown and not button.shown)
end

UnitName = function() return "Tester" end
raidMembers, partyMembers = 0, 4
assert(MultiBot.Comm.HandleAddonMessage("MBOT", "CAPS~FOLLOW_ORDER_V1,STAY_ORDER_V1", "WHISPER", "Tester"))
assert(not MultiBot.bridge.groupOrderCapable, "Dedicated movement commands work without GROUP_ORDER_V1")
stay.doLeft(stay)
local stayToken = assert(sent[#sent]:match("^STAY_ORDER~([^~]+)$"))
assert(MultiBot.Comm.HandleAddonMessage("MBOT", "FOLLOW_ORDER_ACK~" .. stayToken .. "~4~4~0~OK", "WHISPER", "Tester"))
assert(stay.shown and MultiBot.bridge.groupOrderCommands[stayToken], "An unrelated ACK cannot change the button")
assert(MultiBot.Comm.HandleAddonMessage("MBOT", "STAY_ORDER_ACK~" .. stayToken .. "~4~4~0~OK", "WHISPER", "Tester"))
assert(follow.shown and not follow.state)
follow.doLeft(follow)
local followToken = assert(sent[#sent]:match("^FOLLOW_ORDER~([^~]+)$"))
assert(MultiBot.Comm.HandleAddonMessage("MBOT", "FOLLOW_ORDER_ACK~" .. followToken .. "~4~4~0~OK", "WHISPER", "Tester"))
assert(stay.shown and stay.state)

local appliedPosition
MultiBot.OnPositionCommandApplied = function(command, executed)
    if executed > 0 then appliedPosition = command end
end
local function receivePositionAck(executed, command)
    return MultiBot.Comm.HandleAddonMessage("MBOT",
        "POSITION_ACK~ALL~~token~" .. executed .. "~" .. command, "WHISPER", "Tester")
end
assert(receivePositionAck(1, "disperse set 10"))
assert(appliedPosition == "disperse set 10" and #feedback == 0)
assert(receivePositionAck(0, "disperse disable"))
assert(appliedPosition == "disperse set 10")
print("tank pull modes: UI selection, persistence, party/raid routing and rejection checks passed")
