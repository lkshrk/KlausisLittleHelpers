local F = assert(loadfile(".tools/tests/frames.lua"))()

local SECRET = {}
_G.issecretvalue = function(v) return v == SECRET end
local now, instance, level, done, sub, mini, asked = 1000, 0, 3, {}, "", "", 0
local areas = { [16805] = "The Undergrove", [16590] = "Verdant Labyrinth" }
_G.time = function() return now end
_G.GetInstanceInfo = function() return "x", "raid", level, "", 20, 0, false, instance end
_G.RequestRaidInfo = function() asked = asked + 1 end
local function Locks()
    return { IsEncounterComplete = function(map, id, difficulty)
        return map == instance and difficulty == 3 and done[id] or false
    end }
end
_G.C_RaidLocks = Locks()
_G.GetSubZoneText = function() return sub end
_G.GetMinimapZoneText = function() return mini end
_G.C_Map = { GetAreaInfo = function(id) return areas[id] end }

local db = { global = {}, char = {} }
local frames, addonNS, BN

local function Load()
    if frames then frames.Restore() end
    frames = F.Install()
    addonNS = { Data = {} }
    addonInto("Core/Core.lua", addonNS)
    addonNS.GetSettings = function() return {} end
    addonNS.GetDB = function() return db end
    for _, file in ipairs({ "Data/Bosses", "BossNotesLogic", "BossNotesState", "BossNotesSettings", "BossNotesRaids", "BossNotesRaid", "BossNotesPreview" }) do
        addonInto("Features/BossNotes/" .. file .. ".lua", addonNS)
    end
    BN = addonNS.BossNotes
    BN.Window = { Update = function() end }
    BN.Start()
    BN.Start()
end

local function Fire(event, ...) frames.FireEvent(event, ...) end
local function Enter(map) instance = map; Fire("PLAYER_ENTERING_WORLD") end
local function Zone(text) sub, mini = text, text; Fire("ZONE_CHANGED") end
local function Id()
    local current = BN.Current()
    return current and current.boss.id
end
local function Restart()
    db.char, done, sub, mini = {}, {}, "", ""
    Load()
    Enter(2981)
end

Load()
eq(#frames.frames, 2, "UIParent and one event frame")

BN.SetNote(3337, " Tank left\n"); eq(BN.Note(3337), " Tank left\n"); eq(BN.HasNote(3337), true)
BN.SetNote(3337, "  \n "); eq(BN.Note(3337), ""); eq(BN.HasNote(3337), false)
eq(db.global.BossNotes.notes[3337], nil, "a blank note is deleted")

for _, damaged in ipairs({ "x", { notes = 5 }, { notes = { [3337] = 7 } } }) do
    db.global.BossNotes = damaged
    eq(BN.Note(3337), ""); eq(BN.HasNote(3337), false)
end
BN.SetNote(3337, "a"); eq(BN.Note(3337), "a")
db.char.bossNotes = { visit = "x" }

eq(Id(), nil, "outside a raid"); eq(BN.InRaid(), false); eq(BN.IsClosed(), false)
BN.Step(1); BN.SetClosed(true); eq(BN.IsClosed(), false)
eq(BN.Raids(), addonNS.Data.RaidBosses); eq(BN.RaidFor(2981).name, "Hyjal Summit"); eq(BN.RaidFor(36), nil)

Enter(2981)
eq(BN.InRaid(), true); eq(asked, 1)
eq(Id(), 3337); eq(BN.Current().index, 1); eq(BN.Current().total, 13)
eq(BN.Current().raid.map, 2981); eq(BN.Current().note, "a")
eq(db.char.bossNotes.visit.map, 2981)

Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 0, 20, 0); eq(Id(), 3337, "wipe")
eq(asked, 2)
Fire("PLAYER_REGEN_ENABLED"); eq(asked, 3)
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 0, 20, 1); eq(Id(), 3344)

Zone("The Undergrove"); Fire("ZONE_CHANGED_INDOORS"); Fire("ZONE_CHANGED_NEW_AREA")
eq(#frames.timers, 1, "one shared place read")
eq(Id(), 3344, "not before the delay")
frames.RunTimers(); eq(Id(), 3338)

Fire("ENCOUNTER_START", 3338)
Zone("Verdant Labyrinth"); frames.RunTimers()
eq(Id(), 3338, "a zone change during a fight is ignored")

Fire("ENCOUNTER_END", SECRET, "x", 0, 20, SECRET); eq(Id(), 3338, "a hidden result waits")
done[3338] = true
Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3345)
Fire("ENCOUNTER_START", 3345); Fire("ENCOUNTER_END", SECRET, "x", 0, 20, 1); eq(Id(), 3346, "a hidden id is the pulled boss")
Fire("ENCOUNTER_START", SECRET); Fire("ENCOUNTER_END", 3346, "x", 0, 20, 1); eq(Id(), 3344, "a hidden pull, a readable end")
Fire("ENCOUNTER_START", SECRET); Fire("ENCOUNTER_END", SECRET, "x", 0, 20, 1); eq(Id(), 3344, "both hidden")

local function Unchanged(label)
    Fire("ZONE_CHANGED"); frames.RunTimers()
    eq(Id(), 3344, label)
end
sub, mini = nil, nil; Unchanged("no zone text")
sub, mini = "", ""; Unchanged("empty zone text")
sub, mini = SECRET, SECRET; Unchanged("secret zone text")
areas = {}
sub, mini = "Verdant Labyrinth", "Southern Peaks"; Unchanged("no area name")
areas = { [16805] = "The Undergrove", [16590] = "Verdant Labyrinth" }

Restart()
BN.Step(1); eq(Id(), 3344); BN.SetClosed(true)
Load(); Enter(2981)
eq(Id(), 3344, "same boss after a reload"); eq(BN.IsClosed(), true, "still closed after a reload")
local requests = asked
Enter(36); eq(Id(), nil, "a dungeon"); eq(BN.InRaid(), false); eq(db.char.bossNotes.visit.map, 2981)
Fire("ENCOUNTER_START", 3337); Fire("PLAYER_REGEN_ENABLED"); eq(db.char.bossNotes.visit.picked, 3344)
eq(asked, requests, "no raid data requested outside a listed raid")
Enter(3052); eq(Id(), 3491); eq(BN.IsClosed(), false, "a new visit")

Restart()
done[3340] = true
Fire("UPDATE_INSTANCE_INFO")
BN.Step(1); BN.Step(1); BN.Step(1); eq(db.char.bossNotes.visit.picked, 3340)
Fire("ENCOUNTER_START", 3340)
eq(Id(), 3340, "a pull proves the boss is alive"); eq(db.char.bossNotes.visit.locked, nil)
done = {}
Fire("ENCOUNTER_END", 3340, "x", 0, 20, 0); Fire("UPDATE_INSTANCE_INFO")
eq(Id(), 3340, "the empty lockout afterwards is no reset")

Restart()
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 0, 20, 1)
done[3340] = true
Fire("UPDATE_INSTANCE_INFO")
Fire("ENCOUNTER_START", 3340); Fire("ENCOUNTER_END", 3340, "x", 0, 20, 0)
eq(Id(), 3340); eq(db.char.bossNotes.visit.killed[3337], nil, "the old kill is alive again")

Restart()
Fire("ENCOUNTER_START", 3339)
done[3339] = true
Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3339, "no lockout read during a fight")
Fire("ENCOUNTER_END", 3339, "x", 0, 20, 0)
eq(Id(), 3339, "nor after the wipe"); eq(db.char.bossNotes.visit.killed[3339], nil)
Fire("UPDATE_INSTANCE_INFO"); eq(db.char.bossNotes.visit.killed[3339], true, "the next update reads it")

Restart()
Fire("ENCOUNTER_START", 3339); Fire("UPDATE_INSTANCE_INFO")
Enter(2981)
done[3339] = true
Fire("UPDATE_INSTANCE_INFO"); eq(db.char.bossNotes.visit.killed[3339], true, "entering the world ends the fight")

Restart()
done[3338] = true
Fire("UPDATE_INSTANCE_INFO"); for _ = 1, 4 do BN.Step(1) end
eq(Id(), 3338, "an arrow shows the dead Old Gloomlurker")
Zone("The Undergrove"); frames.RunTimers(); eq(Id(), 3345, "entering his area moves on to Gharalis")

Restart()
Fire("ENCOUNTER_START", 3337); Zone("The Undergrove"); frames.RunTimers()
Fire("ENCOUNTER_END", 3337, "x", 0, 20, 0); frames.RunTimers(); eq(Id(), 3337, "a wipe reads no place")
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 0, 20, SECRET); frames.RunTimers(); eq(Id(), 3337)
done[3337] = true
Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3344)
frames.RunTimers(); eq(Id(), 3338, "a kill settled by the lockout reads the place")

Restart()
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 1)
Fire("ENCOUNTER_START", 3345); Fire("ENCOUNTER_END", 3345, "x", 3, 20, 0)
BN.SetClosed(true)
local function Kept(label)
    local visit = db.char.bossNotes.visit
    eq(Id(), 3345, label); eq(visit.killed[3337], true, label); eq(BN.IsClosed(), true, label); eq(visit.difficulty, 3, label)
end
level = 0
Enter(2981); Kept("difficulty 0 at zone-in")
Fire("UPDATE_INSTANCE_INFO"); Kept("difficulty 0 with the lockout")
frames.RunTimers(); Kept("difficulty 0 at a place read")
level = 3
Fire("UPDATE_INSTANCE_INFO"); frames.RunTimers(); Kept("the difficulty is back")
Enter(2981); Kept("and at the next zone-in")

local function JoinFreshGroup()
    Restart()
    for _, id in ipairs({ 3337, 3344, 3339 }) do done[id] = true end
    Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3340, "three bosses dead in another run")
    Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 0)
end
local function Asked()
    Fire("UPDATE_INSTANCE_INFO"); Fire("UPDATE_INSTANCE_INFO"); Fire("PLAYER_REGEN_ENABLED"); Fire("UPDATE_INSTANCE_INFO")
end
JoinFreshGroup()
Asked(); eq(Id(), 3337, "the pulled boss stays after a wipe")
Load(); Enter(2981); Asked(); eq(Id(), 3337, "and after a reload")
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 1)
Asked(); eq(Id(), 3344, "the second boss follows the first, not the fourth")
Load(); Enter(2981); Asked(); eq(Id(), 3344)
done = {}
Asked(); eq(Id(), 3344, "the other run's lockout running out keeps the new kills"); eq(db.char.bossNotes.visit.killed[3337], true)
done[3337] = true; Asked(); done = {}; Asked()
eq(Id(), 3337, "a lockout of this run that empties is a reset")

Restart()
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 1); done[3337] = true; Asked()
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 0); Asked()
eq(Id(), 3337, "a stale lockout after a reset"); done = {}; Asked(); eq(Id(), 3337)
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 1); done[3337] = true; Asked(); eq(Id(), 3344)

Restart()
for _, id in ipairs({ 3337, 3344, 3339 }) do done[id] = true end
Fire("ENCOUNTER_START", 3340); Fire("ENCOUNTER_END", 3340, "x", 3, 20, 1); Asked()
eq(Id(), 3338, "joining a run with three dead bosses keeps them dead")

_G.C_RaidLocks = { IsEncounterComplete = function() error("blocked") end }
Restart(); Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3337, "a throwing lockout read")
_G.C_RaidLocks = nil
Restart(); Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3337, "no lockout API")
BN.Step(1); eq(Id(), 3344, "list order")
_G.C_RaidLocks = Locks()

local function Answer(id, value)
    return { IsEncounterComplete = function(_, boss)
        if boss == id then return value() end
        return false
    end }
end
for label, read in pairs({
    throwing = Answer(3349, function() error("blocked") end),
    secret = Answer(3349, function() return SECRET end),
    ["not a boolean"] = Answer(3349, function() return nil end),
    missing = false,
}) do
    Restart()
    Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 0, 20, 1)
    done[3337], done[3344] = true, true
    Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3339)
    _G.C_RaidLocks = read or nil
    Fire("UPDATE_INSTANCE_INFO")
    local visit = db.char.bossNotes.visit
    eq(visit.killed[3337], true, label); eq(visit.last, 3337, label); eq(Id(), 3339, label .. " keeps the cached lock")
    _G.C_RaidLocks, done = Locks(), {}
    Fire("UPDATE_INSTANCE_INFO")
    eq(next(visit.killed), nil, label .. ", then a readable empty lockout resets"); eq(Id(), 3337)
end

Restart()
done[3337] = true
Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3344)
_G.C_RaidLocks = nil
Enter(2981); eq(Id(), 3337, "entering starts from an empty lock")
_G.C_RaidLocks = Locks()

local calls = 0
BN.OnChanged(function(...) calls = calls + 1; eq(select("#", ...), 0) end)
local function Called(label, fn)
    local before = calls
    fn()
    ok(calls > before, label)
end
Called("SetNote", function() BN.SetNote(3337, "b") end)
Called("Step", function() BN.Step(1) end)
Called("SetClosed", function() BN.SetClosed(true) end)
Called("kill", function() Fire("ENCOUNTER_END", 3344, "x", 0, 20, 1) end)

local scanned = 0
for line in assert(loadfile(".tools/tests/toc.lua"))().Lines() do
    local path = line:match("^(Features\\BossNotes\\%S+%.lua)")
    if path then
        path = path:gsub("\\", "/")
        local file = assert(io.open(path))
        local source = file:read("*a")
        file:close()
        scanned = scanned + 1
        for _, word in ipairs({ "UnitGUID", "UnitName", "PLAYER_TARGET_CHANGED" }) do
            ok(not source:find(word, 1, true), path .. " reads " .. word)
        end
        if not path:find("Data/Bosses.lua", 1, true) and not path:find("BossNotesRaids.lua", 1, true) then
            ok(not source:find("RaidBosses", 1, true), path .. " reads the raid data")
        end
    end
end
eq(scanned, 13)
