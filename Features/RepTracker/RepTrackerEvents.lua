local _, ns = ...

local E = {}
ns.RepTrackerEvents = E

local S, L = ns.RepTrackerState, ns.RepTrackerLogic

local EVENTS = {
    "PLAYER_LOGOUT", "UPDATE_FACTION", "FACTION_STANDING_CHANGED", "CHAT_MSG_COMBAT_FACTION_CHANGE",
    "QUEST_COMPLETE", "QUEST_FINISHED", "QUEST_TURNED_IN", "LOOT_READY", "LOOT_CLOSED",
    "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED",
}

local rt = { window = {}, recentGains = {}, pending = {}, seenThisLogin = false }
local snapshot, names, missed, waiting = {}, {}, {}, {}
local frame, updatePending, redrawPending

local Number, Text, Flag = ns.Plain.Number, ns.Plain.Text, ns.Plain.Flag

function E.Now()
    return _G.GetTime()
end

function E.Store()
    return ns.CharData("repTracker")
end

function E.Runtime()
    return rt
end

function E.Redraw()
    if redrawPending then return end
    redrawPending = true
    _G.C_Timer.After(0, function()
        redrawPending = false
        if not E.Store().session then return end
        ns.UI.Watcher.Refresh()
        if ns.Hub then ns.Hub.Refresh() end
    end)
end

function E.FactionData(id)
    local rep = _G.C_Reputation
    local data = Number(id) and rep and rep.GetFactionDataByID and rep.GetFactionDataByID(id)
    if type(data) ~= "table" then return end
    local standing = Number(data.currentStanding)
    if not standing then return end
    return {
        currentStanding = standing, currentReactionThreshold = Number(data.currentReactionThreshold),
        nextReactionThreshold = Number(data.nextReactionThreshold), reaction = Number(data.reaction),
        name = Text(data.name),
    }
end

local function EachListed(fn)
    local rep = _G.C_Reputation
    local count = rep and rep.GetNumFactions and Number(rep.GetNumFactions()) or 0
    for i = 1, count do
        local data = rep.GetFactionDataByIndex(i)
        if type(data) == "table" and (not Flag(data.isHeader) or Flag(data.isHeaderWithRep)) then
            local id = Number(data.factionID)
            if id then fn(id, Text(data.name), Number(data.currentStanding)) end
        end
    end
    for _, faction in ipairs(ns.Data.RepFactions or {}) do
        local data = E.FactionData(faction.id)
        fn(faction.id, data and data.name or faction.name, data and data.currentStanding)
    end
end

function E.RebuildNames()
    names = {}
    EachListed(function(id, name)
        if name and name ~= "" then names[name] = id end
    end)
end

function E.Names()
    return names
end

function E.NameOf(id)
    for name, fid in pairs(names) do
        if fid == id then return name end
    end
    local data = E.FactionData(id)
    if data and data.name then return data.name end
    for _, faction in ipairs(ns.Data.RepFactions or {}) do
        if faction.id == id then return faction.name end
    end
end

function E.TakeSnapshot()
    snapshot, waiting = {}, {}
    EachListed(function(id, _, standing)
        if standing then snapshot[id] = standing end
    end)
end

function E.FactionChanged()
    local session = E.Store().session
    if session then ns.RepTrackerItems.EnsureTurnIns(session.faction) end
end

local function SeedExpired(now)
    for id, w in pairs(waiting) do
        if now - w.at >= S.WINDOW then
            if not snapshot[id] then snapshot[id] = w.standing end
            waiting[id] = nil
        end
    end
end

local function Diff(id, readable, amount)
    local data = E.FactionData(id)
    if not data then return end
    SeedExpired(E.Now())
    local old = snapshot[id]
    -- A first sighting without an amount waits for a chat gain, else seeds from its standing after the window.
    if not old and readable and amount == nil then
        waiting[id] = waiting[id] or { at = E.Now(), standing = data.currentStanding }
        return
    end
    waiting[id] = nil
    snapshot[id] = data.currentStanding
    local delta
    if old then delta = data.currentStanding - old elseif readable then delta = amount end
    if not delta or delta == 0 then return end
    if S.Gain(E.Store(), rt, id, delta, E.Now(), readable) then E.FactionChanged() end
    E.Redraw()
end

local function Tracking()
    return E.Store().session ~= nil
end

local function OnUpdateFaction()
    if updatePending or not Tracking() then return end
    updatePending = true
    _G.C_Timer.After(0, function()
        updatePending = false
        local ids = {}
        local session = E.Store().session
        if not session then return end
        if session.faction then ids[#ids + 1] = session.faction end
        for id in pairs(snapshot) do
            if not session or id ~= session.faction then ids[#ids + 1] = id end
        end
        for _, id in ipairs(ids) do Diff(id, false) end
    end)
end

local function OnChat(text)
    if not Tracking() then return end
    local name, amount = L.ParseFactionMessage(text, _G)
    if not name then return end
    local id = names[name]
    if not id and not missed[name] then
        E.RebuildNames()
        id = names[name]
        missed[name] = not id or nil
    end
    if id then Diff(id, true, amount) end
end

function E.Tick()
    local store, now = E.Store(), E.Now()
    SeedExpired(now)
    if not store.session then return false end
    local changed = S.Idle(store, now, (Number(ns.GetSettings("RepTracker").idleMinutes) or 0) * 60)
    local pending = #(rt.pending or {})
    S.Settle(store, rt, now)
    ns.RepTrackerItems.Poll(now)
    return changed or #(rt.pending or {}) ~= pending
end

function E.Start(factionID)
    rt.window, rt.recentGains, rt.pending = {}, {}, {}
    missed = {}
    ns.RepTrackerItems.SessionStarted()
    S.Start(E.Store(), E.Now(), factionID)
    E.TakeSnapshot()
    ns.RepTrackerItems.EnsureTurnIns(factionID)
end

function E.Stop()
    S.Stop(E.Store(), E.Now())
end

function E.Login()
    local store = E.Store()
    S.Login(store, E.Now())
    missed = {}
    E.RebuildNames()
    E.TakeSnapshot()
    ns.RepTrackerItems.RefreshBags()
    if not store.session then return end
    E.FactionChanged()
end

local function Items(name)
    return function(...) return ns.RepTrackerItems[name](...) end
end

local HANDLERS = {
    PLAYER_LOGOUT = function() S.Logout(E.Store(), E.Now()) end,
    UPDATE_FACTION = OnUpdateFaction,
    FACTION_STANDING_CHANGED = function(id)
        id = Number(id)
        if id and Tracking() then Diff(id, true) end
    end,
    CHAT_MSG_COMBAT_FACTION_CHANGE = OnChat,
    QUEST_COMPLETE = function() S.QuestDialog(rt, E.Now()) end,
    QUEST_FINISHED = function() S.QuestDone(rt, E.Now()) end,
    QUEST_TURNED_IN = Items("OnTurnedIn"),
    LOOT_READY = Items("OnLootReady"),
    LOOT_CLOSED = Items("OnLootClosed"),
    BAG_UPDATE_DELAYED = Items("OnBags"),
    BANKFRAME_OPENED = Items("OnBankOpened"),
    BANKFRAME_CLOSED = Items("OnBankClosed"),
    PLAYERBANKSLOTS_CHANGED = Items("OnBankSlots"),
}

function E.Enable()
    if frame then return end
    frame = _G.CreateFrame("Frame")
    for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
    frame:SetScript("OnEvent", function(_, event, ...) HANDLERS[event](...) end)
    ns.QuestItemCounts.OnProgress(Items("OnProgress"))
    ns.Reputation.OnBonusChanged(Items("OnBonus"))
end
