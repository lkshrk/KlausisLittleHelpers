local _, ns = ...

local RR = {}
ns.RepTrackerRoute = RR

local KEY = "repitems"
local NOT_LOADED = "Rep hand-ins are not loaded yet. Open the Reputation page, then add them again."
local STAYS = "Rep hand-ins are not loaded yet; their stops stay."


local places, prepared, pending, failedOn = {}, false, false, nil

function RR.Reset()
    ns.Async.Cancel("KLH_RepHandInPlaces")
    places, prepared, pending, failedOn = {}, false, false, nil
end

local function IndexRef() return ns.RepFinder and ns.RepFinder.index or false end
local function PlacesFailed() return failedOn ~= nil and failedOn == IndexRef() end

local function Routed()
    local data = ns.CharData("repTracker")
    if type(data.routed) ~= "table" then data.routed = {} end
    return data.routed
end

local function BagCache()
    return ns.RouteMix.Memo("repitems.bags", function() return {} end)
end

local function Bagged(cache, itemID)
    if cache[itemID] == nil then cache[itemID] = ns.Bags.Count(itemID) end
    return cache[itemID]
end

local function Place(quest)
    local R = ns.RepFinder
    local npc = ns.RepQuests.HandIn(quest)
    if not npc then return false end
    local hint = R.HintFor(npc)
    local point, title = R.MapPoint(npc, hint)
    if not (point and point.x and point.y) then return false end
    return { mapID = point.mapID, x = point.x, y = point.y, title = title, hint = hint and hint.text }
end

local PLACES = "KLH_RepHandInPlaces"

local function Places()
    local I = ns.RepTrackerItems
    for _, faction in ipairs(ns.Data.RepFactions or {}) do
        for _, t in ipairs(I.TurnIns(faction.id) or {}) do
            local quest = t.quests[1]
            ns.Async.Yield(true)
            if quest and not places[quest] then places[quest] = Place(quest) end
        end
    end
end

local function Prepare()
    if PlacesFailed() or not ns.RepTrackerItems.BuildNow() then return false end
    if not ns.Async.Running(PLACES) then
        ns.Async.Run(PLACES, Places, function(ok)
            if not ok then failedOn = IndexRef() return end
            if prepared then return end
            prepared = true
            if ns.Hub then ns.Hub.Refresh() end
        end)
    end
    return prepared
end

local function Busy()
    return ns.Async.Running("KLH_RepTurnIns") or ns.Async.Running(PLACES) or PlacesFailed() or ns.RepTrackerItems.Failed()
end

local function Plan()
    local I, T, E = ns.RepTrackerItems, ns.RepTrackerTurnIns, ns.RepTrackerEvents
    local observed = E.Store().observed
    local cache, left, seen, offers, unknown = BagCache(), {}, {}, {}, 0
    for _, faction in ipairs(ns.Data.RepFactions or {}) do
        local list = I.TurnIns(faction.id)
        local data = list and E.FactionData(faction.id)
        if data then
            for _, option in ipairs(T.Options(list, data.currentStanding, observed)) do
                local t, quest = option.t, option.t.quests[1]
                local covered = quest and not seen[quest] and #t.items > 0
                for _, item in ipairs(covered and t.items or {}) do
                    if left[item[1]] == nil then left[item[1]] = Bagged(cache, item[1]) end
                    if left[item[1]] < item[2] then covered = false end
                end
                if covered then
                    seen[quest] = true
                    if places[quest] then
                        for _, item in ipairs(t.items) do left[item[1]] = left[item[1]] - item[2] end
                        offers[#offers + 1] = { quest = quest, items = t.items, faction = faction.id, place = places[quest] }
                    else
                        unknown = unknown + 1
                    end
                end
            end
        end
    end
    return offers, unknown
end

local function QuestName(id)
    local R = ns.RepFinder
    return R and R.QuestName and R.QuestName(id) or ("Quest " .. id)
end

local function InRoute()
    local ids = {}
    for _, leg in ipairs(ns.RouteState and ns.RouteState.legs or {}) do
        for _, id in ipairs(leg.stop and leg.stop.questIds or {}) do ids[id] = true end
    end
    return ids
end

local function Collect()
    if not Prepare() then return nil, NOT_LOADED, STAYS end
    local offers, unknown = Plan()
    local byKey, stops, needs = {}, {}, {}
    for _, offer in ipairs(offers) do
        local p = offer.place
        local key = p.mapID .. ":" .. p.x .. ":" .. p.y
        local stop = byKey[key]
        if not stop then
            stop = { mapID = p.mapID, x = p.x, y = p.y, name = p.title, title = p.title, hint = p.hint, quests = {}, questIds = {} }
            byKey[key], stops[#stops + 1] = stop, stop
        end
        local n = #stop.questIds + 1
        stop.questIds[n], stop.quests[n] = offer.quest, QuestName(offer.quest)
        local items = {}
        for i, item in ipairs(offer.items) do items[i] = { item[1], item[2] } end
        needs[offer.quest] = { items = items, faction = offer.faction }
    end
    local routed, live = Routed(), InRoute()
    for quest in pairs(routed) do
        if not needs[quest] and not live[quest] then routed[quest] = nil end
    end
    for quest, need in pairs(needs) do routed[quest] = need end
    return stops, unknown
end

local function Offered()
    local byKey, stops = {}, {}
    for _, offer in ipairs((Plan())) do
        local p = offer.place
        local key = p.mapID .. ":" .. p.x .. ":" .. p.y
        local stop = byKey[key]
        if not stop then
            stop = { name = p.title, mapID = p.mapID, x = p.x, y = p.y, questIds = {} }
            byKey[key], stops[#stops + 1] = stop, stop
        end
        stop.questIds[#stop.questIds + 1] = offer.quest
    end
    return ns.RouteSources.Merge({ stops })
end

local function Count()
    if not prepared then
        local R = ns.RepQuests
        if R and R.HasIndex() and not pending and not Busy() then
            pending = true
            _G.C_Timer.After(0, function()
                pending = false
                Prepare()
            end)
        end
        return nil
    end
    return ns.RouteMix.NewStops(KEY, Offered())
end

local function Preview(limit)
    if not prepared then return nil end
    return ns.RouteSources.NewRows(KEY, Offered(), limit, function(_, n)
        return n .. (n == 1 and " hand-in" or " hand-ins")
    end)
end

local function Allowed(need, questId)
    local I, T, E = ns.RepTrackerItems, ns.RepTrackerTurnIns, ns.RepTrackerEvents
    if not (need.faction and I.Built()) then return true end
    local data = E.FactionData(need.faction)
    if not data then return true end
    for _, t in ipairs(I.TurnIns(need.faction) or {}) do
        if t.quests[1] == questId then
            return T.Allowed(t, data.currentStanding, E.Store().observed)
        end
    end
    return true
end

local function Done(questId)
    local need = Routed()[questId]
    if not need then return false end
    local cache = BagCache()
    for _, item in ipairs(need.items or {}) do
        if Bagged(cache, item[1]) < item[2] then return true end
    end
    return not Allowed(need, questId)
end

function RR.Register()
    local RP = ns.RoutePlanner
    if not RP then return end
    RP.RegisterSource(KEY, {
        title = "Rep hand-ins", order = 40, refresh = true, questLog = false, verb = "Hand in", stopIcon = "questActive", rowIcon = "hubReputation",
        noun = { "hand-in", "hand-ins" }, windowTitle = "Rep Route", empty = "No rep hand-ins to route.",
        refreshTip = "Route your rep hand-ins again.", finishedText = "Refresh routes the rep hand-ins you can make.",
        collect = Collect, count = Count, preview = Preview, done = Done,
    })
end
