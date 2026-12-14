local M = {}

local DOABLE = { AVAILABLE = 0, COMPLETED = 1, QUEST_LOG = 2, BLACKLISTED = 3, EXCEED_REPUTATION = 4, PARENT_ACTIVE = 5,
    WRONG_RACE = 6, NO_PREQUESTSINGLE = 7, WRONG_CLASS = 8, MISSING_REPUTATION = 9, NO_PREQUESTGROUP = 11,
    NEXTQUESTINCHAIN_ACTIVE_OR_COMPLETED = 13, EXCLUSIVE_COMPLETED = 14, LEVEL_TOO_HIGH = 25, LEVEL_TOO_LOW = 26 }
local BRIEFS = { [0] = "Available", [1] = "Unavailable: Already complete", [2] = "Available: Player is on quest",
    [9] = "Unavailable: Reputation too low", [26] = "Unavailable: Level too low" }
local SPAWNS = { [8001] = { [16] = { { 42.0, 38.9 } } } }

function M.Install(db, states, frameEnv)
    states = states or {}
    local saved = {}
    local function Set(name, value)
        if saved[name] == nil then saved[name] = { rawget(_G, name) } end
        _G[name] = value
    end
    local h = { modules = {}, done = {}, log = {}, complete = {}, standing = {}, timers = {} }
    h.standing[576] = { reaction = 4, currentStanding = 2862, currentReactionThreshold = 0, nextReactionThreshold = 3000 }

    local pointers = {}
    for id in pairs(db) do pointers[id] = 1 end
    h.modules.QuestieDB = {
        QuestPointers = pointers,
        DoableStates = DOABLE,
        QueryQuest = function(id, fields)
            local rec = db[id]
            if not rec then return nil end
            local out = {}
            for i, f in ipairs(fields) do out[i] = rec[f] end
            return out
        end,
        IsDoableVerbose = function(id, returnText)
            if not returnText then return "", false, 0 end
            local s = states[id]
            if s == nil then s = 0 end
            if s == false then return "Available", false end
            if s == "unknown" then return "Unavailable: Another breadcrumb is active", true end
            return BRIEFS[s] or "Unavailable: Other", s ~= 0 and s ~= 2 and s ~= 5, s
        end,
        GetQuest = function() return { Starts = { NPC = { 8001 } } } end,
        GetNPC = function(_, id) return { name = "Ekkal", spawns = SPAWNS[id] } end,
    }
    h.modules.ZoneDB = { GetUiMapIdByAreaId = function(_, area) return area == 16 and 1447 or nil end }
    h.modules.DistanceUtils = { GetNearestFinisherOrStarter = function() return nil end }

    Set("QuestieLoader", { ImportModule = function(_, name)
        h.modules[name] = h.modules[name] or {}
        return h.modules[name]
    end })
    Set("C_QuestLog", { IsQuestFlaggedCompleted = function(id) return h.done[id] == true end, IsOnQuest = function(id) return h.log[id] == true end,
        IsComplete = function(id) return h.complete[id] == true end })
    Set("C_Item", {
        GetItemNameByID = function(id) return id == 900 and "Pouch" or nil end,
        GetItemCount = function() return 2 end,
        GetItemIconByID = function() return 134344 end,
    })
    Set("C_Reputation", { GetFactionDataByID = function(id) return h.standing[id] end })
    Set("C_Map", { GetMapInfo = function(id) return id == 1447 and { name = "Azshara" } or nil end })
    Set("UnitFactionGroup", function() return "Alliance" end)
    Set("UnitLevel", function() return 60 end)

    if frameEnv then
        function h.Flush()
            while #frameEnv.timers > 0 do frameEnv.RunTimers() end
        end
    else
        Set("C_Timer", { After = function(_, fn) h.timers[#h.timers + 1] = fn end })
        Set("CreateFrame", function()
            return setmetatable({}, { __index = function() return function() end end })
        end)
        function h.Flush()
            while #h.timers > 0 do table.remove(h.timers, 1)() end
        end
    end

    function h.Restore()
        for name, s in pairs(saved) do _G[name] = s[1] end
        saved = {}
    end
    return h
end

return M
