local _, ns = ...

local BN = ns.BossNotes
local L = ns.BossNotesLogic
local P = ns.Plain

local raid, retry, visit, fight, frame, stepped
local lock = {}
local queued = false

local function ReadLock()
    local read = C_RaidLocks and C_RaidLocks.IsEncounterComplete
    if not read then return false end
    local done = {}
    for _, boss in ipairs(raid.bosses) do
        local ok, complete = pcall(read, raid.map, boss.id, visit.difficulty)
        if not ok or P.IsSecret(complete) or type(complete) ~= "boolean" then return false end
        done[boss.id] = complete or nil
    end
    lock = done
    return true
end

local function Pull(id)
    if id then L.Pull(raid, visit, lock, id, time()) end
end

local function ReadInstance()
    local _, _, level, _, _, _, _, map = GetInstanceInfo()
    level = P.Number(level)
    if level == 0 then level = nil end
    return P.Number(map), level
end

local function StartVisit(saved, map, difficulty)
    visit = L.Visit(saved, map, time(), difficulty)
    BN.Char().visit = visit
end

-- The event can come before the game reports the new difficulty, so later reads check it too.
local function CheckDifficulty()
    local map, level = ReadInstance()
    if map ~= raid.map then return false end
    if not L.OtherDifficulty(visit, level) then
        visit.difficulty = visit.difficulty or level
        return false
    end
    StartVisit(visit, raid.map, level)
    lock = {}
    Pull(P.Number(fight))
    RequestRaidInfo()
    return true
end

local function ReadPlace()
    queued = false
    if not raid or fight then return end
    CheckDifficulty()
    L.Enter(raid, visit, lock, BN.Place(raid), time())
    if not BN.Setting("follow") then L.Pin(raid, visit, lock) end
    BN.Changed()
end

local function Unpinned()
    return not BN.Setting("follow") and not visit.pinned
end

local function QueuePlace()
    if queued then return end
    queued = true
    C_Timer.After(1, ReadPlace)
end

local handlers = {
    ZONE_CHANGED = QueuePlace,
    ZONE_CHANGED_INDOORS = QueuePlace,
    ZONE_CHANGED_NEW_AREA = QueuePlace,
}

local function EnterRaid()
    local map, level = ReadInstance()
    raid, retry, stepped = nil, nil, nil
    if map then raid, retry = BN.RaidFor(map) end
    if not raid then return end
    StartVisit(BN.Char().visit, map, level)
    ReadLock()
    Pull(P.Number(fight))
    RequestRaidInfo()
    QueuePlace()
    BN.StopPreview()
end

function handlers.PLAYER_ENTERING_WORLD()
    fight, lock = nil, {}
    EnterRaid()
end

function handlers.UPDATE_INSTANCE_INFO()
    if fight then return end
    local changed = CheckDifficulty()
    local settled = ReadLock() and L.Sync(raid, visit, lock, time())
    if changed or settled or Unpinned() then QueuePlace() end
end

function handlers.PLAYER_DIFFICULTY_CHANGED()
    if not CheckDifficulty() then RequestRaidInfo() end
    QueuePlace()
end

function handlers.ENCOUNTER_START(encounterID)
    local id = P.Number(encounterID)
    fight = id or true
    Pull(id)
end

function handlers.ENCOUNTER_END(encounterID, _, _, _, success)
    local id = P.Number(encounterID) or P.Number(fight)
    fight = nil
    if id and P.Number(success) == 1 and L.Kill(raid, visit, id, time()) then QueuePlace() end
    RequestRaidInfo()
end

function handlers.PLAYER_REGEN_ENABLED()
    RequestRaidInfo()
end

local function OnEvent(_, event, ...)
    if event == "ENCOUNTER_START" then BN.StopPreview() end
    if not raid and event ~= "PLAYER_ENTERING_WORLD" then
        if not retry then return end
        if event == "ENCOUNTER_START" then fight = P.Number((...)) or true end
        EnterRaid()
        if not raid then
            if event == "ENCOUNTER_END" then fight = nil end
            return
        end
    end
    handlers[event](...)
    BN.Changed()
end

function BN.InRaid()
    return raid ~= nil
end

function BN.Current()
    if not raid then return nil end
    local boss, index = L.Shown(raid, visit, lock, BN.Setting("follow"))
    if not boss then return nil end
    return { boss = boss, raid = raid, index = index, total = #raid.bosses, note = BN.Note(boss.id), stepped = stepped == boss.id }
end

function BN.IsClosed()
    if not raid then return false end
    if visit.closed == nil then return not BN.Setting("autoOpen") end
    return visit.closed == true
end

function BN.SetClosed(on)
    if not raid then return end
    visit.closed = on and true or false
    BN.Changed()
end

--- A change of the setting must not close a window that is open now.
function BN.KeepOpenState()
    if raid and not BN.IsClosed() then visit.closed = false end
end

function BN.FollowChanged()
    if not raid then return end
    if BN.Setting("follow") then visit.pinned = nil else L.Pin(raid, visit, lock) end
end

function BN.InFight()
    return raid ~= nil and fight ~= nil
end

function BN.Step(delta)
    if not raid then return end
    stepped = L.Step(raid, visit, lock, delta, time(), BN.Setting("follow"))
    BN.Changed()
end

function BN.Start()
    if not frame then
        BN.OnChanged(BN.Window.Update)
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", OnEvent)
    end
    for event in pairs(handlers) do frame:RegisterEvent(event) end
    -- At login the instance is not known yet; PLAYER_ENTERING_WORLD follows then.
    if _G.IsPlayerInWorld and _G.IsPlayerInWorld() then
        handlers.PLAYER_ENTERING_WORLD()
        BN.Changed()
    end
end

function BN.Stop()
    if not frame then return end
    for event in pairs(handlers) do frame:UnregisterEvent(event) end
    raid, retry, fight, stepped, lock = nil, nil, nil, nil, {}
    BN.StopPreview()
    BN.Changed()
end
