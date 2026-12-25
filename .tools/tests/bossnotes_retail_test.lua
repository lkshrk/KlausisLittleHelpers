local F = assert(loadfile(".tools/tests/frames.lua"))()

local SECRET = {}
local A, B, C, SEASON = 9001, 9002, 9003, 9005
local INSTANCES = {
    [890] = { name = "World", map = 2774, shown = false, bosses = { { 2890, 3890, "World Boss" } } },
    [900] = { name = "Raid A", map = A, shown = true, bosses = { { 2501, 3001, "One" }, { 2502, 3002, "Two" }, { 2503, 3003, "Three" } } },
    [910] = { name = "Raid B", map = B, shown = true, bosses = { { 2511, 3011, "Four" }, { 2512, nil, "Unlisted" }, { 2513, 3013, "Five" } } },
    [930] = { name = "Raid C", map = C, shown = true, bosses = { { 2531, 3031, "Six" } } },
    [940] = { name = "Dungeon", map = 9004, shown = true, bosses = { { 2541, 3041, "Seven" } } },
    [950] = { name = "Season Raid", map = SEASON, shown = true, bosses = { { 2551, 3051, "Eight" } } },
}
local BY_MAP = { [A] = 900, [B] = 910, [C] = 930, [9004] = 940, [SEASON] = 950 }
local ON_MAP = { [501] = { 2501, 2502 }, [502] = { 2503 }, [503] = {}, [504] = { 2502, 2503 }, [505] = { 2531 } }

local tiers, tier, serverLevel, empty, throwing, noBosses, selects, asked
local kind, level, instance, uiMap, done = "raid", 16, 0, nil, {}

local function Reset()
    tiers = { [11] = { 930 }, [12] = { 890, 900, 910 } }
    tier, serverLevel, empty, throwing, noBosses, selects, asked = 3, 11, false, nil, nil, 0, {}
    kind, level, instance, uiMap, done = "raid", 16, 0, nil, {}
end
Reset()

local GLOBALS = {
    issecretvalue = function(v) return v == SECRET end,
    time = function() return 1000 end,
    RequestRaidInfo = function() end,
    GetInstanceInfo = function() return "x", kind, level, "", 20, 0, false, instance end,
    GetServerExpansionLevel = function() return serverLevel end,
    C_RaidLocks = { IsEncounterComplete = function(map, id, difficulty)
        asked[#asked + 1] = map .. "/" .. id .. "/" .. difficulty
        return (done[id] == true or done[id] == difficulty) and true or false
    end },
    C_Map = { GetBestMapForUnit = function(unit) return unit == "player" and uiMap or nil end },
    C_EncounterJournal = {
        GetInstanceForGameMap = function(map) return BY_MAP[map] end,
        GetEncountersOnMap = function(map)
            local out = {}
            for i, id in ipairs(ON_MAP[map] or {}) do out[i] = { encounterID = id, mapX = 0, mapY = 0 } end
            return out
        end,
    },
    EJ_GetNumTiers = function() return 12 end,
    EJ_GetCurrentTier = function() return tier end,
    EJ_SelectTier = function(index) tier, selects = index, selects + 1 end,
    EJ_GetInstanceByIndex = function(index, isRaid)
        eq(isRaid, true, "only raids are listed")
        if throwing == "list" then error("blocked") end
        local id = not empty and tiers[tier] and tiers[tier][index]
        if not id then return nil end
        local it = INSTANCES[id]
        return id, it.name, "", 1, 1, 1, 1, 1, "link", it.shown, it.map
    end,
    EJ_GetInstanceInfo = function(id)
        if type(id) ~= "number" then error("Usage: EJ_GetInstanceInfo") end
        local it = not empty and INSTANCES[id]
        if not it then return nil end
        return it.name, "", 1, 1, 1, 1, 1, "link", it.shown, it.map
    end,
    EJ_GetEncounterInfoByIndex = function(index, id)
        if throwing == id then error("blocked") end
        local boss = not empty and noBosses ~= id and INSTANCES[id] and INSTANCES[id].bosses[index]
        if not boss then return nil end
        return boss[3], "", boss[1], 1, "link", id, boss[2], INSTANCES[id].map
    end,
}
for name, value in pairs(GLOBALS) do _G[name] = value end

local db = { global = {}, char = {} }
local frames, addonNS, BN

local function Load(data)
    if frames then frames.Restore() end
    frames = F.Install()
    addonNS = { Data = data }
    addonInto("Core/Core.lua", addonNS)
    addonNS.GetSettings = function() return {} end
    addonNS.GetDB = function() return db end
    for _, file in ipairs({ "BossNotesLogic", "BossNotesState", "BossNotesSettings", "BossNotesRaids", "BossNotesRaid", "BossNotesPreview" }) do
        addonInto("Features/BossNotes/" .. file .. ".lua", addonNS)
    end
    BN = addonNS.BossNotes
    BN.Window = { Update = function() end }
    BN.Start()
end

local function Restart()
    Reset()
    db.global, db.char = {}, {}
    Load()
end
local function Fire(event, ...) frames.FireEvent(event, ...) end
local function Enter(map, what) instance, kind = map, what or "raid"; Fire("PLAYER_ENTERING_WORLD") end
local function Go(map) uiMap = map; Fire("ZONE_CHANGED"); frames.RunTimers() end
local function Id()
    local current = BN.Current()
    return current and current.boss.id
end
local function Names()
    local out = {}
    for i, raid in ipairs(BN.Raids()) do out[i] = raid.name end
    return table.concat(out, ",")
end

Restart()
eq(Names(), "Raid A,Raid B", "the newest tier without its world bosses"); eq(tier, 3, "the tier selected before is back")
local raid = BN.Raids()[1]
eq(raid.map, A); eq(raid.journal, 900); eq(#raid.wings, 1); eq(raid.wings[1][1], "raid"); eq(raid.wings[1][2], "Raid A")
eq(#raid.bosses, 3)
local boss = raid.bosses[2]
eq(boss.id, 3002); eq(boss.journal, 2502); eq(boss.name, "Two"); eq(boss.wing, "raid"); eq(boss.area, nil)
local second = BN.Raids()[2]
eq(#second.bosses, 2, "a boss without an encounter id is left out"); eq(second.bosses[2].id, 3013)
local before = selects
eq(Names(), "Raid A,Raid B"); eq(selects, before, "a good list is read once"); eq(BN.Raids()[1], raid)

for _, where in ipairs({ "list", 900, 910 }) do
    Restart()
    throwing = where
    BN.Raids()
    eq(tier, 3, "the tier is back after an error in " .. where)
    throwing = nil
    eq(Names(), "Raid A,Raid B", "and the next read is complete")
end

Restart()
empty = true
eq(Names(), ""); eq(tier, 3)
empty = false
eq(Names(), "Raid A,Raid B", "an empty journal is read again")

Restart()
noBosses = 900
eq(Names(), "Raid B")
noBosses = nil
eq(Names(), "Raid A,Raid B", "a list with an unreadable raid is not kept")

for field, name in ipairs({ "journal id", "encounter id", "name" }) do
    Restart()
    local entry = INSTANCES[900].bosses[3]
    local plain = entry[field]
    entry[field] = SECRET
    eq(Names(), "Raid B", "a raid with a hidden boss " .. name .. " is not listed in part")
    Enter(A); eq(BN.InRaid(), false); Enter(0, "none")
    entry[field] = plain
    eq(Names(), "Raid A,Raid B"); eq(#BN.Raids()[1].bosses, 3, "and the next read is whole")
end

local byIndex = GLOBALS.EJ_GetInstanceByIndex
for _, position in ipairs({ 1, 11 }) do
    Restart()
    _G.EJ_GetInstanceByIndex = function(index, isRaid)
        local out = { byIndex(index, isRaid) }
        if index == 3 then out[position] = SECRET end
        return unpack(out, 1, 11)
    end
    eq(Names(), "Raid A", "a hidden list entry"); eq(tier, 3)
    _G.EJ_GetInstanceByIndex = byIndex
    eq(Names(), "Raid A,Raid B", "is read again")
end
Restart()
INSTANCES[910].shown = SECRET
eq(Names(), "Raid A"); INSTANCES[910].shown = true
eq(Names(), "Raid A,Raid B", "a hidden difficulty is read again")

Restart()
local calls = 0
local function Endless(...)
    calls = calls + 1
    if calls > 100000 then error("endless") end
    return ...
end
_G.EJ_GetEncounterInfoByIndex = function(index) return Endless("Boss", "", index, 1, "link", 900, index, A) end
_G.EJ_GetInstanceByIndex = function() return Endless(900, "Raid A", "", 1, 1, 1, 1, 1, "link", true, A) end
eq(Names(), "Raid A"); ok(calls < 1000, "a guide that never ends is cut off: " .. calls)
_G.EJ_GetEncounterInfoByIndex, _G.EJ_GetInstanceByIndex = GLOBALS.EJ_GetEncounterInfoByIndex, byIndex

for _, name in ipairs({ "GetServerExpansionLevel", "EJ_GetNumTiers" }) do
    for _, value in ipairs({ SECRET, false }) do
        Restart()
        _G[name] = function() return value or nil end
        eq(pcall(BN.Raids), true); eq(tier, 3)
        _G[name] = GLOBALS[name]
        tiers[12] = { 890, 900, 910 }
        local expected = selects
        eq(Names(), "Raid A,Raid B"); ok(selects > expected, name .. ": an unreadable answer is not kept")
    end
end

Restart()
tiers[12] = { 890 }
eq(Names(), "Raid C", "a tier with world bosses only is passed over")

Restart()
tiers[12], tiers[11], serverLevel = { 950, 900 }, { 890, 900, 910, 950 }, 10
eq(Names(), "Season Raid,Raid A,Raid B", "a season tier is joined by its expansion, each raid once"); eq(tier, 3)

Restart()
Enter(A)
eq(Id(), 3001); eq(BN.Current().index .. "/" .. BN.Current().total, "1/3")
eq(table.concat(asked, " "), "9001/3001/16 9001/3002/16 9001/3003/16", "the lockout is read for the current difficulty")
Go(502); eq(Id(), 3003)
Fire("ENCOUNTER_START", 3003); Fire("ENCOUNTER_END", 3003, "Three", 16, 20, 1); eq(Id(), 3001)
Go(501); eq(Id(), 3001)
Fire("ENCOUNTER_START", 3001); Fire("ENCOUNTER_END", 3001, "One", 16, 20, 1); eq(Id(), 3002)

Restart()
Enter(A); uiMap = 502
Fire("ENCOUNTER_START", 3001); Fire("ZONE_CHANGED"); frames.RunTimers()
Fire("ENCOUNTER_END", 3001, "One", 16, 20, 0); frames.RunTimers(); eq(Id(), 3001, "a wipe on another map keeps the pulled boss")
Fire("ENCOUNTER_START", 3001); Fire("ENCOUNTER_END", 3001, "One", 16, 20, 1); eq(Id(), 3002)
frames.RunTimers(); eq(Id(), 3003, "after a kill the map entered during the fight counts")

local function ClearNormal()
    Restart()
    level = 14
    Enter(A)
    for _, b in ipairs(BN.Raids()[1].bosses) do
        Fire("ENCOUNTER_START", b.id); Fire("ENCOUNTER_END", b.id, b.name, 14, 20, 1); done[b.id] = 14
    end
    Fire("UPDATE_INSTANCE_INFO"); frames.RunTimers()
    eq(BN.Current(), nil, "Normal is cleared")
    BN.SetClosed(true)
end
ClearNormal()
Load(); Enter(A); eq(BN.Current(), nil, "a reload on the same difficulty continues"); eq(BN.IsClosed(), true)
level = SECRET
Enter(A); eq(BN.Current(), nil, "so does an unreadable difficulty"); eq(db.char.bossNotes.visit.difficulty, 14)
Fire("PLAYER_DIFFICULTY_CHANGED"); frames.RunTimers(); eq(BN.Current(), nil)
level = 15
Enter(A); eq(Id(), 3001, "Heroic starts over"); eq(BN.IsClosed(), false); eq(db.char.bossNotes.visit.difficulty, 15)
Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3001)

ClearNormal()
level, uiMap, asked = 15, 502, {}
Fire("PLAYER_DIFFICULTY_CHANGED"); eq(Id(), 3001, "a change without a zone-in starts over"); eq(BN.IsClosed(), false)
frames.RunTimers(); eq(Id(), 3003, "and reads the place")
Fire("UPDATE_INSTANCE_INFO"); eq(asked[#asked], "9001/3003/15", "the lockout is read for the new difficulty")

ClearNormal()
Fire("PLAYER_DIFFICULTY_CHANGED"); eq(BN.Current(), nil, "an event before the game reports the change")
level = 15
frames.RunTimers(); eq(Id(), 3001, "is caught by the place read")
ClearNormal()
level = 15
Fire("UPDATE_INSTANCE_INFO"); eq(Id(), 3001, "or by the lockout")
ClearNormal()
Fire("ZONE_CHANGED"); instance, level = 0, 0
frames.RunTimers(); eq(db.char.bossNotes.visit.difficulty, 14, "outside the raid the difficulty is not the visit's")

Restart()
level = SECRET
Enter(A); eq(db.char.bossNotes.visit.difficulty, nil)
level = 14
frames.RunTimers(); eq(db.char.bossNotes.visit.difficulty, 14, "a difficulty readable later is taken")

Restart()
level = 14
Enter(A); Fire("ENCOUNTER_START", 3002)
level, uiMap = 15, 502
Fire("PLAYER_DIFFICULTY_CHANGED"); frames.RunTimers(); eq(Id(), 3002, "a change during a fight keeps the pulled boss")

Restart()
Enter(A); Go(502)
for label, map in pairs({ secret = SECRET, bossless = 503, ["another raid's"] = 505, unknown = 999 }) do
    Go(map); eq(Id(), 3003, label .. " map")
end
Go(nil); eq(Id(), 3003, "no map")
Go(504); eq(Id(), 3002, "a boss on several maps takes the current one")
Go(502); eq(Id(), 3003, "and takes the first one back")
Go(503)
Load(); Enter(A)
eq(Id(), 3003, "same boss after a reload, before the place is read")
frames.RunTimers(); eq(Id(), 3003, "and on a map without bosses")

Restart()
Enter(C)
eq(BN.Current().raid.name, "Raid C", "the window works in an old raid"); eq(Names(), "Raid A,Raid B,Raid C")
Enter(0, "none"); eq(BN.InRaid(), false); eq(Names(), "Raid A,Raid B", "gone after leaving")
Enter(C); BN.SetNote(3031, "  "); Enter(0, "none"); eq(Names(), "Raid A,Raid B", "a blank note keeps nothing")
BN.SetNote(3031, "late")
eq(db.global.BossNotes.raids[C], 930, "a note typed after leaving keeps its raid too"); eq(Names(), "Raid A,Raid B,Raid C")
Enter(C); eq(Names(), "Raid A,Raid B,Raid C", "listed once")
Enter(A); eq(Names(), "Raid A,Raid B,Raid C")
Enter(0, "none"); Load(); eq(Names(), "Raid A,Raid B,Raid C", "and after a reload")

BN.SetNote(3031, " "); eq(Names(), "Raid A,Raid B", "gone with its last note")
Enter(C); eq(Names(), "Raid A,Raid B,Raid C", "but not while the player is in it"); Enter(0, "none")
BN.SetNote(3031, "again"); eq(Names(), "Raid A,Raid B,Raid C")

Enter(9004, "party"); eq(BN.InRaid(), false, "a dungeon the journal knows"); eq(BN.RaidFor(9004), nil); eq(Names(), "Raid A,Raid B,Raid C")
Enter(77); eq(BN.InRaid(), false, "a raid the journal does not know")

Restart()
db.global.BossNotes = { raids = { [C] = 930, [9100] = 12345, [9101] = "x", x = 930, [9102] = 900 }, notes = { [3031] = "c", [3001] = "a" } }
eq(Names(), "Raid A,Raid B,Raid C", "damaged entries are skipped")
db.global.BossNotes = { raids = 5 }
eq(Names(), "Raid A,Raid B"); BN.SetNote(3011, "b"); eq(db.global.BossNotes.raids[B], 910)

local lookups, journalReads = 0, 0
local lookup, info = GLOBALS.C_EncounterJournal.GetInstanceForGameMap, GLOBALS.EJ_GetInstanceInfo
_G.C_EncounterJournal.GetInstanceForGameMap = function(map)
    lookups = lookups + 1
    return not empty and lookup(map) or nil
end
_G.EJ_GetInstanceInfo = function(id)
    journalReads = journalReads + 1
    return info(id)
end

for event, expected in pairs({ ZONE_CHANGED = 3001, ZONE_CHANGED_INDOORS = 3001, ZONE_CHANGED_NEW_AREA = 3001, UPDATE_INSTANCE_INFO = 3001,
    PLAYER_REGEN_ENABLED = 3001, ENCOUNTER_START = 3002 }) do
    Restart()
    empty = true
    Enter(A); eq(BN.InRaid(), false)
    Fire(event, 3002); eq(BN.InRaid(), false, event .. " while the journal is still empty")
    empty, uiMap = false, 502
    Fire(event, 3002)
    eq(Id(), expected, event .. " finds the raid"); eq(db.char.bossNotes.visit.map, A); ok(#asked >= 3, "and reads the lockout")
    if event == "ENCOUNTER_START" then
        frames.RunTimers(); eq(Id(), 3002, "the retried pull is a fight: no place read")
        Fire("ENCOUNTER_END", 3002, "Two", 16, 20, 1); eq(db.char.bossNotes.visit.killed[3002], true)
    else
        frames.RunTimers(); eq(Id(), 3003, "and the place")
    end
end

Restart()
throwing = 900
Enter(A); eq(BN.InRaid(), false)
throwing = nil
Fire("ZONE_CHANGED"); eq(Id(), 3001, "a raid the journal failed to read is tried again")

for _, hidden in ipairs({ false, true }) do
    Restart()
    empty, uiMap = true, 502
    Enter(A); Fire("ENCOUNTER_START", hidden and SECRET or 3002); eq(BN.InRaid(), false)
    empty = false
    Fire("ZONE_CHANGED"); frames.RunTimers()
    eq(Id(), hidden and 3001 or 3002, "a raid found during the fight shows the pulled boss, not the place's")
    Fire("ENCOUNTER_END", SECRET, "x", 16, 20, 1)
    eq(db.char.bossNotes.visit.killed[3002], not hidden and true or nil)
    Go(502); eq(Id(), 3003, "the fight is over")
end
for label, stop in pairs({
    ENCOUNTER_END = function() Fire("ENCOUNTER_END", 3002, "Two", 16, 20, 0) end,
    PLAYER_ENTERING_WORLD = function() Enter(A) end,
}) do
    Restart()
    empty, uiMap = true, 502
    Enter(A); Fire("ENCOUNTER_START", 3002); stop()
    empty = false
    Fire("ZONE_CHANGED"); frames.RunTimers()
    eq(Id(), 3003, label .. " ends a fight of an unknown raid")
end

Restart()
empty = true
Enter(A); Enter(0, "none")
empty = false
lookups, journalReads, selects = 0, 0, 0
Fire("ZONE_CHANGED"); eq(BN.InRaid(), false, "leaving ends the retries")
Enter(9004, "party"); Fire("ENCOUNTER_START", 3041); Fire("PLAYER_REGEN_ENABLED")
eq(lookups + journalReads + selects, 0, "no journal work outside a raid")
Enter(77)
lookups, journalReads, selects = 0, 0, 0
Fire("ZONE_CHANGED"); Fire("ENCOUNTER_START", 1); Fire("UPDATE_INSTANCE_INFO")
eq(lookups + journalReads + selects, 0, "nor for a raid the journal does not know"); eq(BN.InRaid(), false)
_G.C_EncounterJournal.GetInstanceForGameMap, _G.EJ_GetInstanceInfo = lookup, info

Restart()
Load({ RaidBosses = { { map = 249, name = "Onyxia's Lair", wings = {}, bosses = { { id = 1084, name = "Onyxia" } } } } })
eq(Names(), "Onyxia's Lair"); eq(selects, 0, "the shipped list never opens the journal")
BN.SetNote(1084, "x"); eq(db.global.BossNotes.raids, nil, "and stores no journal ids"); eq(BN.CanRun(), true)

Load(); eq(BN.CanRun(), true)
_G.EJ_GetEncounterInfoByIndex = nil
eq(BN.CanRun(), false); eq(Names(), "", "no list and no journal")
_G.EJ_GetEncounterInfoByIndex = GLOBALS.EJ_GetEncounterInfoByIndex
frames.Restore()

Reset()
local Build = setfenv(assert(loadfile(".tools/tests/bossnotes_page_fixture.lua")), getfenv(1))()
local fx = Build({ retail = true, globals = GLOBALS, state = "empty" })
local choices = fx.Choices("raid")
eq(#choices, 2); eq(choices[1].key, A); eq(choices[2].key, B)
for _, c in ipairs(fx.Choices("boss")) do eq(c.divider, nil, "no wing dividers") end
eq(fx.page.band.summary:GetText(), "0 of 5 bosses have a note")
fx.Type("Spread")
eq(fx.db.global.BossNotes.notes[3001], "Spread"); eq(fx.db.global.BossNotes.raids[A], 900)
eq(fx.page.band.summary:GetText(), "1 of 5 bosses have a note")
instance = C; fx.Enter(C); fx.Close(); fx.Open(); fx.Type("Soak"); instance = 0; fx.Enter(0)
eq(#fx.Choices("raid"), 3)
fx.Type("")
eq(fx.page.text:IsVisible(), true, "clearing an old raid's last note keeps the box"); eq(fx.page.band.boss:GetText(), "Six")
fx.Type("Soak again"); eq(fx.BN.Note(3031), "Soak again"); eq(#fx.Choices("raid"), 3)
fx.Type(""); eq(fx.page.band.raid.filterKey, C, "and its raid in the dropdown"); fx.Close(); fx.Open()
eq(#fx.Choices("raid"), 2, "the next opening drops the raid"); eq(fx.page.band.boss:GetText(), "One")
fx.Done()

for label, redraw in pairs({
    refresh = function(late) late.ns.Hub.Refresh(); late.env.RunTimers() end,
    change = function(late) late.BN.Changed() end,
}) do
    Reset()
    empty = true
    local late = Build({ retail = true, globals = GLOBALS, state = "empty" })
    eq(late.page.empty:IsShown(), true); eq(#late.Choices("raid"), 0)
    redraw(late); eq(late.page.empty:IsShown(), true, label .. ": still empty")
    empty = false
    redraw(late)
    eq(late.page.empty:IsShown(), false, label .. ": the empty text goes once there are raids")
    eq(late.page.band.boss:GetText(), "One"); eq(late.page.band.boss.filterKey, 3001)
    late.Type("Spread"); eq(late.BN.Note(3001), "Spread")
    late.Done()
end

Reset()
noBosses, instance = 910, 77
local once = Build({ retail = true, globals = GLOBALS, state = "empty" })
selects = 0
once.spec.hub.section.show(once.page)
eq(selects, 2, "one show reads an incomplete guide once: a tier and the way back")
selects = 0
once.ns.Hub.Refresh(); once.env.RunTimers(); eq(selects, 2, "so does a refresh")
selects = 0
once.Pick("boss", "Two"); eq(once.page.band.boss:GetText(), "Two"); eq(selects, 0, "and choosing a boss reads nothing")
once.Done()

local plain = Build({ retail = true, open = false, globals = { EJ_GetEncounterInfoByIndex = false } })
plain.ns.RunCommand("notes")
ok(plain.printed[1]:find("Unknown command notes", 1, true), "nothing runs without a raid source: " .. tostring(plain.printed[1]))
plain.Done()
