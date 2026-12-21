local _, ns = ...

local RT = ns.RepTracker
local S, L, T, E, I = ns.RepTrackerState, ns.RepTrackerLogic, ns.RepTrackerTurnIns, ns.RepTrackerEvents, ns.RepTrackerItems

local function AddToRoute()
    local planner = ns.RoutePlanner
    if not (planner and planner.Ready()) then return end
    planner.AddSources({ "repitems" }, function(message, _, quiet) if not quiet then ns.Print(message) end end)
end

function RT.HubToday()
    local session = RT.Current()
    local id = session and session.faction
    if not id or not I.TurnIns(id) then return end
    local model = RT.lastFaction == id and RT.lastModel or nil
    local value = model and ns.RepTrackerLines.HeldValue(model)
    if not value or value <= 0 then return end
    local line = { text = "Rep hand-ins", detail = model.name, value = "+" .. ns.UI.FormatNumber(value), valueColor = "green",
        iconFile = (RT.FactionOf(id) or {}).icon, section = "reputation", target = { faction = id } }
    local itemID = ns.RepTrackerLines.MainItem(model, T.Options(model.turnIns, model.sAfter, model.observed))
    local info = itemID and model.itemNames[itemID]
    if info and info.icon then line.iconFile = info.icon end
    if itemID then
        local name = info and info.name
        line.detail = ns.UI.FormatNumber(model.held[itemID] or 0) .. (name and " " .. name or "") .. " held (" .. model.name .. ")"
    end
    if ns.RoutePlanner and ns.RoutePlanner.Ready() then
        line.action = { icon = "add", verb = "Add to the route", detail = "Routes the hand-in NPCs.", run = AddToRoute }
    end
    return { line }
end

function RT.HubState()
    local session = RT.Current()
    if not session then return end
    if session.paused then return "Paused", "grey" end
    return "Tracking", "green"
end

local function Detail(session)
    if session.paused then return "Paused" end
    local id = session.faction
    if not id then return "Waiting for a kill" end
    local label = ns.Reputation.Standing(E.FactionData(id), RT.StartOf(id)).label
    local window = (ns.Plain.Number(ns.GetSettings("RepTracker").recentMinutes) or 10) * 60
    local rate = L.RecentRate(session.samples[id], S.Elapsed(E.Store(), E.Now()), window)
    if not rate then return label end
    return label .. ns.UI.Style.SEP .. ns.UI.FormatNumber(rate) .. "/h"
end

local function Bar(id)
    local data = E.FactionData(id)
    if not data then return end
    local st = ns.Reputation.Standing(data, RT.StartOf(id))
    if st.capped then return end
    return { cur = st.cur, max = st.max, reaction = st.reaction }
end

function RT.HubRunning()
    local session = RT.Current()
    if not session then return end
    local entry = { icon = "hubReputation", detail = Detail(session), value = ns.FarmLogic.Clock(S.Elapsed(E.Store(), E.Now())),
        paused = session.paused == true or nil, pause = RT.TogglePause, stop = RT.Stop }
    if not session.faction then
        entry.text, entry.section = "Rep tracking", "today"
    else
        entry.text, entry.section, entry.target = RT.NameOf(session.faction), "reputation", { faction = session.faction }
        entry.bar = Bar(session.faction)
    end
    return entry
end
