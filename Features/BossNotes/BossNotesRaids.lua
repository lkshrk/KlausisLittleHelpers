local _, ns = ...

local BN = ns.BossNotes
local L = ns.BossNotesLogic
local P = ns.Plain

local MAX_RAIDS, MAX_BOSSES = 60, 60

local built = {}
local newest

local function Shipped()
    return ns.Data and ns.Data.RaidBosses
end

function BN.CanRun()
    return (Shipped() or EJ_GetEncounterInfoByIndex) and true or false
end

local function AnyHidden(...)
    for i = 1, select("#", ...) do
        if P.IsSecret((select(i, ...))) then return true end
    end
    return false
end

-- Second value here and below: false when the journal hid or lacked something, so it is worth asking again.
local function ReadRaid(map, journal)
    local name = P.Text((EJ_GetInstanceInfo(journal)))
    if not name then return nil, false end
    local raid = { map = map, name = name, journal = journal, wings = { { "raid", name } }, bosses = {} }
    for index = 1, MAX_BOSSES do
        local title, _, id, _, _, _, encounter = EJ_GetEncounterInfoByIndex(index, journal)
        if AnyHidden(title, id, encounter) then return nil, false end
        if not title then return raid, index > 1 end
        if encounter then
            raid.bosses[#raid.bosses + 1] = { id = encounter, journal = id, name = title, wing = "raid" }
        end
    end
    return raid, true
end

local function MarkArea(raid, uiMap)
    local found = false
    for _, info in ipairs(C_EncounterJournal.GetEncountersOnMap(uiMap)) do
        local id = P.Number(info.encounterID)
        for _, boss in ipairs(raid.bosses) do
            if id and boss.journal == id then
                boss.area, found = uiMap, true
            end
        end
    end
    return found
end

local function JournalRaid(map, journal)
    if built[map] and built[map].journal == journal then return built[map], true end
    local ok, raid, answered = pcall(ReadRaid, map, journal)
    if not (ok and answered) then return nil, false end
    if #raid.bosses == 0 then return nil, true end
    built[map] = raid
    local visit = BN.Char().visit
    if type(visit) == "table" and visit.map == map then pcall(MarkArea, raid, visit.place) end
    return raid, true
end

local function AddTier(raids, tier)
    EJ_SelectTier(tier)
    local complete = true
    for index = 1, MAX_RAIDS do
        local journal, _, _, _, _, _, _, _, _, _, map = EJ_GetInstanceByIndex(index, true)
        if P.IsSecret(journal) then return false end
        if not journal then return complete end
        local name, _, _, _, _, _, _, _, hasDifficulty = EJ_GetInstanceInfo(journal)
        if AnyHidden(map, name, hasDifficulty) or not name then
            complete = false
        elseif map and hasDifficulty then
            local raid, answered = JournalRaid(map, journal)
            raids[#raids + 1] = raid
            complete = complete and answered
        end
    end
    return complete
end

local function ReadNewest()
    local raids, level, tiers = {}, P.Number(GetServerExpansionLevel()), P.Number(EJ_GetNumTiers())
    if not (level and tiers) then return raids, false end
    local complete = true
    -- Tiers above the expansion's own are seasons, which list only some of its raids.
    local expansion = level + 1
    for tier = tiers, 1, -1 do
        complete = AddTier(raids, tier) and complete
        if tier <= expansion and (raids[1] or not complete) then break end
    end
    return raids, complete and raids[1] ~= nil
end

local function Newest()
    if newest then return newest end
    local known, before = pcall(EJ_GetCurrentTier)
    local ok, raids, complete = pcall(ReadNewest)
    before = known and P.Number(before)
    if before then EJ_SelectTier(before) end
    if not ok then return {} end
    if complete then newest = raids end
    return raids
end

local function NotedMaps(noted)
    local maps = {}
    for map, journal in pairs(noted) do
        if type(map) == "number" and type(journal) == "number" then maps[#maps + 1] = map end
    end
    table.sort(maps, function(a, b) return a > b end)
    return maps
end

local function HasNotes(raid)
    for _, boss in ipairs(raid.bosses) do
        if BN.HasNote(boss.id) then return true end
    end
    return false
end

local function InRaid()
    return P.Text((select(2, GetInstanceInfo()))) == "raid"
end

local function JournalID(mapID)
    return P.Number(C_EncounterJournal.GetInstanceForGameMap(mapID))
end

function BN.Raids()
    if Shipped() then return Shipped() end
    local raids, seen = {}, { map = {}, journal = {} }
    if not BN.CanRun() then return raids end
    local function Add(raid)
        if not raid or seen.map[raid.map] or seen.journal[raid.journal] then return end
        seen.map[raid.map], seen.journal[raid.journal] = true, true
        raids[#raids + 1] = raid
    end
    for _, raid in ipairs(Newest()) do Add(raid) end
    local here = InRaid() and P.Number((select(8, GetInstanceInfo())))
    local journal = here and JournalID(here)
    if journal then Add((JournalRaid(here, journal))) end
    local noted = BN.NotedRaids()
    for _, map in ipairs(NotedMaps(noted)) do
        local raid = JournalRaid(map, noted[map])
        if raid and HasNotes(raid) then Add(raid) end
    end
    return raids
end

-- Second value: true when the journal could not answer yet, so asking again later can help.
function BN.RaidFor(mapID)
    if Shipped() then return L.Raid(Shipped(), mapID) end
    if not (mapID and InRaid()) then return nil end
    local journal = JournalID(mapID)
    if not journal then return nil, Newest()[1] == nil end
    local raid, answered = JournalRaid(mapID, journal)
    return raid, not answered
end

-- Searches every raid read so far: the page can still show a raid the player has left.
function BN.KeepRaid(encounterID)
    for map, raid in pairs(built) do
        if L.Boss({ raid }, encounterID) then BN.NotedRaids()[map] = raid.journal end
    end
end

local function Text(value)
    local text = P.Text(value)
    if text ~= "" then return text end
end

local function AreaName(id)
    return Text(C_Map.GetAreaInfo(id))
end

function BN.Place(raid)
    if Shipped() then
        return L.Match(raid, { Text(GetSubZoneText()), Text(GetMinimapZoneText()) }, AreaName)
    end
    local uiMap = P.Number(C_Map.GetBestMapForUnit("player"))
    if uiMap and MarkArea(raid, uiMap) then return uiMap end
end
