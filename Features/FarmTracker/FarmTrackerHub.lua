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
    return { text = (session.kind == "fish" and "Fishing" or "Farming") .. (session.paused and " (paused)" or ""), section = "helpers" }
end

function FT.HubToggle()
    if FT.Current() then FT.Stop() else FT.ToggleFarming() end
end
