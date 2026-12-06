local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local questChain, chainName = {}, {}
local watcher

local function Api()
    if not ns.AddonLoaded("BtWQuests") then return nil end
    local db, chars = _G.BtWQuestsDatabase, _G.BtWQuestsCharacters
    if type(db) ~= "table" or type(chars) ~= "table" then return nil end
    return db, chars
end

local function Lookup(db, character, questId)
    local result = db:GetQuestItem(questId, character)
    local target = type(result) == "table" and rawget(result, "item")
    if type(target) == "table" and rawget(target, "type") == "chain" then return rawget(target, "id") end
end

local function ChainOf(db, character, questId)
    if questChain[questId] == nil then
        local good, chain = pcall(Lookup, db, character, questId)
        if not good then return nil end
        questChain[questId] = chain or false
    end
    return questChain[questId] or nil
end

local function NameOf(db, chain)
    if chainName[chain] == nil then
        local good, name = pcall(db.GetChainName, db, chain)
        if not good then return nil end
        chainName[chain] = type(name) == "string" and name ~= "" and name or false
    end
    return chainName[chain] or nil
end

local function StepIds(rec)
    local ids = { rec.id }
    for _, list in ipairs({ rec.entry.chain, rec.entry.also or {} }) do
        for _, step in ipairs(list) do
            if step.id ~= rec.id then ids[#ids + 1] = step.id end
        end
    end
    return ids
end

function R.ChainName(rec)
    local db, chars = Api()
    if not db then return nil end
    local good, character = pcall(chars.GetPlayer, chars)
    if not good or character == nil then return nil end
    local counts, order, own = {}, {}, nil
    for i, id in ipairs(StepIds(rec)) do
        local chain = ChainOf(db, character, id)
        if chain then
            if i == 1 then own = chain end
            if not counts[chain] then order[#order + 1] = chain end
            counts[chain] = (counts[chain] or 0) + 1
        end
    end
    local best = own
    for _, chain in ipairs(order) do
        if not best or counts[chain] > counts[best] then best = chain end
    end
    return best and NameOf(db, best)
end

function R.NameChains(entries)
    for _, rec in ipairs(entries) do
        rec.chainName = rec.entry and #rec.entry.chain >= 2 and R.ChainName(rec) or nil
    end
end

local function Shown()
    return R.window ~= nil and R.window:IsShown()
end

function R.WatchChainNames()
    if watcher then return end
    watcher = CreateFrame("Frame")
    watcher:RegisterEvent("ADDON_LOADED")
    watcher:SetScript("OnEvent", function(_, _, name)
        if type(name) ~= "string" or name:sub(1, 9) ~= "BtWQuests" then return end
        questChain, chainName = {}, {}
        if Shown() then
            ns.UI.Defer("KLH_RepFinderRefresh", function()
                if Shown() then R.Render() end
            end)
        end
    end)
end
