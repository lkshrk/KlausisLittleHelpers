local _, ns = ...

local function Settings()
    return ns.GetSettings("FarmTracker")
end

function ns.FarmOptions(FT)
    return {
        fishIdleMinutes = {
            type = "range", order = 1, min = 1, max = 60, step = 1, name = "Fishing idle minutes",
            desc = "End a fishing session after this many minutes without a cast.",
            get = function() return Settings().fishIdleMinutes end,
            set = function(_, v) Settings().fishIdleMinutes = v end,
        },
        keepZones = {
            type = "toggle", order = 2, name = "Keep going in other zones",
            desc = "Farming and fishing sessions go on when you change zones. Each zone still keeps its own history;"
                .. " the all-time numbers cover the zones you visited.",
            get = function() return Settings().keepZones end,
            set = function(_, v) Settings().keepZones = v end,
        },
        resetArea = {
            type = "execute", order = 3, name = "Reset this area",
            desc = "Clear the history of the area the running session records into, and restart the session.",
            confirm = true, confirmText = "Clear this area's farming history?",
            disabled = function() return FT.Current() == nil end,
            func = function() FT.ResetArea() end,
        },
        resetAllAreas = {
            type = "execute", order = 4, name = "Reset all areas",
            desc = "Clear all characters' area history and restart the running session, if any.",
            confirm = true, confirmText = "Clear farming history for all areas and characters?",
            func = function() FT.ResetAllAreas() end,
        },
    }
end
