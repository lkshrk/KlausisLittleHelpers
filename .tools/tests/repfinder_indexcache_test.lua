local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local h, R, QDB = S.h, S.R, S.QDB
local C = R.IndexCache

local wanted = { [576] = true, [2747] = true }
local fixes = { [117] = { minRep = { 576, 3000 } }, [118] = { rep = { { 576, 40 } } }, [900] = { quest = { name = "X" } } }
local digest = C.Digest(wanted, fixes)
eq(C.Digest({ [2747] = true, [576] = true }, fixes), digest, "the digest does not depend on table order")
ok(C.Digest({ [576] = true }, fixes) ~= digest, "a faction added or removed changes it")
ok(C.Digest(wanted, { [118] = { rep = { { 576, 50 } } }, [900] = { quest = { name = "X" } } }) ~= digest, "a changed fix reward changes it")
ok(C.Digest(wanted, { [118] = { rep = { { 576, 40 } } } }) ~= digest, "a removed fix-only quest changes it")
eq(C.Digest(wanted, { [118] = { rep = { { 576, 40 } } }, [900] = { quest = { name = "X" } }, [117] = { side = "Horde" } }), digest,
    "a fix that does not decide the index leaves it")

local saved = { GetBuildInfo = rawget(_G, "GetBuildInfo"), C_AddOns = rawget(_G, "C_AddOns") }
_G.GetBuildInfo = nil
eq(C.Key(wanted, fixes), nil, "no key without the client build")
local versions = { KlausisLittleHelpers = "1.0", Questie = "11.0", QuestieDB = "2.0" }
_G.GetBuildInfo = function() return "1.60.1", "71542", "Dec 1 2026", 16001 end
_G.C_AddOns = { GetAddOnMetadata = function(name) return versions[name] end }
local key = C.Key(wanted, fixes)
ok(key:find("71542", 1, true) and key:find("11.0", 1, true) and key:find(digest, 1, true), "the key holds build, versions and digest")
versions.Questie = "11.1"
ok(C.Key(wanted, fixes) ~= key, "a Questie update changes the key")
versions.Questie = "11.0"

eq(C.Load(key, wanted), nil, "nothing saved yet")
C.Save(key, { [576] = { 100, 101 } })
local loaded = C.Load(key, wanted)
eq(#loaded[576], 2); eq(loaded[576][2], 101)
loaded[576][1] = 999
eq(C.Load(key, wanted)[576][1], 100, "a load hands out a copy")
eq(C.Load(key .. "x", wanted), nil, "another key reads nothing")
eq(C.Load(key, { [2747] = true }), nil, "a faction no longer wanted drops the save")
S.countsDB.global.RepFinder.index.factions[576] = { 100, "bad" }
eq(C.Load(key, wanted), nil, "a damaged save is ignored")
S.countsDB.global.RepFinder.index = nil

local scans = 0
local single, query = QDB.QueryQuestSingle, QDB.QueryQuest
QDB.QueryQuestSingle = single and function(id, field) if field == "reputationReward" then scans = scans + 1 end return single(id, field) end
QDB.QueryQuest = function(id, fields)
    if fields[1] == "reputationReward" and #fields == 1 then scans = scans + 1 end
    return query(id, fields)
end
S.spec.enable({})
h.Flush()
R.StartIndex(function() end, true)
h.Flush()
ok(scans > 0, "the first session walks Questie")
local first = R.index
ok(first and first[576] and #first[576] > 0, "and builds the index")
local stored = S.countsDB.global.RepFinder.index
ok(stored and stored.factions == first, "the fresh index is saved")

R.index, scans = nil, 0
local finished = false
R.StartIndex(function() finished = true end, true)
eq(R.building, true, "a saved index still finishes on the next frame")
ok(not finished)
h.Flush()
ok(finished, "its waiters run")
eq(scans, 0, "the next session reads the saved index without walking Questie")
eq(#R.index[576], #first[576]); eq(R.index[576][1], first[576][1])

versions.QuestieDB = "2.1"
R.index, scans = nil, 0
R.StartIndex(function() end, true)
h.Flush()
ok(scans > 0, "a QuestieDB update walks Questie again")
ok(S.countsDB.global.RepFinder.index.key ~= stored.key, "and saves under the new key")

_G.GetBuildInfo, _G.C_AddOns = saved.GetBuildInfo, saved.C_AddOns
S.Restore()
