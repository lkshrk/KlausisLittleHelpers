addon("Core/Core.lua")
addon("Features/BossNotes/Data/Bosses.lua")
addon("Features/BossNotes/BossNotesLogic.lua")
local L = ns.BossNotesLogic
local raids = ns.Data.RaidBosses
local hyjal, barrow, onyxia = L.Raid(raids, 2981), L.Raid(raids, 3052), L.Raid(raids, 249)
eq(L.Raid(raids, 1), nil)

eq(#hyjal.bosses, 13); eq(#barrow.bosses, 9); eq(#onyxia.bosses, 1)
local seen = {}
for _, raid in ipairs(raids) do
    local wings, done, current = {}, {}, nil
    for _, wing in ipairs(raid.wings) do wings[wing[1]] = true end
    for _, boss in ipairs(raid.bosses) do
        ok(not seen[boss.id], "duplicate id " .. boss.id)
        seen[boss.id] = true
        ok(wings[boss.wing], boss.name .. ": unknown wing")
        if boss.wing ~= current then
            ok(not done[boss.wing], boss.name .. ": wing split in two")
            done[boss.wing], current = true, boss.wing
        end
    end
end

local boss, raid, index = L.Boss(raids, 3486)
eq(boss.name, "Elder Tangleclaw"); eq(raid, barrow); eq(index, 3)
eq(L.Boss(raids, 999), nil)

local v
local function Now(visit, lock, r)
    local b = L.Next(r or hyjal, visit, lock)
    return b and b.id
end

v = L.Visit(nil, 2981, 0)
eq(Now(v, {}), 3337)
L.Kill(hyjal, v, 3337, 1); eq(Now(v, {}), 3344, "first wing of the list after Bandalar")
L.Enter(hyjal, v, {}, 16805, 2); eq(Now(v, {}), 3338, "the wing the raid entered")
L.Kill(hyjal, v, 3338, 3); eq(Now(v, {}), 3345)
L.Kill(hyjal, v, 3345, 4); L.Kill(hyjal, v, 3346, 5); eq(Now(v, {}), 3344, "wing done: first living boss, not the Council")
for _, id in ipairs({ 3344, 3339, 3340, 3341, 3342, 3343 }) do L.Kill(hyjal, v, id, 6) end
eq(Now(v, {}), 3347, "all wings cleared")
for _, id in ipairs({ 3347, 3348, 3349 }) do L.Kill(hyjal, v, id, 7) end
eq(Now(v, {}), nil)

v = L.Visit(nil, 2981, 0)
eq(L.Pull(hyjal, v, {}, 3339, 6), true); eq(Now(v, {}), 3339); eq(v.at, 6)
eq(L.Enter(hyjal, v, {}, 16590, 7), true); eq(Now(v, {}), 3339, "its own area keeps the pulled boss")
eq(v.picked, 3339); eq(v.place, 16590); eq(v.at, 7)
eq(L.Enter(hyjal, v, {}, 16590, 8), false, "same place")
eq(L.Enter(hyjal, v, {}, nil, 8), false)
for _, id in ipairs({ 3338, 3345, 3346 }) do v.killed[id] = true end
eq(L.Enter(hyjal, v, {}, 16805, 8), false, "an area without a living boss")
eq(v.place, 16590); eq(v.at, 7)
eq(L.Enter(hyjal, v, {}, 16587, 9), true); eq(Now(v, {}), 3341)
eq(v.picked, nil, "another area drops the pick")
v = L.Visit(nil, 2981, 0)
eq(L.Enter(hyjal, v, { [3338] = true, [3345] = true, [3346] = true }, 16805, 1), false, "dead by the lockout")

local names = { [16805] = "The Undergrove", [17181] = "Vor'danar Prison" }
local function Area(id) return names[id] end
local function None() end
eq(L.Match(hyjal, { "The Undergrove" }, Area), 16805)
eq(L.Match(hyjal, { nil, "Burial Chamber" }, None), 16805)
eq(L.Match(barrow, { "Vor'danar Prison", "Prison of Desire" }, Area), "Prison of Desire")
eq(L.Match(barrow, { "Vor'danar Prison" }, Area), 17181)
eq(L.Match(hyjal, { "Elsewhere" }, None), nil); eq(L.Match(hyjal, {}, None), nil)

v = L.Visit(nil, 3052, 0)
L.Enter(barrow, v, {}, "Enfeeblement Chamber", 1); eq(Now(v, {}, barrow), 3487, "a room picks its boss")
L.Enter(barrow, v, {}, 17179, 2); eq(Now(v, {}, barrow), 3491, "shared area: list order")
L.Kill(barrow, v, 3491, 3); eq(Now(v, {}, barrow), 3484)

v = L.Visit(nil, 2981, 0)
L.Step(hyjal, v, {}, -1, 1, true); eq(Now(v, {}), 3349); eq(v.manual, true); eq(v.at, 1)
L.Step(hyjal, v, {}, 1, 2, true); eq(Now(v, {}), 3337, "wraps forward")
L.Kill(hyjal, v, 3344, 3)
L.Step(hyjal, v, {}, -1, 4, true); eq(Now(v, {}), 3344, "an arrow shows a dead boss")
eq(Now(v, { [3344] = true }), 3344, "also when the lockout says dead")
L.Enter(hyjal, v, {}, 16590, 5); eq(v.picked, nil, "its own area drops an arrow pick on a dead boss"); eq(Now(v, {}), 3339)
v = L.Visit(nil, 2981, 0)
L.Step(hyjal, v, {}, 1, 1, true); L.Step(hyjal, v, {}, 1, 2, true)
L.Enter(hyjal, v, {}, 16590, 5); eq(v.manual, true, "and keeps one on a living boss"); eq(Now(v, {}), 3339)
L.Pull(hyjal, v, {}, 3340, 6); eq(Now(v, {}), 3340); eq(v.manual, nil)

v = L.Visit(nil, 2981, 0)
for _, b in ipairs(hyjal.bosses) do v.killed[b.id] = true end
L.Step(hyjal, v, {}, 1, 1, true); eq(Now(v, {}), 3337, "arrow forward with none left")
v.picked, v.manual = nil, nil
L.Step(hyjal, v, {}, -1, 2, true); eq(Now(v, {}), 3349, "arrow back with none left")

v = L.Visit(nil, 2981, 0)
eq(Now(v, { [3337] = true }), 3344, "dead by the lockout")
v.picked = 3344
eq(Now(v, { [3344] = true }), 3337, "a pick the lockout reports dead is passed over")
eq(L.Sync(hyjal, v, { [3344] = true }, 5), true, "a settled kill is reported")
eq(v.killed[3344], true); eq(v.last, 3344); eq(v.picked, nil); eq(v.locked, true); eq(v.at, 5)
eq(L.Sync(hyjal, v, { [3344] = true }, 9), false); eq(v.at, 5, "nothing changed")

v = L.Visit(nil, 2981, 0)
L.Kill(hyjal, v, 3337, 1)
L.Sync(hyjal, v, {}, 2)
eq(v.killed[3337], true, "an empty lockout clears nothing before it reported a kill"); eq(v.at, 1)
L.Enter(hyjal, v, {}, 16805, 3); v.closed = true
L.Sync(hyjal, v, { [3337] = true }, 4); eq(v.locked, true); eq(v.at, 4)
local same = v
v.difficulty = 14
v.picked = 3340
L.Sync(hyjal, v, {}, 5)
eq(v, same); eq(v.map, 2981); eq(v.difficulty, 14, "a reset keeps the difficulty"); eq(v.at, 5); eq(next(v.killed), nil)
eq(v.picked, nil); eq(v.last, nil); eq(v.place, nil); eq(v.closed, nil); eq(v.locked, nil)

v = L.Visit(nil, 2981, 0)
L.Kill(hyjal, v, 3337, 1); L.Kill(hyjal, v, 3338, 2)
L.Pull(hyjal, v, {}, 3337, 3)
eq(next(v.killed), nil, "a pulled dead boss means a reset"); eq(v.last, nil); eq(Now(v, {}), 3337)

v = L.Visit(nil, 2981, 0)
L.Sync(hyjal, v, { [3337] = true }, 1)
v.killed[3337] = true
L.Pull(hyjal, v, {}, 3337, 2)
eq(v.locked, nil)
L.Sync(hyjal, v, {}, 3)
eq(v.picked, 3337, "an empty lockout after the reset pull keeps the pulled boss")

v = L.Visit(nil, 2981, 0)
L.Kill(hyjal, v, 3337, 1)
local lock = { [3337] = true, [3340] = true }
L.Sync(hyjal, v, lock, 2)
L.Pull(hyjal, v, lock, 3340, 3)
eq(next(v.killed), nil, "a pull the lockout calls dead means a reset"); eq(v.last, nil); eq(v.locked, nil)
eq(Now(v, {}), 3340)

v = L.Visit(nil, 2981, 0)
local other = { [3337] = true, [3344] = true, [3339] = true }
eq(Now(v, other), 3340)
L.Pull(hyjal, v, other, 3340, 1)
eq(L.Dead(v, other, 3337), true, "pulling a living boss proves nothing about the dead ones"); eq(v.disproved, nil)
L.Pull(hyjal, v, other, 3337, 2)
eq(L.Dead(v, other, 3337), false); eq(L.Dead(v, other, 3344), false, "the whole lockout is disproved")
for at = 3, 4 do
    eq(L.Sync(hyjal, v, other, at), false); eq(Now(v, other), 3337, "the same lockout again keeps the pulled boss"); eq(v.locked, nil)
end
L.Kill(hyjal, v, 3337, 5); eq(Now(v, other), 3344, "a real kill counts, the others are alive")
L.Sync(hyjal, v, { [3337] = true, [3344] = true, [3339] = true, [3340] = true }, 6)
eq(L.Dead(v, { [3340] = true }, 3340), true, "a new id in the lockout counts"); eq(v.locked, true)

v = L.Visit(nil, 2981, 0)
L.Pull(hyjal, v, other, 3337, 1); L.Kill(hyjal, v, 3337, 2)
L.Sync(hyjal, v, other, 3); L.Sync(hyjal, v, {}, 4)
eq(v.killed[3337], true, "a disproved lockout that turns empty is no reset"); eq(v.disproved, nil)
L.Sync(hyjal, v, { [3344] = true }, 5); eq(Now(v, { [3344] = true }), 3339, "an id it dropped counts when it returns")
L.Sync(hyjal, v, {}, 6); eq(next(v.killed), nil, "and a real reset is seen again")

v = L.Visit(nil, 2981, 0)
v.disproved = "x"
eq(L.Dead(v, other, 3337), true, "a damaged list disproves nothing"); eq(Now(v, other), 3340)
L.Sync(hyjal, v, other, 1); eq(v.disproved, nil)

v = L.Visit(nil, 2981, 100)
local hours = 12 * 3600
eq(L.VISIT_HOURS, 12)
eq(L.Visit(v, 2981, 100 + hours), v)
ok(L.Visit(v, 2981, 101 + hours) ~= v, "too old")
ok(L.Visit(v, 3052, 100) ~= v, "another map")
eq(L.Visit(v, 2981, 100, 14), v, "a visit without a difficulty takes the current one"); eq(v.difficulty, 14)
eq(L.Visit(v, 2981, 100, 14), v)
eq(L.Visit(v, 2981, 100, nil), v, "an unreadable difficulty keeps the visit"); eq(v.difficulty, 14)
v.killed[3337] = true
local heroic = L.Visit(v, 2981, 101, 15)
ok(heroic ~= v, "another difficulty"); eq(heroic.difficulty, 15); eq(heroic.at, 101); eq(next(heroic.killed), nil)
v.difficulty = "x"
eq(L.Visit(v, 2981, 100, nil), v); eq(v.difficulty, nil, "a damaged difficulty is dropped")
for _, saved in ipairs({ "x", { map = 2981 }, { map = 2981, killed = {}, at = "0" }, { map = 2981, killed = 1, at = 100 } }) do
    local fresh = L.Visit(saved, 2981, 100)
    ok(fresh ~= saved, "damaged visit"); eq(fresh.map, 2981); eq(fresh.at, 100); eq(next(fresh.killed), nil)
end

v = L.Visit(nil, 2981, 0)
L.Kill(hyjal, v, 3337, 1); v.picked = 3340
eq(L.Pull(hyjal, v, {}, 999, 2), false); eq(L.Kill(hyjal, v, 999, 2), false); eq(L.Kill(hyjal, v, 3491, 2), false)
eq(v.at, 1); eq(v.picked, 3340); eq(v.last, 3337); eq(v.killed[999], nil); eq(v.killed[3491], nil)

do
    local pin = L.Visit(nil, 2981, 0)
    L.Pin(hyjal, pin, {}); eq(pin.pinned, 3337); L.Pull(hyjal, pin, {}, 3345, 1)
    eq(L.Shown(hyjal, pin, {}, false).id, 3337, "a pinned boss stays"); eq(L.Shown(hyjal, pin, {}, true).id, 3345, "following ignores the pin")
    eq(L.Step(hyjal, pin, {}, 1, 2, false), 3344); eq(pin.pinned, 3344); eq(pin.picked, 3345, "the pick is not touched")
    pin.pinned = 1; eq(L.Shown(hyjal, pin, {}, false).id, 3345, "an unknown pin is ignored")
end
