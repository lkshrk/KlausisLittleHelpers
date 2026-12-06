local eventFrame
local oldFrame = _G.CreateFrame
_G.CreateFrame = function()
    eventFrame = { registered = {} }
    function eventFrame:RegisterEvent(event) self.registered[event] = true end
    function eventFrame:SetScript(_, fn) self.onEvent = fn end
    return eventFrame
end
local loaded = {}
ns.AddonLoaded = function(name) return loaded[name] == true end
local deferred = {}
ns.UI = { Defer = function(key, fn) deferred[#deferred + 1] = { key = key, fn = fn } end }
ns.RepFinder = {}
local R = ns.RepFinder
addon("Features/RepFinder/ChainNames.lua")

local questChain, chainNames, lookups, nameLookups = {}, {}, 0, 0
local player = { name = "Player" }
local recursive = setmetatable({}, { __index = function(t, k) return t[k] end })
local function Install()
    loaded.BtWQuests = true
    _G.BtWQuestsCharacters = { GetPlayer = function() return player end }
    _G.BtWQuestsDatabase = {
        GetQuestItem = function(_, id, character)
            lookups = lookups + 1
            assert(character == player, "asks for the player's character")
            if questChain[id] == "recursive" then return recursive end
            local chain = questChain[id]
            return chain and { item = { type = "chain", id = chain } } or nil
        end,
        GetChainName = function(_, id) nameLookups = nameLookups + 1; return chainNames[id] end,
    }
end
local function Uninstall()
    loaded.BtWQuests = nil
    _G.BtWQuestsDatabase, _G.BtWQuestsCharacters = nil, nil
end

local function Entry(key, repId, ids, also)
    local chain, extra = {}, {}
    for i, id in ipairs(ids) do chain[i] = { id = id, name = "Quest " .. id } end
    for i, id in ipairs(also or {}) do extra[i] = { id = id, name = "Quest " .. id } end
    return { id = repId, entry = { key = key, head = ids[1], chain = chain, also = extra } }
end

local a = Entry(1, 1, { 1, 2, 3 })
R.NameChains({ a })
eq(a.chainName, nil, "no name without BtWQuests")

Install()
questChain = { [1] = 900, [2] = 900, [3] = 900 }
chainNames = { [900] = "Plea To The Alliance", [901] = "Other Chain" }
R.NameChains({ a })
eq(a.chainName, "Plea To The Alliance", "the BtWQuests chain name")

local single = { id = 7, entry = { key = 7, head = 7, chain = {}, also = {} } }
questChain[7] = 900
R.NameChains({ single })
eq(single.chainName, nil, "a single quest gets no chain name")
local one = Entry(8, 8, { 8 })
R.NameChains({ one })
eq(one.chainName, nil, "a one-step chain gets no chain name")

questChain[11], questChain[12], questChain[13], questChain[14], questChain[15] = 901, 900, 900, 901, 900
local vote = Entry(11, 11, { 11, 12, 13, 14, 15 })
R.NameChains({ vote })
eq(vote.chainName, "Plea To The Alliance", "the chain most steps map to")
questChain[21], questChain[22], questChain[23], questChain[24] = 900, 901, 901, 900
local tie = Entry(21, 22, { 21, 22, 23, 24 })
R.NameChains({ tie })
eq(tie.chainName, "Other Chain", "a tie goes to the representative's chain")
questChain[32] = 900
local partial = Entry(31, 31, { 31, 32 })
R.NameChains({ partial })
eq(partial.chainName, "Plea To The Alliance", "steps BtWQuests lacks do not vote")
questChain[91], questChain[92], questChain[93], questChain[94] = 900, 901, 901, 901
local branched = Entry(91, 91, { 91, 92 }, { 93, 94 })
R.NameChains({ branched })
eq(branched.chainName, "Other Chain", "steps on other branches vote too")

local before, namesBefore = lookups, nameLookups
R.NameChains({ a })
eq(lookups, before, "quest to chain lookups are cached per quest")
eq(nameLookups, namesBefore, "names are cached per chain")
chainNames[900] = "Renamed"
R.NameChains({ a })
eq(a.chainName, "Plea To The Alliance", "the cached name is kept")

questChain[4], questChain[5] = 901, 901
local moved = Entry(1, 4, { 3, 4, 5 })
R.NameChains({ moved })
eq(moved.chainName, "Other Chain", "the vote reruns when the entry's steps change under the same key")
local forkA, forkB = Entry(1, 2, { 1, 2, 3 }), Entry(1, 4, { 1, 4, 5 })
R.NameChains({ forkA, forkB })
eq(forkA.chainName, "Plea To The Alliance", "first entry sharing a head")
eq(forkB.chainName, "Other Chain", "second entry sharing a head")

ok(eventFrame == nil, "nothing registers before the watch starts")
R.WatchChainNames()
ok(eventFrame.registered.ADDON_LOADED, "watches addon loads")
eventFrame.onEvent(eventFrame, "ADDON_LOADED", "SomeOtherAddon")
R.NameChains({ a })
eq(a.chainName, "Plea To The Alliance", "other addons keep the cache")
eventFrame.onEvent(eventFrame, "ADDON_LOADED", "BtWQuestsClassic")
R.NameChains({ a })
eq(a.chainName, "Renamed", "BtWQuests data loading clears the cache")
eq(#deferred, 0, "a closed window is not redrawn")

local renders, shown = 0, true
R.Render = function() renders = renders + 1 end
R.window = { IsShown = function() return shown end }
eventFrame.onEvent(eventFrame, "ADDON_LOADED", "BtWQuestsClassic")
eq(#deferred, 1, "an open window queues a redraw")
eq(deferred[1].key, "KLH_RepFinderRefresh", "shares the refresh key, so one redraw runs")
deferred[1].fn()
eq(renders, 1, "an open window redraws with the new names")
eventFrame.onEvent(eventFrame, "ADDON_LOADED", "BtWQuestsClassic")
shown = false
deferred[2].fn()
eq(renders, 1, "a window closed before the deferred redraw runs is not redrawn")
R.window = nil

questChain[41], questChain[42] = 900, 900
local fresh = Entry(41, 41, { 41, 42 })
_G.BtWQuestsDatabase.GetQuestItem = function() error("broken") end
local good = pcall(R.NameChains, { fresh })
ok(good, "a throwing GetQuestItem raises no error")
eq(fresh.chainName, nil, "a throwing GetQuestItem gives no name")
Install()
R.NameChains({ fresh })
eq(fresh.chainName, "Renamed", "a throw is not cached")

questChain[45], questChain[46] = "recursive", 900
local odd = Entry(45, 45, { 45, 46 })
good = pcall(R.NameChains, { odd })
ok(good, "a result whose metatable recurses raises no error")
eq(odd.chainName, "Renamed", "a result without an item does not vote")
local oddLookups = lookups
R.NameChains({ odd })
eq(lookups, oddLookups, "a result without an item is cached as no chain")

local throwing = Entry(51, 51, { 51, 52 })
questChain[51], questChain[52] = 902, 902
_G.BtWQuestsDatabase.GetChainName = function() error("broken") end
good = pcall(R.NameChains, { throwing })
ok(good, "a throwing GetChainName raises no error")
eq(throwing.chainName, nil, "a throwing GetChainName gives no name")
Install()
chainNames[902] = "Third Chain"
R.NameChains({ throwing })
eq(throwing.chainName, "Third Chain", "a throwing GetChainName is not cached")

local nochar = Entry(61, 61, { 61, 62 })
questChain[61], questChain[62] = 903, 903
chainNames[903] = "Fourth Chain"
_G.BtWQuestsCharacters.GetPlayer = function() error("broken") end
good = pcall(R.NameChains, { nochar })
ok(good and nochar.chainName == nil, "a throwing GetPlayer gives no name")
_G.BtWQuestsCharacters.GetPlayer = function() return nil end
R.NameChains({ nochar })
eq(nochar.chainName, nil, "no player character gives no name")
Install()
R.NameChains({ nochar })
eq(nochar.chainName, "Fourth Chain", "nothing is cached while the player is missing")

chainNames[904] = ""
local blank = Entry(71, 71, { 71, 72 })
questChain[71], questChain[72] = 904, 904
R.NameChains({ blank })
eq(blank.chainName, nil, "an empty name is no name")

Uninstall()
loaded.BtWQuests = true
local absent = Entry(81, 81, { 81, 82 })
good = pcall(R.NameChains, { absent })
ok(good and absent.chainName == nil, "loaded flag without the database gives no name")
loaded.BtWQuests = nil
_G.BtWQuestsDatabase = { GetQuestItem = function() error("must not be called") end }
good = pcall(R.NameChains, { absent })
ok(good and absent.chainName == nil, "a database global without BtWQuests loaded is ignored")

a.chainName = "Stale"
_G.BtWQuestsDatabase = nil
R.NameChains({ a })
eq(a.chainName, nil, "a reused record drops an old name")

_G.CreateFrame = oldFrame
_G.BtWQuestsDatabase, _G.BtWQuestsCharacters = nil, nil
