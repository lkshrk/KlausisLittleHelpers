-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function()
    local TT = dofile(".tools/tests/tomtom_stub.lua")
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local env = F.Install()
    local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
    local db = {
        [100] = { name = "Pouches", reputationReward = { { 576, 150 } }, objectives = { nil, nil, { { 900 } } } },
        [101] = { name = "More Pouches", reputationReward = { { 576, 100 } }, preQuestSingle = { 100 } },
        [102] = { name = "Done", reputationReward = { { 576, 75 } } },
        [103] = { name = "Wrong race", reputationReward = { { 576, 75 } } },
        [104] = { name = "Gated", reputationReward = { { 576, 75 } }, requiredMinRep = { 576, 3000 } },
        [105] = { name = "Other faction", reputationReward = { { 99999, 75 } } },
        [117] = { name = "Fixed gate", reputationReward = { { 576, 40 } } },
        [118] = { name = "Fixed repeat", reputationReward = { { 576, 40 } } },
        [119] = { name = "Burrow job", reputationReward = { { 2747, 40 } } },
        [125] = { name = "In log gate", reputationReward = { { 576, 40 } } },
        [133] = { name = "No reward in Questie" },
        [150] = { name = "Sweetpaw Jam", reputationReward = { { 576, 30 } }, preQuestSingle = { 151 } },
        [151] = { name = "Of Friend and Fur" },
        [160] = { name = "Lead-in", reputationReward = { { 576, 50 } } },
        [161] = { name = "Middle", reputationReward = { { 576, 60 } }, preQuestSingle = { 160 }, requiredLevel = 42 },
        [162] = { name = "Follow-up", reputationReward = { { 576, 70 } }, preQuestSingle = { 161 } },
        [163] = { name = "Honored task", reputationReward = { { 576, 80 } }, preQuestSingle = { 162 }, requiredMinRep = { 576, 3000 } },
    }
    local states = { [101] = 7, [102] = 1, [103] = 6, [104] = 9, [125] = 2, [160] = 1, [162] = 7, [163] = 9 }
    local h = fx.Install(db, states, env)
    h.done[102], h.done[160] = true, true
    rawset(C_Item, "GetItemInfo", function() end); rawset(C_Item, "RequestLoadItemDataByID", function() end)
    local savedGlobals = {}
    for _, k in ipairs({ "geterrorhandler", "UISpecialFrames", "hooksecurefunc" }) do savedGlobals[k] = { rawget(_G, k) } end
    local S = {}
    _G.geterrorhandler = function() return function(e) S.caught = e end end
    _G.UISpecialFrames = {}
    _G.hooksecurefunc = function() end

    addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
    ns.IS_FOREVER = true
    for _, f in ipairs({ "Palette", "Textures", "Style", "FilterButton", "SearchBox", "Menu", "Button", "IconButton", "ScrollArea", "ProgressBar", "ListRow", "GroupHeader", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton",
        "Section", "RequirementLine", "Window" }) do
        addon("Core/UI/" .. f .. ".lua")
    end
    local HF = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install()
    addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/QuestItemCounts.lua")
    for _, f in ipairs({ "Data/Factions", "Data/Currencies", "Data/QuestFixes", "Data/Hints", "Logic/Standing", "Logic/Requirements", "Logic/Chains",
        "Logic/Grouping", "Logic/PostRace", "Givers", "IndexCache", "Questie", "Professions", "ChainNames", "RewardItems", "Currencies", "Model", "State", "Map", "RewardQuest", "Vendors", "MapMarks", "RouteGivers", "UI/Style", "UI/Crest", "UI/TopFrame", "UI/FactionRow", "UI/HubFactions", "UI/SearchBox", "UI/FilterButton", "UI/PageActions", "UI/WritLink", "UI/Overview", "UI/QuestRow", "UI/StepRow", "UI/QuestList",
        "UI/ItemEntry", "UI/DetailBody", "UI/DetailMapButton", "UI/DetailPage", "UI/VendorLine", "UI/RewardsPage", "UI/FactionPage", "UI/Page", "Events", "RepFinder" }) do
        addon("Features/RepFinder/" .. f .. ".lua")
    end
    local R = ns.RepFinder
    local function Starred(id)
        for _, v in ipairs(R.Favourites()) do if v == id then return true end end
        return false
    end
    local settings, charData = {}, {}
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    local countsDB = { global = {} }
    ns.GetDB = function() return countsDB end
    local printed = {}
    ns.Print = function(msg) printed[#printed + 1] = msg end
    S.travelCalls = 0
    local sources = {}
    ns.RoutePlanner = {
        RegisterSource = function(k, s) sources[k] = s end,
        Ready = function() return true end,
        Active = function() return false end,
        TravelTimes = function(points, opts)
            S.travelCalls, S.travelOpts = S.travelCalls + 1, opts
            local out = {}
            for i in ipairs(points) do out[i] = 120 end
            return out
        end,
    }

    S.env, S.F, S.TT, S.db, S.states, S.h, S.HF, S.R = env, F, TT, db, states, h, HF, R
    S.Starred, S.printed, S.sources, S.countsDB, S.spec = Starred, printed, sources, countsDB, ns.features.RepFinder
    S.QDB = h.modules.QuestieDB
    function S.Restore()
        for k, s in pairs(savedGlobals) do _G[k] = s[1] end
        h.Restore()
    end
    return S
end
