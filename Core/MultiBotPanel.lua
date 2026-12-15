-- The queue owns pacing and cancellation. Only typed MBOT packets leave this adapter.
local sequence = 0
local function notice(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffbb55MultiBot:|r " .. message)
end

local function encode(value)
    return (value:gsub("([%%~%c])", function(c) return string.format("%%%02X", c:byte()) end))
end

local panel = {
    ["stopcasting"] = "STOP_CAST", ["co !"] = "RESET_COMBAT", ["nc !"] = "RESET_NONCOMBAT",
    talents = "TALENTS", autogear = "AUTOGEAR",
}
local bulk = { ["s *"] = "SELL_GREY", ["s vendor"] = "SELL_VENDOR", ["open items"] = "OPEN_ITEMS" }

function MultiBot.SendPanelAction(msg, channel, _, target)
    if type(msg) ~= "string" or msg == "" then return false end
    if channel == "SAY" and msg:sub(1, 1) ~= "." then
        notice(msg)
        return true
    end
    if not (MultiBot.bridge.connected and MultiBot.bridge.panelActionCapable) then
        notice("PANEL_ACTION_V1 unavailable")
        return false
    end

    sequence = sequence + 1
    local token = "mctl" .. math.floor(GetTime() * 1000) .. "-" .. sequence
    local function run(...)
        local payload = table.concat({...}, "~")
        if #payload > 246 then
            notice("WIRE_LIMIT")
            return false
        end
        return MultiBot.Comm.Send("RUN", payload)
    end
    local function action(kind, name, arg)
        return run("PANEL", token, kind, encode(name or ""), encode(arg or ""))
    end

    local verb, name = msg:match("^%.playerbots? bot (%a+) (%S+)$")
    if verb == "add" or verb == "remove" then
        local op = verb == "add" and "CONNECT" or "DISCONNECT"
        if name == "*" then return run("BOT_GROUP_LIFECYCLE", token, op) end
        return run("BOT_" .. op .. "_NAME", encode(name), token)
    end
    local class, gender = msg:match("^%.playerbots? bot addclass (%a+)%s*(%a*)$")
    if class then return run("CREATOR_ADDCLASS", token, class:lower(), gender ~= "" and gender or "random") end
    local init = msg:match("^%.playerbot bot init=auto (%S+)$")
    if init then return run("CREATOR_INIT_AUTO", token, init == "*" and "GROUP" or "TARGET", init == "*" and "" or encode(init)) end
    if msg == ".playerbot bot self" then return action("SELF_TOGGLE") end
    if msg == ".playerbot bot list" then return action("BOT_LIST") end
    if msg == ".gps" then return action("GPS") end
    if msg == ".account" then return action("ACCOUNT") end
    local grave = msg:match("^%.go graveyard (%d+)$")
    if grave then return action("GRAVEYARD", nil, grave) end
    local xyz = msg:match("^%.go xyz (.+)$")
    if xyz then return action("XYZ", nil, xyz) end
    local player, items = msg:match("^%.additem (%S+) (%d+ %d+)$")
    if player then return action("ADD_ITEM", player, items) end
    player = msg:match("^%.summon (%S+)$")
    if player then return action("SUMMON_PLAYER", player) end
    player = msg:match("^%.appear (%S+)$")
    if player then return action("APPEAR", player) end
    local mode = msg:match("^quests (%a+)$")
    if mode then return MultiBot.Comm.RequestQuests(mode:upper(), target) end
    if not target then
        if msg == "talk" then return run("QUEST_TALK", token) end
        if msg == "los" then return MultiBot.Comm.RequestGameObjects() end
        local selector, order = msg:match("^@(%w+) (.+)$")
        local audience = selector and selector:upper() or "ALL"
        order = order or msg
        if order == "do attack my target" then return run("ATTACK_ORDER", token, audience) end
        if order == "rtsc" then return run("RTSC_ORDER", token, "ENABLE", "ALL", 0, 0) end
        local op, slot = order:match("^rtsc (%a+)%s*(%d*)$")
        if op then
            local group = tonumber(audience:match("^GROUP([1-5])$"))
            if group then audience = "GROUPS" end
            if audience == "MELEEDPS" then audience = "MELEE_DPS" end
            if audience == "RANGEDDPS" then audience = "RANGED_DPS" end
            return run("RTSC_ORDER", token, op:upper(), audience, group and 2^(group-1) or 0, tonumber(slot) or 0)
        end
        if msg == "accept *" then return run("QUEST_ACCEPT_ALL", token) end
        if msg == "release" or msg == "drink" or msg == "revive" or msg == "summon" then
            return run("GROUP_ACTION", token, msg:upper())
        end
        if msg == "pvp stats" then return MultiBot.Comm.RequestPvpStats() end
        local quest = msg:match("^drop .*|Hquest:(%d+)")
        if quest then return run("QUEST_ABANDON", token, quest) end
    end
    local bot = target and encode(target)
    if bot and bot ~= "" then
        if panel[msg] then return action(panel[msg], target) end
        local spell = msg:match("^cast (%d+)$")
        if spell then return run("SPELLBOOK_CAST", bot, token, spell) end
        local sign, id = msg:match("^ss ([+-])(%d+)$")
        if id then return run("SPELLBOOK_IGNORE", bot, token, id, sign == "+" and "IGNORE" or "ALLOW") end
        if msg == "reset" or msg == "reset botAI" then
            return run("BOT_RESET", token, "TARGET", msg == "reset" and "ACTIONS" or "AI", bot)
        end
        if msg == "maintenance" or msg == "wipe" or msg == "release" then
            if target == UnitName("player") and msg == "maintenance" then
                return run("SELF_ACTION", token, "MAINTENANCE", "")
            end
            return run("BOT_" .. msg:upper(), bot, token)
        end
        if bulk[msg] then return run("ITEM_ACTION", bot, token, bulk[msg], 0, 0) end
        local glyphs = msg:match("^glyph equip (%d+ %d+ %d+ %d+ %d+ %d+)$")
        if glyphs then return run("GLYPH_EQUIP", token, bot, (glyphs:gsub(" ", "~"))) end
        local build = msg:match("^talents apply (.+)$")
        if build then return run("TALENT_APPLY", token, bot, encode(build)) end
        local comm = MultiBot.Comm
        local object = msg:match("^u (.+)$")
        if object and not object:find("|Hitem:", 1, true) then return run("QUEST_GAMEOBJECT_USE", token, bot, encode(object)) end
        local reward = msg:match("^r (|c.+)$")
        if reward then return run("QUEST_REWARD", token, bot, encode(reward)) end
        local pet = msg:match("^pet (%a+)$")
        if pet then return run("HUNTER_PET_CONTROL", bot, token, pet:upper()) end
        local tame, arg = msg:match("^tame (%a+)%s*(.*)$")
        if tame then
            local op = ({ id = "TAME_ID", family = "TAME_FAMILY" })[tame] or tame:upper()
            return run("HUNTER_PET_MANAGE", bot, token, op, encode(arg))
        end
        if msg == "spells" then return comm.RequestSpellbook(target) end
        if msg == "items" then return comm.RequestInventory(target) end
        if msg == "stats" then return comm.RequestStats(target) end
        if msg == "who" then return comm.RequestBotDetail(target) end
        if msg == "glyphs" then return comm.RequestGlyphs(target) end
        if msg == "pvp stats" then return comm.RequestPvpStats(target) end
        if msg == "outfit ?" then return comm.RequestOutfits(target) end
        if msg:sub(1, 7) == "outfit " then return comm.RunOutfitCommand(target, msg:sub(8), true) end
        if msg == "talents spec list" then return comm.RequestTalentSpecList(target) end
        if msg:match("^[cn][oc] ,?%?$") or msg == "ss ?" then return comm.RequestState(target) end
        if msg == "nc +chat" then return comm.RunStrategyCommand("BOT", target, "N", "+chat") end
    end
    notice("Unsupported MBOT action: " .. msg)
    return false
end

function MultiBot.PanelReply(opcode, payload)
    if type(payload) ~= "string" or not payload:find("mctl%d+%-%d+") then return false end
    if opcode == "PANEL_ACK" then
        local op, reason = payload:match("^mctl%d+%-%d+~([^~]+)~(.+)$")
        if not op then return false end
        if reason ~= "OK" and reason ~= "DISPATCHED" then notice(op .. " " .. reason) end
        return true
    end
    if opcode == "ERR" or payload:find("~ERR~", 1, true) then notice(opcode .. " " .. payload) end
    return false
end

SLASH_MBOTCAST1 = "/mbotcast"
SlashCmdList.MBOTCAST = function(args)
    local bot, spell = args:match("^(%S+) (%d+)$")
    if bot then MultiBot.SendChatMessage("cast " .. spell, "WHISPER", nil, bot) end
end
