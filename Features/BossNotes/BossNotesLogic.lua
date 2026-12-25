local _, ns = ...

local L = {}
ns.BossNotesLogic = L

L.VISIT_HOURS = 12

function L.Raid(raids, mapID)
    for _, raid in ipairs(raids) do
        if raid.map == mapID then return raid end
    end
end

function L.Boss(raids, encounterID)
    for _, raid in ipairs(raids) do
        for index, boss in ipairs(raid.bosses) do
            if boss.id == encounterID then return boss, raid, index end
        end
    end
end

function L.Lookup(raids, encounterID)
    local boss, raid, index = L.Boss(raids, encounterID)
    return boss and { raid = raid, boss = boss, index = index } or nil
end

function L.First(raids)
    for _, raid in ipairs(raids) do
        if raid.bosses[1] then return { raid = raid, boss = raid.bosses[1], index = 1 } end
    end
end

local function Find(raid, id)
    local boss, _, index = L.Boss({ raid }, id)
    return boss, index
end

local function Fresh(mapID, now, difficulty)
    return { map = mapID, at = now, killed = {}, difficulty = difficulty }
end

function L.OtherDifficulty(visit, difficulty)
    return difficulty ~= nil and type(visit.difficulty) == "number" and visit.difficulty ~= difficulty
end

function L.Visit(saved, mapID, now, difficulty)
    if type(saved) == "table" and saved.map == mapID and type(saved.killed) == "table"
        and type(saved.at) == "number" and now - saved.at <= L.VISIT_HOURS * 3600
        and not L.OtherDifficulty(saved, difficulty) then
        saved.difficulty = difficulty or (type(saved.difficulty) == "number" and saved.difficulty or nil)
        return saved
    end
    return Fresh(mapID, now, difficulty)
end

-- A lockout can be from another run: a pull of a boss it lists disproves every id it holds then.
local function Reported(visit, lock, id)
    local disproved = type(visit.disproved) == "table" and visit.disproved[id]
    return lock[id] and not disproved or false
end

function L.Dead(visit, lock, id)
    return visit.killed[id] or Reported(visit, lock, id)
end

local function IsAt(boss, place)
    return place ~= nil and (boss.area == place or boss.room == place)
end

local function Living(raid, visit, lock, match)
    for index, boss in ipairs(raid.bosses) do
        if not L.Dead(visit, lock, boss.id) and match(boss) then return boss, index end
    end
end

function L.Next(raid, visit, lock)
    local picked, at = Find(raid, visit.picked)
    if picked and (visit.manual or not Reported(visit, lock, picked.id)) then return picked, at end
    local boss, index = Living(raid, visit, lock, function(b) return IsAt(b, visit.place) end)
    if boss then return boss, index end
    local last = Find(raid, visit.last)
    if last then
        boss, index = Living(raid, visit, lock, function(b) return b.wing == last.wing end)
        if boss then return boss, index end
    end
    return Living(raid, visit, lock, function() return true end)
end

--- With `follow` off the pinned boss stays, whatever the raid does.
function L.Shown(raid, visit, lock, follow)
    if not follow then
        local boss, index = Find(raid, visit.pinned)
        if boss then return boss, index end
    end
    return L.Next(raid, visit, lock)
end

function L.Pin(raid, visit, lock)
    local boss = L.Shown(raid, visit, lock, false)
    visit.pinned = boss and boss.id or nil
end

function L.Match(raid, texts, areaName)
    for i = 1, 2 do
        for _, boss in ipairs(raid.bosses) do
            if boss.room and texts[i] == boss.room then return boss.room end
        end
    end
    for i = 1, 2 do
        for _, boss in ipairs(raid.bosses) do
            if texts[i] and boss.area and texts[i] == areaName(boss.area) then return boss.area end
        end
    end
    for i = 1, 2 do
        local area = raid.rooms and texts[i] and raid.rooms[texts[i]]
        if area then return area end
    end
end

function L.Enter(raid, visit, lock, place, now)
    if place == nil or place == visit.place then return false end
    if not Living(raid, visit, lock, function(b) return IsAt(b, place) end) then return false end
    visit.place = place
    local picked = Find(raid, visit.picked)
    if not (picked and IsAt(picked, place) and not L.Dead(visit, lock, picked.id)) then
        visit.picked, visit.manual = nil, nil
    end
    visit.at = now
    return true
end

function L.Pull(raid, visit, lock, id, now)
    if not Find(raid, id) then return false end
    if L.Dead(visit, lock, id) then
        visit.killed, visit.last, visit.locked, visit.disproved = {}, nil, nil, {}
        for key in pairs(lock) do visit.disproved[key] = true end
    end
    visit.picked, visit.manual, visit.at = id, nil, now
    return true
end

function L.Kill(raid, visit, id, now)
    if not Find(raid, id) then return false end
    visit.killed[id] = true
    visit.last, visit.picked, visit.manual, visit.at = id, nil, nil, now
    return true
end

function L.Step(raid, visit, lock, delta, now, follow)
    local _, index = L.Shown(raid, visit, lock, follow)
    index = index or (delta > 0 and 0 or 1)
    local id = raid.bosses[(index - 1 + delta) % #raid.bosses + 1].id
    visit.at, visit.stepped = now, id
    if follow then visit.picked, visit.manual = id, true else visit.pinned = id end
    return id
end

--- Whether the shown boss is there because the player went to it with the arrows.
function L.Stepped(visit, id, follow)
    return visit.stepped == id and (not follow or visit.manual == true)
end

function L.Sync(raid, visit, lock, now)
    if type(visit.disproved) == "table" then
        for id in pairs(visit.disproved) do
            if not lock[id] then visit.disproved[id] = nil end
        end
        if not next(visit.disproved) then visit.disproved = nil end
    else
        visit.disproved = nil
    end
    local reported, settled = false, false
    for _, boss in ipairs(raid.bosses) do
        if Reported(visit, lock, boss.id) then reported = true end
    end
    if reported then
        if not visit.locked then
            visit.locked, visit.at = true, now
        end
        if not visit.manual and visit.picked and Reported(visit, lock, visit.picked) then
            settled = L.Kill(raid, visit, visit.picked, now)
        end
    elseif visit.locked then
        local map, difficulty = visit.map, visit.difficulty
        for key in pairs(visit) do visit[key] = nil end
        for key, value in pairs(Fresh(map, now, difficulty)) do visit[key] = value end
    end
    return settled
end
