local TOC = assert(loadfile(".tools/tests/toc.lua"))()

local function Read(path)
    local f = assert(io.open(path)); local s = f:read("*a"); f:close()
    return s
end

local moved = {}
for folder, name in Read(".pkgmeta"):gmatch("\n  KlausisLittleHelpers/(%S+): KlausisLittleHelpers_(%w+)") do moved[folder] = name end
local main = Read(TOC.MAIN):gsub("\\", "/")
local mainInterface = main:match("## Interface: ([^\n]+)")
for _, m in ipairs(TOC.modules) do
    local text = Read(m.path)
    eq(moved[m.folder], m.name, m.folder .. " is moved out by the packager"); moved[m.folder] = nil
    ok(text:find("\n## LoadOnDemand: 1\n", 1, true), m.name .. " loads on demand")
    ok(text:find("\n## Dependencies: KlausisLittleHelpers\n", 1, true), m.name .. " needs the main addon")
    eq(text:match("\n\n([^\n]+)"), "Module.lua", m.name .. " joins the main namespace first")
    ok(not main:find("\n" .. m.folder .. "/", 1, true), m.name .. ": the main TOC loads none of its files")
    local forever = text:find("\n## AllowLoadGameType: camelot", 1, true) ~= nil
    eq(text:match("## Interface: ([^\n]+)"), forever and "16001" or mainInterface, m.name .. " interface")
end
eq(next(moved), nil, "every moved folder is tested: " .. tostring(next(moved)))

local entries = Read("Features/Modules.lua")
for id, path in pairs({ bossnotes = "Features/BossNotes/UI/Page.lua", crafting = "Features/CraftDemand/UI/Page.lua" }) do
    local head = 'id = "' .. id .. '", group = [^\n]-icon = "%w+"'
    ok(entries:match(head) ~= nil, id .. " is listed")
    eq(entries:match(head), Read(path):match(head), id .. ": the listed page matches its own")
end

local F = assert(loadfile(".tools/tests/frames.lua"))()
F.Install()
_G.geterrorhandler = function() return function(e) error(e, 0) end end
_G.GetBuildInfo = function() return "1", "2", "3", 16001 end
_G.WOW_PROJECT_ID, _G.UnitClass = nil, function() return "Rogue", "ROGUE" end
_G.GetBindingKey = function() end
local db = { char = {}, global = {}, profile = { features = {} } }
_G.LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return db end } end end
local loads, there, installed = {}, {}, true
local events, own = {}, nil
_G.C_AddOns = {
    IsAddOnLoaded = function(name) return there[name] == true end,
    LoadAddOn = function(name)
        loads[#loads + 1] = name
        if not installed then return nil, "MISSING" end
        own = {}
        assert(loadfile("Features/BossNotes/Module.lua"))(name, own)
        if name == "KlausisLittleHelpers_BossNotes" then
            own.BossNotesProbe = { late = true }
            own.RegisterFeature({ key = "BossNotes", defaults = { size = 5 },
                enable = function() events[#events + 1] = "on " .. ns.GetSettings("BossNotes").size end, disable = function() events[#events + 1] = "off" end,
                hub = { section = { id = "bossnotes", group = "tools", order = 20, title = "Boss Notes",
                    build = function() return "real page" end, show = function() end } } })
        end
        return true
    end,
}
addon("Core/Core.lua")
ns.IS_FOREVER = true
ns.Print = function(msg) events[#events + 1] = msg end
addon("Core/Hub/Contract.lua"); addon("Core/Hub/Hub.lua")
local frames = 0
local create = _G.CreateFrame
_G.CreateFrame = function(...) frames = frames + 1; return create(...) end
addon("Features/Modules.lua")
for _, key in ipairs(ns.featureOrder) do ns.ApplyFeature(key) end
eq(#loads, 0, "nothing off, for another class or missing an addon is loaded"); eq(frames, 0, "and nothing creates a frame")
for _, key in ipairs(ns.featureOrder) do
    local spec = ns.features[key]
    ok(spec.module and spec.title and spec.help and spec.intro and not spec.enable, key .. " is only an entry")
    eq(ns.ShouldEnable(spec, { isForever = true, isLoaded = function() return false end, enabled = false }), false, key .. " stays off")
end
local trade = { isForever = true, isLoaded = function() return false end }
_G.UnitClass = function() return "Mage", "MAGE" end
eq(ns.ShouldEnable(ns.features.ConjuredTrade, trade), true, "a mage gets Conjured Trade")

ns.GetSettings("BossNotes").enabled = true
ns.ApplyFeature("BossNotes")
eq(table.concat(loads, ","), "KlausisLittleHelpers_BossNotes"); eq(events[1], "on 5", "enabled at once, with its defaults")
eq(ns.BossNotesProbe.late, true, "what a folder defines lands in the shared namespace"); eq(rawget(own, "BossNotesProbe"), nil)
eq(ns.features.BossNotes.hub.section.build(), "real page"); eq(ns.features.BossNotes.title, "Boss Notes")
eq(ns.features.BossNotes.commands[1], "notes")
ns.GetSettings("BossNotes").enabled = nil
ns.ApplyFeature("BossNotes")
ns.GetSettings("BossNotes").enabled = true
ns.ApplyFeature("BossNotes")
eq(events[2], "off"); eq(events[3], "on 5"); eq(#loads, 1, "a folder loads once")
installed = false
ns.GetSettings("SoulstoneReminder").enabled = true
ns.ApplyFeature("SoulstoneReminder")
ok(events[4]:find("KlausisLittleHelpers_Soulstone could not be loaded", 1, true), "a missing folder is named: " .. tostring(events[4]))
eq(ns.EnableFailed("SoulstoneReminder"), true)
