-- Run from the addon root: luajit tests/inventory_cleanup.lua
local now, timers, sent = 10, {}, {}
GetTime = function() return now end
UnitName = function() return "Owner" end
GetNumRaidMembers = function() return 0 end
GetNumPartyMembers = function() return 0 end
SendChatMessage = function() error("Cleanup must not whisper legacy commands") end
CreateFrame = function() return { SetScript = function() end, Show = function() end } end
MultiBot = {
    L = function(key) return key end,
    TimerAfter = function(_, callback) timers[#timers + 1] = callback end,
}
dofile("Core/MultiBotComm.lua")
local comm, state = MultiBot.Comm, MultiBot.bridge
local function receive(opcode, payload)
    return comm.HandleAddonMessage("MBOT", opcode .. "~" .. (payload or ""), "WHISPER", "Owner")
end
comm.Send = function(opcode, payload) sent[#sent + 1] = {opcode, payload}; return true end
state.connected = true
assert(not comm.RunInventoryCleanup(), "Older bridges must not get cleanup requests")
receive("CAPS_BEGIN")
receive("CAPS", "INVENTORY_CLEANUP_V1")
receive("CAPS_END")
assert(state.inventoryCleanupCapable)
local result
local token = assert(comm.RunInventoryCleanup(function(value) result = value end))
assert(#sent == 1 and sent[1][1] == "RUN" and sent[1][2] == "INVENTORY_CLEANUP~" .. token .. "~SMART_V1")
assert(not comm.RunInventoryCleanup(), "Only one batch may be pending")
receive("CLEANUP_BOT", "stale~Bot~OK~1~1~0")
receive("CLEANUP_END", "stale~OK~OK~1~0~1~1~0")
assert(not result and #state.inventoryCleanupCommand.bots == 0)
receive("CLEANUP_BOT", token .. "~Bot~OK~2~1~0")
receive("CLEANUP_BOT", token .. "~FarBot~TOO_FAR~0~0~0")
receive("CLEANUP_END", token .. "~PARTIAL~PARTIAL~1~0~2~1~0")
assert(not result, "Incomplete bot totals must not finish the batch")
receive("CLEANUP_END", token .. "~PARTIAL~PARTIAL~1~1~2~1~0")
assert(result and result.processed == 1 and result.skipped == 1 and result.sold == 2 and result.destroyed == 1)
assert(result.bots[2].reason == "TOO_FAR" and not state.inventoryCleanupCommand)
local firstTimer = timers[1]
now = now + 1
result = nil
token = assert(comm.RunInventoryCleanup(function(value) result = value end))
firstTimer()
assert(not result and state.inventoryCleanupCommand, "An old timeout must not finish a new batch")
receive("ERR", "RUN~INVENTORY_CLEANUP~" .. token .. "~RATE_LIMIT")
assert(result.reason == "RATE_LIMIT" and not state.inventoryCleanupCommand)
result = nil
token = assert(comm.RunInventoryCleanup(function(value) result = value end))
timers[#timers]()
assert(result.reason == "TIMEOUT")
comm.Send = function() return false end
assert(not comm.RunInventoryCleanup() and not state.inventoryCleanupCommand)
comm.Send = function() return true end
result = nil
assert(comm.RunInventoryCleanup(function(value) result = value end))
comm.MarkDisconnected("test")
assert(result.reason == "DISCONNECTED" and not state.inventoryCleanupCommand and not state.inventoryCleanupCapable)

-- Exercise the actual popup and menu button without loading the full units window.
local file = assert(io.open("UI/MultiBotUnitsRootUI.lua"))
local source = file:read("*a"); file:close()
local startAt = assert(source:find("function MultiBot.ShowInventoryCleanupResult", 1, true))
local stopAt = assert(source:find("local function createInviteControls", startAt, true))
local chunk = source:sub(startAt, stopAt - 1)
assert(loadstring("local showMaterialMailUiError = function() end\n" .. chunk .. "\nreturn createAllBotsCommands"))()
StaticPopupDialogs = {}
local shown, runs = nil, 0
StaticPopup_Show = function(id) shown = id end
ACCEPT, CANCEL = "accept", "cancel"
state.connected, state.inventoryCleanupCapable = true, true
comm.RunInventoryCleanup = function(callback) runs = runs + 1; return "token" end
MultiBot.ConfirmInventoryCleanup()
assert(shown == "MULTIBOT_INVENTORY_CLEANUP_CONFIRM" and runs == 0, "Opening the popup must not send a batch")
StaticPopupDialogs[shown].OnAccept()
assert(runs == 1)
state.inventoryCleanupCapable = false
shown = nil
MultiBot.ConfirmInventoryCleanup()
assert(not shown and runs == 1)
print("Inventory cleanup: capability, single batch, results, errors, timeout/disconnect and confirmation passed")
