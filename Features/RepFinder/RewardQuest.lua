local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local function Completed(id)
    local api = _G.C_QuestLog
    return api ~= nil and api.IsQuestFlaggedCompleted ~= nil and ns.Plain.Flag(api.IsQuestFlaggedCompleted(id))
end

function R.RewardQuest(fm, source)
    if type(source) ~= "table" or source.kind ~= "quest" or not source.quest then return nil end
    local id = source.quest
    local rec = R.Rec(fm, id)
    local info = { quest = id, rec = rec, done = Completed(id) or (rec ~= nil and rec.state == "done") }
    info.name = source.name or (rec and rec.name) or ("Quest " .. id)
    if info.done then return info end
    local profession
    if rec then profession = rec.profession else profession = R.QuestProfession(id) or R.SourceProfession(source.profession) end
    if profession and profession.missing then info.profession = profession.name or "profession" end
    if rec then return info end
    local entry = R.index and R.Static and R.Static(id)
    if entry and entry.giver then
        info.giver = entry.giver
        info.point, info.title = R.MapPoint(info.giver, R.HintFor(info.giver))
    elseif type(source.giver) == "table" then
        local g = source.giver
        info.giver = { npcId = g.npc, name = g.name, mapID = g.mapID, x = g.x, y = g.y, zone = g.zone }
        info.point, info.title = R.MapPoint(info.giver)
    end
    return info
end

function R.RewardQuestText(info)
    return "Quest reward: " .. info.name .. (info.profession and (" (" .. info.profession .. ")") or "")
end

function R.RewardQuestAction(info)
    if not info then return nil end
    if info.rec then return "quest" end
    if info.point then return "map" end
end

function R.RewardQuestLines(info)
    local state = info.done and "Completed" or info.profession and ("Requires " .. info.profession) or "Not completed"
    local lines = { { left = info.name, gold = true }, { left = state } }
    local action = R.RewardQuestAction(info)
    if action == "quest" then
        lines[3] = { left = "Click to show the quest.", grey = true }
    elseif action == "map" then
        lines[3] = { left = "Click to mark " .. tostring(info.title) .. " on the map.", grey = true }
    end
    return lines
end

function R.ShowRewardQuestOnMap(info)
    if info and info.point then ns.Waypoints.Show(info.point, info.title, { deferKey = "KLH_RepFinderRewardQuest" }) end
end
