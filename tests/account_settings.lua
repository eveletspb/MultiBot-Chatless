-- Run from the addon root: luajit tests/account_settings.lua
strmatch = string.match
local function noop() end
CreateFrame = function()
    return { RegisterEvent = noop, SetScript = noop, SetPoint = noop, SetSize = noop, Show = noop }
end
GetRealmName = function() return "Realm" end
UnitClass = function() return "Mage", "MAGE" end
UnitRace = function() return "Human", "Human" end
UnitFactionGroup = function() return "Alliance" end

local accountVariables
for line in io.lines("MultiBot.toc") do
    accountVariables = line:match("^## SavedVariables: (.+)")
    if accountVariables then break end
end
assert(accountVariables:match("%f[%w]MultiBotAccountSettings%f[%W]"))

local function login(name, characterDB)
    UnitName = function() return name end
    MultiBotDB, MultiBotSave, LibStub = characterDB, {}, nil
    dofile("Libs/LibStub/LibStub.lua")
    dofile("Libs/AceDB-3.0/AceDB-3.0.lua")
    local addon = LibStub:NewLibrary("AceAddon-3.0", 1)
    function addon:NewAddon() return {} end
    dofile("Core/MultiBot.lua")
    dofile("Core/MultiBotStore.lua")
    dofile("Core/MultiBotConfig.lua")
    dofile("Core/MultiBotEngine.lua")
    assert(loadfile("Core/MultiBotHandler.lua"))("MultiBot")
    MultiBot:OnInitialize()
    MultiBot.RestoreMainBarLayout = noop
    MultiBot.frames.MultiBar = { Show = noop, Hide = noop, setPoint = function(x, y)
        MultiBot.frames.MultiBar.x, MultiBot.frames.MultiBar.y = x, y
    end }
    MultiBot.HandleMultiBotEvent("ADDON_LOADED", "MultiBot")
end

local first = { timers = { stats = 20 }, profiles = { Default = {
    timers = { stats = 27 }, ui = { scale = 0.8, mainBar = { moveLocked = false } },
    favorites = { Alice = true }, migrations = { favoritesVersion = 1 },
} } }
login("First", first)
assert(MultiBot.GetUIScale() == 0.8 and MultiBot.GetMainBarMoveLocked() == false)
assert(MultiBot.GetTimer("stats") == 27 and MultiBot.GetTimer("invite") == 5)
assert(MultiBot.IsFavorite("Alice"))
MultiBot.SetFavorite("Bob", true)
MultiBot.SetFavorite("Alice", false)
MultiBot.SetTimer("stats", 51)
MultiBot.SetThrottleRate(15)
MultiBot.SetMinimapConfig("hide", true)
MultiBot.SetLootMasterUIEnabled(false)
MultiBot.SetMainBarAutoHideEnabled(true)
MultiBot.SetSavedLayoutValue("MultiBarPoint", "12, 34")
MultiBot.Store.EnsureUIChildStore("outfits").Alice = {}
MultiBot.necronet, MultiBot.reward = { state = false }, { state = true }
MultiBot.HandleMultiBotEvent("PLAYER_LOGOUT")

login("Second", {
    timers = { stats = 11 }, throttle = { rate = 2 },
    profiles = { Default = { favorites = { Alice = true, Carol = true } } },
})
assert(MultiBot.GetTimer("stats") == 51 and MultiBot.GetThrottleRate() == 15)
assert(MultiBot.GetMainBarAutoHideEnabled() and MultiBot.GetMainBarMoveLocked() == false)
assert(MultiBot.GetMinimapConfig().hide and MultiBot.GetLootMasterUIEnabled() == false)
assert(MultiBot.GetSavedMainBarValue("Reward") == "true")
assert(MultiBot.frames.MultiBar.x == 12 and MultiBot.frames.MultiBar.y == 34)
assert(not MultiBot.Store.GetUIChildStore("outfits"))
assert(not MultiBot.IsFavorite("Alice") and MultiBot.IsFavorite("Bob") and MultiBot.IsFavorite("Carol"))
assert(#MultiBot.index.favorites == 2)
MultiBot.ToggleFavorite("Bob")
MultiBot.SetUIScale(1.2)
MultiBot.SetTimer("stats", 45)

login("First", first)
assert(MultiBot.GetUIScale() == 1.2 and MultiBot.GetTimer("stats") == 45)
assert(not MultiBot.IsFavorite("Alice") and not MultiBot.IsFavorite("Bob") and MultiBot.IsFavorite("Carol"))
print("Account settings OK")
