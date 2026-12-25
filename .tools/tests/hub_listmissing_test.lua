local names = { "LibStub", "CreateFrame", "geterrorhandler", "C_AddOns", "C_Timer" }
local saved = {}
for _, k in ipairs(names) do saved[k] = rawget(_G, k) end
local handler
local fakeDB = { char = {}, global = {}, profile = { features = {} } }
_G.LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return fakeDB end } end end
_G.CreateFrame = function()
    return { RegisterEvent = function() end, UnregisterEvent = function() end, SetScript = function(_, _, fn) handler = fn end }
end
local errors = {}
_G.geterrorhandler = function() return function(e) errors[#errors + 1] = tostring(e) end end
local loaded = { Here = true }
_G.C_AddOns = { IsAddOnLoaded = function(n) return loaded[n] == true end }

local good, problem = pcall(function()
    ns = { Data = {} }
    addon("Core/Core.lua")
    addon("Core/Hub/Contract.lua"); addon("Core/Hub/Hub.lua")
    ns.IS_FOREVER = true
    local ran, counted = {}, {}
    local function Feature(key, opts)
        ns.FEATURE_CLIENTS[key] = opts.client or "forever"
        ns.RegisterFeature({ key = key, alwaysOn = opts.alwaysOn ~= false, requires = opts.requires,
            enable = function() ran[key] = true; if opts.fail then error("boom") end end,
            hub = { section = { id = key:lower(), group = "quests", order = 1, title = key, listMissing = opts.list,
                build = function() end, show = function() end,
                count = function() counted[key] = true; return "7" end } } })
    end
    Feature("Missing", { requires = { "Gone" }, list = true })
    Feature("Unlisted", { requires = { "Gone" } })
    Feature("Failed", { requires = { "Here" }, list = true, fail = true })
    Feature("Chosen", { requires = { "Gone" }, list = true, alwaysOn = false })
    Feature("Elsewhere", { requires = { "Gone" }, list = true, client = "retail" })
    Feature("Present", { requires = { "Here" }, list = true })
    handler({ UnregisterEvent = function() end }, "PLAYER_LOGIN")

    local H = ns.Hub
    eq(ran.Missing, nil, "a missing required addon keeps enable from running")
    ok(not ns.IsRunning("Missing"))
    ok(H.HasSection("missing"), "listed: the only reason it is off is a missing required addon")
    eq(H.CountOf("missing"), nil, "but it gives no rail count"); eq(counted.Missing, nil, "its count is never asked")
    ok(not H.HasSection("unlisted"), "without listMissing a missing addon hides the section")
    ok(ran.Failed and ns.EnableFailed("Failed"))
    ok(not H.HasSection("failed"), "a failed enable hides it, listMissing or not")
    ok(not H.HasSection("chosen"), "off by the user's choice: not listed")
    ok(not H.HasSection("elsewhere"), "the other client's feature: not listed")
    ok(H.HasSection("present"), "a running owner is listed"); eq(H.CountOf("present"), "7")
    local ids = {}
    for _, s in ipairs(H.Sections()) do ids[#ids + 1] = s.id end
    eq(table.concat(ids, ","), "missing,present")
    loaded.Gone = true
    ok(not H.HasSection("missing"), "listed only while the addon is missing; enable runs on the next login")
    loaded.Gone = nil
    eq(#errors, 1, "only the seeded failing enable reported")
end)

for _, k in ipairs(names) do _G[k] = saved[k] end
ok(good, problem)
