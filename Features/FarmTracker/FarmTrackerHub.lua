local _, ns = ...

local FT = ns.FarmTracker

function FT.HubState()
    local session = FT.Current()
    if not session then return end
    if session.paused then return "Paused", "grey" end
    return session.kind == "fish" and "Fishing" or "Farming", "green"
end

function FT.HubRunning()
    local session = FT.Current()
    if not session then return end
    local fish = session.kind == "fish"
    local seconds = (session.paused and session.pausedAt or GetTime()) - session.started
    local entry = { text = fish and "Fishing" or "Farming", icon = fish and "hubFishing" or "hubFarming", section = "today",
        value = ns.FarmLogic.Clock(seconds), paused = session.paused, pause = FT.TogglePause, stop = FT.Stop }
    if session.paused then
        entry.detail = "Paused"
    else
        local n = ns.FarmLogic.ItemTotal(session)
        entry.detail = ns.Numbers.Format(n) .. " " .. (fish and (n == 1 and "catch" or "catches") or (n == 1 and "item" or "items"))
    end
    return entry
end

function FT.HubToggle()
    if FT.Current() then FT.Stop() else FT.ToggleFarming() end
end
