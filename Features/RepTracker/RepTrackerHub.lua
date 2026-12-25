local _, ns = ...

local RT = ns.RepTracker
local S, L, T, E, I = ns.RepTrackerState, ns.RepTrackerLogic, ns.RepTrackerTurnIns, ns.RepTrackerEvents, ns.RepTrackerItems

function RT.HandInText()
    local session = RT.Current()
    local id = session and session.faction
    local list = id and I.TurnIns(id)
    if not list then return end
    local held, data = {}, E.FactionData(id)
    for itemID in pairs(T.ItemIDs(list)) do held[itemID] = I.Held(itemID) end
    local value = T.Value(list, held, data and data.currentStanding, E.Store().observed)
    if value and value > 0 then return "+" .. ns.UI.FormatNumber(value) .. " to hand in" end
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

function RT.HubRunning()
    local session = RT.Current()
    if not session then return end
    local entry = { icon = "hubReputation", detail = Detail(session) }
    if not session.faction then
        entry.text, entry.section = "Rep tracking", "helpers"
    else
        entry.text, entry.section, entry.target = RT.NameOf(session.faction), "reputation", { faction = session.faction }
    end
    return entry
end
