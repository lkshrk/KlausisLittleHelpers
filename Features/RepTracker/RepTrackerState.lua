local _, ns = ...

local S = {}
ns.RepTrackerState = S

local WINDOW = 2
S.WINDOW = WINDOW
S.MAX_RECENT_MINUTES = 60

local function isNumber(v)
    return type(v) == "number"
end

local function factionEntry(session, id)
    local f = session.factions[id]
    if not f then
        f = { gain = 0, turnInGain = 0, looted = {} }
        session.factions[id] = f
    end
    return f
end

local function foldSegment(session, now)
    if session.segmentStart then
        session.seconds = session.seconds + math.max(0, now - session.segmentStart)
        session.segmentStart = nil
    end
end

local function inWindow(rt, now)
    local w = rt.window
    return w ~= nil and (w.open or (w.closesAt ~= nil and now < w.closesAt))
end

local function prune(rt, now)
    local kept = {}
    for _, g in ipairs(rt.recentGains or {}) do
        if g.t >= now - WINDOW then kept[#kept + 1] = g end
    end
    rt.recentGains = kept
end

local function latestPending(rt, factionID, now)
    local pending = rt.pending
    if not pending then return end
    for i = #pending, 1, -1 do
        local p = pending[i]
        if p.factionID == factionID and now - p.at < WINDOW then return p end
    end
end

function S.Start(store, now, factionID)
    store.session = {
        faction = factionID, manual = factionID ~= nil, seconds = 0, segmentStart = now,
        paused = false, lastActivity = now, factions = {}, samples = {},
    }
end

function S.Elapsed(store, now)
    local session = store.session
    if not session then return 0 end
    local seconds = session.seconds
    if session.segmentStart then seconds = seconds + math.max(0, now - session.segmentStart) end
    return seconds
end

function S.Stop(store, now)
    local session = store.session
    if not session then return end
    foldSegment(session, now)
    if session.faction then factionEntry(session, session.faction) end
    store.history = store.history or {}
    for id, f in pairs(session.factions) do
        local seconds = id == session.faction and session.seconds or 0
        local h = store.history[id]
        if not h then
            h = { seconds = 0, gain = 0, turnInGain = 0, looted = {} }
            store.history[id] = h
        end
        h.seconds = h.seconds + seconds
        h.gain = h.gain + f.gain
        h.turnInGain = h.turnInGain + f.turnInGain
        for itemID, n in pairs(f.looted) do h.looted[itemID] = (h.looted[itemID] or 0) + n end
    end
    store.session = nil
end

function S.Pause(store, now)
    local session = store.session
    if not session or session.paused then return end
    foldSegment(session, now)
    session.paused = true
end

function S.Resume(store, now)
    local session = store.session
    if not session or not session.paused then return end
    session.paused = false
    session.segmentStart = now
    session.lastActivity = now
end

function S.Login(store, now)
    local session = store.session
    if not session then return end
    session.segmentStart = (not session.paused) and now or nil
    session.lastActivity = now
end

function S.Logout(store, now)
    if store.session then foldSegment(store.session, now) end
end

function S.Idle(store, now, idleSeconds)
    local session = store.session
    if not session or session.paused or not isNumber(idleSeconds) or idleSeconds <= 0 then return false end
    if now - session.lastActivity < idleSeconds then return false end
    S.Pause(store, session.lastActivity)
    return true
end

function S.QuestDialog(rt, now)
    rt.window = rt.window or {}
    rt.window.open = true
end

function S.QuestDone(rt, now)
    rt.window = rt.window or {}
    rt.window.open = false
    rt.window.closesAt = math.max(rt.window.closesAt or 0, now + WINDOW)
end

function S.Gain(store, rt, factionID, delta, now, readable)
    local session = store.session
    if not session or session.paused or not isNumber(factionID) or not isNumber(delta) or delta == 0 then
        return false
    end
    local f = factionEntry(session, factionID)
    f.gain = f.gain + delta
    local samples = session.samples[factionID] or {}
    session.samples[factionID] = samples
    local elapsed = S.Elapsed(store, now)
    local sample = { elapsed, delta }
    samples[#samples + 1] = sample
    while samples[1][1] <= elapsed - S.MAX_RECENT_MINUTES * 60 do table.remove(samples, 1) end
    session.lastActivity = now
    prune(rt, now)
    if inWindow(rt, now) then
        local p = not rt.window.open and latestPending(rt, factionID, now)
        if p then
            p.sum = p.sum + delta
            f.turnInGain = f.turnInGain + delta
            sample[3] = true
        else
            rt.recentGains[#rt.recentGains + 1] = { factionID = factionID, delta = delta, t = now, sample = sample }
        end
        return false
    end
    if session.faction == nil and delta > 0 and readable then
        session.faction = factionID
        return true
    end
    return false
end

function S.TurnedIn(store, rt, questID, factionID, baseRep, standing, now)
    S.QuestDone(rt, now)
    local session = store.session
    -- Gains are not recorded without a running session, so a zero sum would fake a cap.
    if not session or session.paused then return end
    local sum, kept = 0, {}
    for _, g in ipairs(rt.recentGains or {}) do
        if g.factionID == factionID and g.t >= now - WINDOW then
            sum = sum + g.delta
            if g.sample then g.sample[3] = true end
        else
            kept[#kept + 1] = g
        end
    end
    rt.recentGains = kept
    if sum ~= 0 then
        local f = factionEntry(session, factionID)
        f.turnInGain = f.turnInGain + sum
    end
    local bonus, known = ns.Reputation.BonusPercent()
    rt.pending = rt.pending or {}
    rt.pending[#rt.pending + 1] = {
        questID = questID, factionID = factionID, baseRep = baseRep, standing = standing, at = now, sum = sum,
        bonus = known and bonus or nil,
    }
end

function S.Settle(store, rt, now)
    local pending = rt.pending
    if not pending then return end
    store.observed = store.observed or {}
    local kept = {}
    for _, p in ipairs(pending) do
        if now - p.at < WINDOW then
            kept[#kept + 1] = p
        elseif p.sum > 0 and ns.RepTrackerLogic.Plausible(p.sum, p.baseRep) then
            store.observed[p.questID] = { rep = p.sum, bonus = p.bonus }
        elseif p.sum == 0 then
            store.observed[p.questID] = { rep = 0, standing = p.standing }
        end
    end
    rt.pending = kept
end

function S.Loot(store, itemID, qty, factionOf, now)
    assert(isNumber(now), "S.Loot needs now")
    local session = store.session
    if not session or session.paused or not isNumber(qty) or qty <= 0 then return end
    local id = factionOf(itemID)
    if id == nil then return end
    local looted = factionEntry(session, id).looted
    looted[itemID] = (looted[itemID] or 0) + qty
    session.lastActivity = now
end

function S.Bank(store, rt, counts, epoch)
    local copy = {}
    for itemID, n in pairs(counts) do copy[itemID] = n end
    store.bank = { counts = copy, seen = epoch }
    rt.seenThisLogin = true
end

function S.SetFaction(store, factionID)
    local session = store.session
    if not session then return end
    session.faction = factionID
    session.manual = factionID ~= nil
end
