local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local KEY = "repgivers"
local NOT_LOADED = "Rep givers are not loaded yet. Open the Reputation page, then add them again."
local STAYS = "Rep givers are not loaded yet; their stops stay."

local function Store()
    local data = ns.CharData("repFinder")
    if type(data.routeFactions) ~= "table" then data.routeFactions = {} end
    if type(data.routedGivers) ~= "table" then data.routedGivers = {} end
    return data
end

local function Planner()
    local RP = ns.RoutePlanner
    return RP and RP.Ready() and RP or nil
end

function R.RealModel(model)
    return model and model.loading == false and not model.questsUnavailable and not R.notice and model or nil
end

local Real = R.RealModel

local function Cached()
    if R.outdated then return nil end
    return Real(R.window and R.window.model)
end

local plans = setmetatable({}, { __mode = "k" })

function R.GiverPlan(fm)
    local plan = plans[fm]
    if plan then return plan[1], plan[2] end
    local stops, unlocated = R.GiverStops(fm)
    if not ns.QuestieReady or ns.QuestieReady() then plans[fm] = { stops, unlocated } end
    return stops, unlocated
end

local function Forget(data, faction)
    for quest, id in pairs(data.routedGivers) do
        if id == faction then data.routedGivers[quest] = nil end
    end
end

local function Collect()
    if #R.RouteFactions() == 0 then return {}, 0 end
    local model = Cached()
    if not model then
        if not R.index then return nil, NOT_LOADED, STAYS end
        model = Real(R.BuildModel())
        if not model then return nil, NOT_LOADED, STAYS end
    end
    local data = Store()
    local out, unknown = {}, 0
    for _, id in ipairs(R.RouteFactions()) do
        local fm = model.byId and model.byId[id]
        if fm then
            local stops, unlocated = R.GiverStops(fm)
            if #stops == 0 and unlocated == 0 then
                data.routeFactions[id] = nil
                Forget(data, id)
            else
                unknown = unknown + unlocated
                for _, stop in ipairs(stops) do
                    for _, quest in ipairs(stop.questIds) do data.routedGivers[quest] = id end
                    out[#out + 1] = stop
                end
            end
        end
    end
    return out, unknown
end

local function Offered()
    local ids = R.RouteFactions()
    if #ids == 0 then return {} end
    local model = R.index and Cached()
    if not model then return nil end
    local all = {}
    for _, id in ipairs(ids) do
        local fm = model.byId and model.byId[id]
        if fm then
            for _, stop in ipairs((R.GiverPlan(fm))) do all[#all + 1] = stop end
        end
    end
    return ns.RouteSources.Merge({ all })
end

local function Count()
    local stops = Offered()
    return stops and ns.RouteMix.NewStops(KEY, stops)
end

local function Preview(limit)
    local stops = Offered()
    if not stops then return nil end
    return ns.RouteSources.NewRows(KEY, stops, limit, function(_, n)
        return n .. (n == 1 and " quest" or " quests")
    end)
end

local function Ended()
    local data = Store()
    data.routeFactions, data.routedGivers = {}, {}
end

local function Taken(id)
    local taken = ns.Plain.Flag(C_QuestLog.IsQuestFlaggedCompleted(id)) or ns.Plain.Number(C_QuestLog.GetLogIndexForQuestID(id)) ~= nil
    if taken then Store().routedGivers[id] = nil end
    return taken
end

function R.RegisterRoutes()
    local RP = ns.RoutePlanner
    if not RP then return end
    RP.RegisterSource(KEY, {
        title = "Rep givers", order = 30, refresh = true, questLog = false, verb = "Pick up", stopIcon = "questAvailable",
        noun = { "giver", "givers" }, windowTitle = "Rep Route", empty = "No quest givers to route.",
        refreshTip = "Route the chosen factions' givers again.", finishedText = "Refresh routes the chosen factions' givers.",
        collect = Collect, count = Count, preview = Preview, done = Taken, ended = Ended,
        hint = function() if #R.RouteFactions() == 0 then return "Choose a faction with the Rep givers add button." end end,
    })
end

function R.RouteFactions()
    local ids = {}
    for id, on in pairs(Store().routeFactions) do
        if on then ids[#ids + 1] = id end
    end
    table.sort(ids)
    return ids
end

function R.AddFactionToRoute(id)
    local RP = Planner()
    if not RP or (ns.RouteMix and not ns.RouteMix.Enabled(KEY)) then return false end
    Store().routeFactions[id] = true
    RP.AddSources({ KEY }, function(message, _, quiet) if not quiet then ns.Print(message) end end)
    return true
end

function R.RemoveFactionFromRoute(id)
    local data = Store()
    data.routeFactions[id] = nil
    local offered, model = {}, R.window and Real(R.window.model)
    for _, other in ipairs(R.RouteFactions()) do
        local fm = model and model.byId and model.byId[other]
        if fm then
            for _, stop in ipairs((R.GiverStops(fm))) do
                for _, quest in ipairs(stop.questIds) do offered[quest] = other end
            end
        end
    end
    local gone = {}
    for quest, faction in pairs(data.routedGivers) do
        if faction == id then
            if offered[quest] then
                data.routedGivers[quest] = offered[quest]
            else
                data.routedGivers[quest] = nil
                gone[#gone + 1] = quest
            end
        end
    end
    local RP = ns.RoutePlanner
    if RP and #gone > 0 then RP.StopDoneMany(gone, KEY) end
end
