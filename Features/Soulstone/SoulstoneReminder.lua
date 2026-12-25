local _, ns = ...

local KEY = "SoulstoneReminder"
local EVENTS = { "GROUP_ROSTER_UPDATE", "UNIT_AURA", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "READY_CHECK", "BAG_UPDATE_COOLDOWN", "UNIT_SPELLCAST_SUCCEEDED" }
local RETRY_DELAY = 1
local TEST_SECONDS = 30
local PREFIX = "KLH"
local HELLO = "SSR1:HELLO"
local HELLO_GAP = 10
local HELLO_REFRESH = 60
local HELLO_WAIT = 2

local Game = ns.SoulstoneGame
local Plain, Now, ServerOffset, InCombat, InstanceType = Game.Plain, Game.Now, Game.ServerOffset, Game.InCombat, Game.InstanceType
local GroupUnits, GroupBusy, FullName = Game.GroupUnits, Game.GroupBusy, Game.FullName

local BUFF_SET = {}
for _, id in ipairs(Game.BUFF_IDS) do BUFF_SET[id] = true end

local tracker, throttle, eventFrame
local running, prefixRegistered = false, false
local dismissed = false
local queued, heldTrigger, retrying = false, nil, false
local triggerCount = 0
local testing, testToken = false, 0

local function SetTesting(value)
    if testing == value then return end
    testing = value
    if ns.NotifyOptionsChanged then ns.NotifyOptionsChanged() end
end
local peers, placedWatch
local stoneSeen = {}
local commsReady, commsFailed = false, false
local lastHello, lastReply, helloWanted = nil, nil, false

local function Settings()
    return ns.GetSettings(KEY)
end

local function InstanceAllowed(kind)
    if kind ~= "party" and kind ~= "raid" then return false end
    local allowed = Settings().instances
    return allowed == "both" or allowed == kind
end

local function StoneKey(unit)
    return (Game.StoneKey(unit, tracker))
end

local function Snapshot()
    return Game.Snapshot(tracker, stoneSeen, Settings().instances)
end

local Banner = ns.SoulstoneBanner
local ShowBanner, HideBanner, ApplyPosition = Banner.Show, Banner.Hide, Banner.ApplyPosition
Banner.Hooks({
    testing = function() return testing end,
    rightClick = function() if testing then SetTesting(false) else dismissed = true end end,
})

local function Send(text, kind, target)
    local send = (_G.C_ChatInfo and _G.C_ChatInfo.SendChatMessage) or _G.SendChatMessage
    if send then send(text, kind, nil, target) end
end

local function GroupChannel()
    local instanceCategory = _G.LE_PARTY_CATEGORY_INSTANCE
    if instanceCategory and _G.IsInGroup and _G.IsInGroup(instanceCategory) then return "INSTANCE_CHAT" end
    return (_G.IsInRaid and _G.IsInRaid()) and "RAID" or "PARTY"
end

local function WantsComms()
    local s = Settings()
    return commsReady and (s.announce or s.whisper or s.placed == "any") and true or false
end

local function SendHello(now)
    local send = _G.C_ChatInfo and _G.C_ChatInfo.SendAddonMessage
    if not send then
        commsFailed = true
        return false
    end
    local result = send(PREFIX, HELLO, GroupChannel())
    commsFailed = result ~= nil and result ~= 0 and result ~= true
    if commsFailed then return false end
    lastHello = now
    return true
end

local function RosterIDs()
    local ids, byName = {}, {}
    local realm = _G.GetNormalizedRealmName and Plain(_G.GetNormalizedRealmName(), "string")
    for _, unit in ipairs(GroupUnits()) do
        local guid = _G.UnitGUID and Plain(_G.UnitGUID(unit), "string")
        local name = guid and FullName(unit)
        if name then
            ids[guid] = true
            byName[name] = guid
            if realm and not name:find("-", 1, true) then byName[name .. "-" .. realm] = guid end
        end
    end
    return ids, byName
end

local function Elected()
    if not commsReady or commsFailed then return true end
    local me = _G.UnitGUID and Plain(_G.UnitGUID("player"), "string")
    if not me then return true end
    local now = Now()
    peers:Prune(RosterIDs(), now)
    return peers:Elected(me, now)
end

local function Chat(result, trigger)
    if not (trigger and throttle:Allow(trigger, Now())) then return end
    local s = Settings()
    local speaker = (s.announce or s.whisper) and Elected()
    if s.announce and speaker then Send(result.announce, GroupChannel()) end
    if s.whisper and speaker then
        for _, w in ipairs(result.whispers) do Send(w.text, "WHISPER", w.target) end
    end
    if s.sound and _G.PlaySound and _G.SOUNDKIT and _G.SOUNDKIT.RAID_WARNING then
        _G.PlaySound(_G.SOUNDKIT.RAID_WARNING)
    end
end

local function Placed(snap)
    local placed = placedWatch:Check(snap.members)
    local lines = ns.Soulstone.PlacedLines(placed, Settings().placed, snap.player)
    for _, line in ipairs(lines) do
        if line.mine or Elected() then Send(line.text, GroupChannel()) end
    end
end

local Refresh

local function Retry()
    retrying = false
    if not running then return end
    Refresh()
end

local function ScheduleRetry(delay)
    if retrying or not (_G.C_Timer and _G.C_Timer.After) then return end
    retrying = true
    _G.C_Timer.After(delay, Retry)
end

Refresh = function()
    if not running then return end
    if testing then return end
    if not InstanceAllowed(InstanceType()) then
        heldTrigger = nil
        placedWatch:Reset()
        HideBanner()
        return
    end
    if GroupBusy() then
        HideBanner()
        if heldTrigger then ScheduleRetry(RETRY_DELAY) end
        return
    end
    local now = Now()
    if WantsComms() then
        if helloWanted and (not lastHello or now - lastHello >= HELLO_GAP) then
            helloWanted = false
            SendHello(now)
        end
        if heldTrigger and (not lastHello or now - lastHello > HELLO_REFRESH) then SendHello(now) end
        if heldTrigger and not commsFailed and lastHello and now - lastHello < HELLO_WAIT then
            ScheduleRetry(HELLO_WAIT - (now - lastHello))
            return
        end
    end
    local trigger = heldTrigger
    heldTrigger = nil
    if trigger then dismissed = false end
    local snap = Snapshot()
    Placed(snap)
    local result = ns.Soulstone.Evaluate(snap)
    if not result then
        HideBanner()
        return
    end
    if Settings().banner and not dismissed then ShowBanner(result.rows) else HideBanner() end
    Chat(result, trigger)
end

local function Flush()
    queued = false
    Refresh()
end

local function QueueRefresh(trigger)
    if trigger then heldTrigger = trigger end
    if queued then return end
    queued = true
    if _G.C_Timer and _G.C_Timer.After then _G.C_Timer.After(0, Flush) else Flush() end
end

local function ShowTest()
    if not running then return end
    testToken = testToken + 1
    local token = testToken
    SetTesting(true)
    ShowBanner({ ns.Soulstone.HEADLINE, "Ready: Gul'dan", "Ready: Kanrethad" })
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(TEST_SECONDS, function()
            if not (testing and token == testToken) then return end
            SetTesting(false)
            HideBanner()
            QueueRefresh()
        end)
    end
end

local function EndTest()
    SetTesting(false)
    HideBanner()
end

local function ToggleTest()
    if testing then
        EndTest()
        QueueRefresh()
    else
        ShowTest()
    end
end

local function MemberLine(m, snap)
    local level = m.level and (" " .. m.level) or ""
    local state
    if m.class == "WARLOCK" then
        local ready = m.guid == snap.player and m.ownReady or (m.guid ~= snap.player and tracker:Ready(m.guid, snap.now))
        state = ready and "soulstone ready" or "soulstone on cooldown or not in bags"
    else
        state = (m.visible == false and "too far away" or "in range") .. ", " .. (m.hasStone and "has a soulstone" or "no soulstone")
    end
    if m.elsewhere then state = "outside the instance (" .. m.zone .. "), counts as no soulstone" end
    if m.connected == false then state = "offline" end
    return ("  %s (%s%s): %s"):format(m.name, m.class:lower(), level, state)
end

local function Explain()
    if not running then
        ns.Print("Soulstone Reminder is off.")
        return
    end
    local snap = Snapshot()
    local result, reason = ns.Soulstone.Evaluate(snap)
    if result then
        ns.Print(("Soulstone Reminder would show now (%s): %s"):format(snap.instance, result.announce))
    else
        ns.Print(("Soulstone Reminder shows nothing (%s): %s."):format(snap.instance, reason or "unknown"))
    end
    for _, m in ipairs(snap.members) do
        if ns.Soulstone.REZ_LEVEL[m.class] or m.class == "WARLOCK" then ns.Print(MemberLine(m, snap)) end
    end
end

local commandRegistered

local function NextTrigger(kind)
    triggerCount = triggerCount + 1
    return kind .. triggerCount
end

local function IsGroupUnit(unit)
    return unit == "player" or (type(unit) == "string" and (unit:find("^party%d+$") or unit:find("^raid%d+$")) ~= nil)
end

local function OnSpellcast(unit, spellId)
    spellId = Plain(spellId, "number")
    if not (spellId and BUFF_SET[spellId] and IsGroupUnit(unit)) then return end
    local class = _G.UnitClass and Plain(select(2, _G.UnitClass(unit)), "string")
    local guid = _G.UnitGUID and Plain(_G.UnitGUID(unit), "string")
    if class ~= "WARLOCK" or not guid then return end
    tracker:OnUsed(guid, Now())
    if not InCombat() then QueueRefresh() end
end

local function OnAddonMessage(prefix, text, sender)
    if Plain(prefix, "string") ~= PREFIX or Plain(text, "string") ~= HELLO then return end
    sender = Plain(sender, "string")
    local _, byName = RosterIDs()
    local id = sender and byName[sender]
    local me = _G.UnitGUID and Plain(_G.UnitGUID("player"), "string")
    if not id or id == me then return end
    local now = Now()
    peers:Seen(id, now)
    if not WantsComms() or InCombat() or not InstanceAllowed(InstanceType()) then return end
    if lastReply and now - lastReply < HELLO_GAP then return end
    lastReply = now
    SendHello(now)
end

local function OnEvent(_, event, unit, arg2, spellId, sender)
    if not running then return end
    if event == "CHAT_MSG_ADDON" then
        OnAddonMessage(unit, arg2, sender)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        OnSpellcast(unit, spellId)
    elseif event == "PLAYER_REGEN_DISABLED" then
        EndTest()
    elseif event == "PLAYER_REGEN_ENABLED" then
        QueueRefresh(NextTrigger("combat"))
    elseif event == "READY_CHECK" then
        QueueRefresh(NextTrigger("ready"))
    elseif event == "UNIT_AURA" then
        if not IsGroupUnit(unit) then return end
        local key = StoneKey(unit)
        if stoneSeen[unit] == key then return end
        stoneSeen[unit] = key
        if not InCombat() then QueueRefresh() end
    else
        if event == "GROUP_ROSTER_UPDATE" then stoneSeen = {} end
        if event ~= "BAG_UPDATE_COOLDOWN" then helloWanted = true end
        QueueRefresh()
    end
end

local function NotRunning()
    return not ns.IsRunning(KEY)
end

ns.RegisterFeature({
    key = KEY,
    title = "Soulstone Reminder",
    intro = {
        text = "Reminds you to use your Soulstone.", icon = "hubSoulstone",
        hint = {
            event = "PLAYER_ENTERING_WORLD", text = "Soulstone Reminder can remind you of Soulstones in here. Turn it on:",
            when = function() return ns.HubFeatures.InGroupInstance({ party = true, raid = true }) end,
        },
    },
    page = "qol", pageOrder = 1,
    description = "Reminder for Soulstone recovery in instances and raids.",
    help = "Warns in dungeons and raids when a warlock's soulstone is ready and no healer has one. /klh soulstone explains why it shows or not right now.",
    commands = { "soulstone" },
    defaults = { instances = "both", banner = true, announce = false, whisper = false, sound = false, placed = "off" },
    enable = function()
        if not _G.CreateFrame then return end
        local store = ns.CharData("soulstone")
        if type(store.cooldowns) ~= "table" then store.cooldowns = {} end
        tracker = tracker or ns.Soulstone.NewTracker(store.cooldowns, ServerOffset)
        tracker:Prune(Now())
        throttle = throttle or ns.Soulstone.NewThrottle()
        peers = peers or ns.Soulstone.NewPeers()
        placedWatch = placedWatch or ns.Soulstone.NewPlacedWatch()
        if not eventFrame then
            eventFrame = _G.CreateFrame("Frame")
            eventFrame:SetScript("OnEvent", OnEvent)
        end
        local chat = _G.C_ChatInfo
        if not prefixRegistered and chat and chat.RegisterAddonMessagePrefix and chat.SendAddonMessage then
            prefixRegistered = true
            local result = chat.RegisterAddonMessagePrefix(PREFIX)
            commsReady = result == nil or result == 0 or result == 1 or result == true
        end
        for _, event in ipairs(EVENTS) do eventFrame:RegisterEvent(event) end
        if commsReady then eventFrame:RegisterEvent("CHAT_MSG_ADDON") end
        running = true
        helloWanted = true
        if not commandRegistered and ns.RegisterSlashCommand then
            commandRegistered = true
            ns.RegisterSlashCommand("soulstone", Explain)
        end
        QueueRefresh()
    end,
    disable = function()
        running = false
        if placedWatch then placedWatch:Reset() end
        if eventFrame then
            for _, event in ipairs(EVENTS) do eventFrame:UnregisterEvent(event) end
            eventFrame:UnregisterEvent("CHAT_MSG_ADDON")
        end
        SetTesting(false)
        testToken = testToken + 1
        HideBanner()
        heldTrigger, queued, retrying = nil, false, false
        lastHello, lastReply, helloWanted = nil, nil, false
        commsFailed = false
    end,
    options = function()
        return ns.SoulstoneOptions({
            refresh = function() if running then QueueRefresh() end end,
            testing = function() return testing end,
            toggleTest = ToggleTest,
            notRunning = NotRunning,
            applyPosition = ApplyPosition,
        })
    end,
    onReset = function()
        ApplyPosition()
        if running then QueueRefresh() end
    end,
})
