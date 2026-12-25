local K = KLHSim
local DIFFICULTY = 14
local RealInstance = GetInstanceInfo

local function Enter(raid, difficulty)
    A_Admin.SetInstanceInfo(raid.name, "raid", difficulty or DIFFICULTY, 25)
    K.Stub(_G, "GetInstanceInfo", function()
        local name, kind, level, label, size, a, b = RealInstance()
        return name, kind, level, label, size, a, b, raid.map
    end)
    A_Admin.FireEvent("PLAYER_ENTERING_WORLD", false, false)
    K.Pump(1.5)
end

local function Leave()
    A_Admin.SetInInstance(false)
    K.Stub(_G, "GetInstanceInfo", function() return "World", "none", 0, "", 0, 0, false, 0 end)
    A_Admin.FireEvent("PLAYER_ENTERING_WORLD", false, false)
    K.Pump(1.5)
end

local function Pull(boss) A_Admin.FireEvent("ENCOUNTER_START", boss.id, boss.name, DIFFICULTY, 25) K.Pump(0.2) end
local function EndPull(boss, won)
    A_Admin.FireEvent("ENCOUNTER_END", boss.id, boss.name, DIFFICULTY, 25, won and 1 or 0)
    K.Pump(1.5)
end

local function Fresh()
    local BN = KLH.BossNotes
    K.EnableBossNotes(false)
    A_Admin.SetCompletedEncounters({})
    KLH.CharData("bossNotes").visit = nil
    K.EnableBossNotes(true)
    local raid = BN.Raids()[1]
    K.True(raid and #raid.bosses >= 3, "no raid to test with")
    for i, boss in ipairs(raid.bosses) do BN.SetNote(boss.id, "note " .. i) end
    return BN, raid, raid.bosses
end

local function Shown(BN, boss, what)
    local now = BN.Current()
    K.Equal(boss.name, now and now.boss.name, what)
end

local function Raid(name, fn)
    K.Test("raid: " .. name, function()
        K.Later(Leave)
        fn(Fresh())
    end)
end

Raid("the window opens on the first boss and closes outside", function(BN, raid, bosses)
    Enter(raid)
    Shown(BN, bosses[1], "after entering")
    K.True(KLHBossNotesWindow:IsShown(), "the window did not open in the raid")
    Leave()
    K.True(not KLHBossNotesWindow:IsShown(), "the window stays outside the raid")
end)

Raid("a wipe keeps the pulled boss and a kill moves on", function(BN, raid, bosses)
    Enter(raid)
    Pull(bosses[2])
    Shown(BN, bosses[2], "during the pull")
    EndPull(bosses[2], false)
    Shown(BN, bosses[2], "after a wipe")
    Pull(bosses[2])
    EndPull(bosses[2], true)
    local now = BN.Current()
    K.True(now and now.boss.id ~= bosses[2].id, "the killed boss is still shown")
end)

Raid("bosses of the lockout are skipped", function(BN, raid, bosses)
    A_Admin.SetCompletedEncounters({ { mapID = raid.map, difficultyID = DIFFICULTY, completedEncounterIDs = { bosses[1].id } } })
    Enter(raid)
    local now = BN.Current()
    K.True(now and now.boss.id ~= bosses[1].id, "the boss killed earlier this week is shown")
end)

Raid("a wipe on a boss of an old lockout keeps it", function(BN, raid, bosses)
    A_Admin.SetCompletedEncounters({ { mapID = raid.map, difficultyID = DIFFICULTY, completedEncounterIDs = { bosses[1].id } } })
    Enter(raid)
    Pull(bosses[1])
    EndPull(bosses[1], false)
    Shown(BN, bosses[1], "after a wipe on it")
end)

Raid("walking to another boss shows its note", function(BN, raid, bosses)
    local target
    if KLH.IS_FOREVER then
        K.Stub(C_Map, "GetAreaInfo", function(id) return id and "Area " .. id end)
        for _, boss in ipairs(bosses) do
            if boss.area and boss.area ~= bosses[1].area then target = boss break end
        end
        K.True(target, "no boss with an area of its own")
    else
        target = bosses[2]
        K.Stub(C_Map, "GetBestMapForUnit", function() return 990001 end)
        K.Stub(C_EncounterJournal, "GetEncountersOnMap", function(map)
            return map == 990001 and { { encounterID = target.journal, mapX = 0.5, mapY = 0.5 } } or {}
        end)
    end
    Enter(raid)
    if KLH.IS_FOREVER then
        A_Admin.SetSubZone(C_Map.GetAreaInfo(target.area))
        K.Pump(1.5)
    end
    Shown(BN, target, "in its area")
    A_Admin.SetSubZone("")
end)

Raid("the arrows step and closing lasts until asked back", function(BN, raid, bosses)
    Enter(raid)
    BN.Step(1)
    Shown(BN, bosses[2], "after one step")
    BN.Step(-1)
    Shown(BN, bosses[1], "after stepping back")
    BN.SetClosed(true)
    Pull(bosses[1])
    EndPull(bosses[1], true)
    K.True(not KLHBossNotesWindow:IsShown(), "the closed window came back by itself")
    KLH.RunCommand("notes show")
    K.Pump(0.2)
    K.True(KLHBossNotesWindow:IsShown(), "/klh notes show did not bring it back")
end)

Raid("the fight setting hides the window only during a fight", function(_, raid, bosses)
    local settings = KLH.GetSettings("BossNotes")
    local before = settings.fight
    K.Later(function() settings.fight = before end)
    settings.fight = "hide"
    Enter(raid)
    Pull(bosses[1])
    local during = KLHBossNotesWindow:IsShown()
    EndPull(bosses[1], false)
    local after = KLHBossNotesWindow:IsShown()
    K.True(not during, "the window shows during the fight")
    K.True(after, "the window is missing after the fight")
end)

Raid("the visit survives leaving and coming back", function(BN, raid, bosses)
    Enter(raid)
    Pull(bosses[1])
    EndPull(bosses[1], true)
    local next = BN.Current().boss
    Leave()
    Enter(raid)
    Shown(BN, next, "after coming back")
end)

Raid("switching off and on in the raid keeps the visit", function(BN, raid, bosses)
    Enter(raid)
    Pull(bosses[1])
    EndPull(bosses[1], true)
    local next = BN.Current().boss
    K.EnableBossNotes(false)
    K.EnableBossNotes(true)
    A_Admin.FireEvent("PLAYER_ENTERING_WORLD", false, true)
    K.Pump(1.5)
    Shown(BN, next, "after switching back on")
end)

Raid("another difficulty starts over", function(BN, raid, bosses)
    Enter(raid)
    Pull(bosses[1])
    EndPull(bosses[1], true)
    Enter(raid, 15)
    Shown(BN, bosses[1], "on the other difficulty")
end)

Raid("combat locks moving", function(_, raid)
    Enter(raid)
    local window = KLHBossNotesWindow
    K.True(window.titleBar:IsMouseEnabled(), "the window cannot be moved out of combat")
    K.Later(function() A_Admin.SetInCombat(false) end)
    A_Admin.SetInCombat(true)
    K.Pump(0.2)
    local locked = not window.titleBar:IsMouseEnabled()
    A_Admin.SetInCombat(false)
    K.Pump(0.2)
    K.True(locked, "the window takes clicks in combat")
    K.True(window.titleBar:IsMouseEnabled(), "the window stays locked after combat")
end)
