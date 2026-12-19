addon("Core/Hub/Contract.lua")
local C = ns.HubContract

eq(#C.GROUPS, 4)
for i, want in ipairs({ { "go", "Go" }, { "track", "Track" }, { "tools", "Tools" } }) do
    eq(C.GROUPS[i].id, want[1]); eq(C.GROUPS[i].label, want[2])
end
eq(C.GROUPS[4].id, "settings"); eq(C.GROUPS[4].hidden, nil); eq(C.GROUPS[4].label, nil)

local function Good()
    return {
        section = {
            id = "reputation", group = "track", order = 10, title = "Reputation",
            build = function() end, show = function() end, count = function() end,
            onEscape = function() end, refresh = function() end,
        },
        today = function() end,
        helper = { state = function() end, running = function() end, toggle = function() end, open = function() end },
        running = function() end,
    }
end

eq(C.Validate(nil), true)
eq(C.Validate({}), true)
eq(C.Validate(Good()), true)
local noHelper = Good(); noHelper.helper = false
eq(C.Validate(noHelper), true)
local stateOnly = Good(); stateOnly.helper = { state = function() end }
eq(C.Validate(stateOnly), true)

local function Bad(label, mutate, path)
    local hub = Good()
    hub = mutate(hub) or hub
    local good, err = C.Validate(hub)
    eq(good, false, label)
    ok(type(err) == "string" and err:sub(1, #path + 1) == path .. " ", label .. " blames " .. path .. ": " .. tostring(err))
end

local good, err = C.Validate("x")
eq(good, false); ok(tostring(err):find("^hub "))
Bad("section type", function(h) h.section = "x" end, "hub.section")
Bad("id missing", function(h) h.section.id = nil end, "hub.section.id")
Bad("id empty", function(h) h.section.id = "" end, "hub.section.id")
Bad("id number", function(h) h.section.id = 5 end, "hub.section.id")
Bad("group", function(h) h.section.group = "misc" end, "hub.section.group")
Bad("group missing", function(h) h.section.group = nil end, "hub.section.group")
Bad("order", function(h) h.section.order = "10" end, "hub.section.order")
Bad("order nan", function(h) h.section.order = 0 / 0 end, "hub.section.order")
Bad("order missing", function(h) h.section.order = nil end, "hub.section.order")
Bad("title nil", function(h) h.section.title = nil end, "hub.section.title")
Bad("title empty", function(h) h.section.title = "" end, "hub.section.title")
Bad("title number", function(h) h.section.title = 3 end, "hub.section.title")
Bad("build nil", function(h) h.section.build = nil end, "hub.section.build")
Bad("build type", function(h) h.section.build = "x" end, "hub.section.build")
Bad("show nil", function(h) h.section.show = nil end, "hub.section.show")
Bad("show type", function(h) h.section.show = {} end, "hub.section.show")
Bad("count", function(h) h.section.count = "x" end, "hub.section.count")
Bad("onEscape", function(h) h.section.onEscape = true end, "hub.section.onEscape")
Bad("refresh", function(h) h.section.refresh = "x" end, "hub.section.refresh")
Bad("today", function(h) h.today = {} end, "hub.today")
Bad("helper true", function(h) h.helper = true end, "hub.helper")
Bad("helper string", function(h) h.helper = "x" end, "hub.helper")
Bad("helper.state", function(h) h.helper.state = "x" end, "hub.helper.state")
Bad("helper.running type", function(h) h.helper.running = "x" end, "hub.helper.running")
Bad("helper.toggle type", function(h) h.helper.toggle = true end, "hub.helper.toggle")
Bad("helper.open type", function(h) h.helper.open = 1 end, "hub.helper.open")
Bad("running without toggle", function(h) h.helper = { running = function() end } end, "hub.helper.toggle is required when hub.helper.running")
Bad("toggle without running", function(h) h.helper = { toggle = function() end } end, "hub.helper.running is required when hub.helper.toggle")
Bad("running", function(h) h.running = "x" end, "hub.running")
Bad("hub.sectoin", function(h) h.sectoin = {} end, "hub.sectoin")
Bad("section.icon", function(h) h.section.icon = 4 end, "hub.section.icon")
Bad("progress", function(h) h.progress = 1 end, "hub.progress")
Bad("helper.hint", function(h) h.helper.hint = 2 end, "hub.helper.hint")
local richer = Good(); richer.progress = function() end; richer.section.icon = "hubToday"; richer.helper.hint = "Starts when you fish."
eq(C.Validate(richer), true)
Bad("section.listMissing", function(h) h.section.listMissing = "yes" end, "hub.section.listMissing must be a")
local listing = Good(); listing.section.listMissing = true
eq(C.Validate(listing), true, "listMissing = true is accepted")
Bad("helper.stop", function(h) h.helper.stop = function() end end, "hub.helper.stop")
Bad("two bad fields report the first in order", function(h) h.section.group = "misc"; h.section.id = "" end, "hub.section.id")
Bad("two bad fields, later one", function(h) h.section.show = 1; h.section.title = 1 end, "hub.section.title")
Bad("two unknown keys, alphabetical", function(h) h.section.zeta = 1; h.section.alpha = 1 end, "hub.section.alpha")
local _, groupErr = C.Validate({ section = { id = "a", group = "misc", order = 1, title = "A", build = function() end, show = function() end } })
ok(groupErr:find("go, track, tools, settings", 1, true), "group error lists GROUPS in order")

local running = {}
ns.IsRunning = function(key) return running[key] ~= false end
ns.EnableFailed = function() return false end
addon("Core/Hub/Hub.lua")
local H = ns.Hub
eq(type(H.UI), "table")

local function Sec(id, group, order)
    return { id = id, group = group, order = order, title = id, build = function() end, show = function() end }
end

local okA, errA = pcall(H.AddFeature, { key = "A", hub = { section = Sec("x", "bad", 1) } })
ok(not okA and tostring(errA):find("x", 1, true), "bad section errors naming the field")
ok(pcall(H.AddFeature, { key = "B" }), "no hub is fine")

H.RegisterSection(Sec("t", "tools", 90))
H.RegisterSection(Sec("r", "track", 10), "A")
H.RegisterSection(Sec("b", "track", 20), "B")
H.RegisterSection(Sec("g", "go", 10))
H.RegisterSection(Sec("a2", "track", 20), "A")
local function Ids()
    local ids = {}
    for i, s in ipairs(H.Sections()) do ids[i] = s.id end
    return table.concat(ids, ",")
end
eq(Ids(), "g,r,a2,b,t")
running.B = false
eq(Ids(), "g,r,a2,t")
running.B = nil
eq(Ids(), "g,r,a2,b,t")
local dupOk, dupErr = pcall(H.RegisterSection, Sec("r", "track", 30), "B")
ok(not dupOk and tostring(dupErr):find("duplicate section r (already registered by A)", 1, true), "duplicate names first owner")
local dupCore, dupCoreErr = pcall(H.RegisterSection, Sec("t", "tools", 1), "B")
ok(not dupCore and tostring(dupCoreErr):find("by the core", 1, true), "duplicate names core")
local before = #H.Entries()
ok(not pcall(H.AddFeature, { key = "Dup", hub = { section = Sec("r", "track", 5) } }), "dup feature errors")
eq(#H.Entries(), before, "failed AddFeature leaves no entry")
local badOk, badErr = pcall(H.RegisterSection, Sec("z", "nope", 1))
ok(not badOk and tostring(badErr):find("hub.section.group", 1, true), "RegisterSection validates")

H.AddFeature({ key = "A" })
H.AddFeature({ key = "C" })
local keys = {}
for i, e in ipairs(H.Entries()) do keys[i] = e.key end
eq(table.concat(keys, ","), "B,A,C")
local entries = H.Entries()
eq(next(entries[1].hub), nil, "no hub gives {}")
eq(entries[1].spec.key, "B")
do
    local e = H.Entries()
    e[#e + 1] = "junk"; table.remove(e, 1)
    eq(#H.Entries(), 3, "mutating the result changes nothing")
    eq(H.Entries()[1].key, "B")
end
running.A = false
eq(#H.Entries(), 3, "not running still listed")
running.A = nil

local handled = {}
local savedHandler = geterrorhandler
_G.geterrorhandler = function() return function(e) handled[#handled + 1] = e end end
local r1, r2, r3 = H.Call(function(a, b) return a + b, "x" end, 1, 2)
eq(r1, true); eq(r2, 3); eq(r3, "x")
eq(H.Call(function() error("boom") end), false)
eq(#handled, 1)
eq(H.Call(nil), false)
eq(#handled, 1)
_G.geterrorhandler = savedHandler

do
    local saved = ns
    local hubRef = ns.Hub
    ns = { Data = {} }
    addon("Core/Core.lua")
    local seen = {}
    ns.Hub = { AddFeature = function(spec) seen[#seen + 1] = spec.key end }
    ns.IS_FOREVER = true
    ns.FEATURE_CLIENTS.HubF, ns.FEATURE_CLIENTS.HubR = "forever", "retail"
    ns.RegisterFeature({ key = "HubF", alwaysOn = true, enable = function() end })
    ns.RegisterFeature({ key = "HubR", alwaysOn = true, enable = function() end })
    eq(table.concat(seen, ","), "HubF")
    ns.Hub = { AddFeature = function() error("bad hub") end }
    ns.FEATURE_CLIENTS.HubX = "forever"
    ok(not pcall(ns.RegisterFeature, { key = "HubX", alwaysOn = true, enable = function() end }))
    eq(ns.features.HubX, nil, "failed hub leaves no feature")
    for _, k in ipairs(ns.featureOrder) do ok(k ~= "HubX", "not in featureOrder") end
    ns = saved
    ns.Hub = hubRef
end
