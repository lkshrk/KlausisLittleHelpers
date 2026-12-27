addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/Core.lua"); addon("Core/Options.lua")
ns.FEATURE_CLIENTS.A, ns.FEATURE_CLIENTS.B, ns.FEATURE_CLIENTS.C, ns.FEATURE_CLIENTS.D = "forever", "retail", "all", "forever"
local features = {
    A = { key = "A", title = "Quest Sync", page = "qol", description = "d", requires = { "Questie", "RXPGuides" }, options = function() return { x = { type = "toggle", order = 1, name = "X" } } end },
    B = { key = "B", title = "Route", alwaysOn = true },
}
local ctx = { isForever = true, isLoaded = function(n) return n == "Questie" end,
              title = function(n) return ({ Questie = "|cffffffffQuestie|r" })[n] end }
local t = ns.BuildOptionsTable(features, { "A", "B" }, ctx)
eq(t.childGroups, "tab")
local qolA = t.args.qol.args
eq(t.args.qol.type, "group"); eq(t.args.qol.name, "QoL"); eq(t.args.qol.childGroups, nil, "the QoL page is one page, no tree")
eq(qolA.A_header.type, "header"); eq(qolA.A_header.name, "|cff808080Quest Sync|r", "a gated helper's header is greyed")
ok(qolA.A_requires.name:find("Requires: RXPGuides", 1, true), "its block states it")
eq(qolA.A_requires.disabled, nil)
ok(qolA.A_header.order < qolA.A_requires.order and qolA.A_requires.order < qolA.A_enabled.order and qolA.A_enabled.order < qolA.A_x.order, "header, requires, Enable, options")
eq(qolA.A_enabled.width, "normal", "enable toggle shares a row")
for k, arg in pairs(qolA) do
    if k ~= "A_requires" and k ~= "A_help" and k ~= "A_header" then eq(arg.disabled, true, k .. " disabled") end
end
eq(qolA.A_x.desc, nil, "the description stays as it is"); eq(qolA.A_x.reason, "Requires: RXPGuides", "a disabled control carries the reason for its tooltip")
ok(qolA.A_enabled ~= nil, "switchable feature has an enable toggle")
eq(qolA.A_reset, nil, "no per-feature reset button")
eq(t.args.B, nil, "retail-only feature left out on Forever")
eq(t.args.helpers, nil); eq(t.args.thirdparty, nil, "the old tabs are gone")

eq(t.type, "group"); eq(t.name, ns.LABEL)
local general = t.args.general
eq(general.type, "group"); eq(general.name, "General")
local about = t.args.about
eq(general.args.about, nil, "About is a page of its own"); eq(about.name, "About"); eq(about.inline, nil)
ok(about.args.text.name:find("/klh", 1, true), "About explains /klh")
ok(about.args.text.name:find(ns.LABEL, 1, true), "About names the addon")
ok(about.args.text.name:find("/klh opens Klausi's Little Helpers.", 1, true), "About says /klh opens the hub")
ok(about.args.text.name:find("/klh settings opens this window.", 1, true), "About says /klh settings opens the options")
ok(general.args.unavailable.name:find("Quest Sync: Requires: RXPGuides", 1, true), "General lists gated features")
ok(t.args.profiles == nil, "no profiles without ctx.profiles")

local more = {
    C = { key = "C", title = "Planner", alwaysOn = true, requires = { "Auctionator" },
          options = function(s) return { y = { type = "toggle", name = "Y", desc = "why", get = function() return s.v end } } end },
    D = { key = "D", title = "Bar", pageTitle = "Bars", alwaysOn = true, requires = { "Tust_EUI" } },
    F = { key = "F", title = "Unplaced", alwaysOn = true },
    G = { key = "G", title = "Shared", page = "general", alwaysOn = true, options = function() return { g = { type = "select", order = 1, name = "G" } } end },
}
ns.FEATURE_CLIENTS.F, ns.FEATURE_CLIENTS.G = "all", "all"
local seen
local ctx2 = { isForever = true, isLoaded = function(n) return n == "Tust_EUI" end,
               title = function(n) return ({ Auctionator = "|cff00ff00Auction|rator" })[n] end,
               settings = function(key) seen = seen or {}; seen[key] = true; return { v = true } end,
               profiles = { type = "group", name = "Profiles", args = {} } }
local t2 = ns.BuildOptionsTable(more, { "D", "C", "F", "G" }, ctx2)
local c, d2 = t2.args.C, t2.args.D
eq(c.type, "group"); eq(c.inline, nil, "a tool is a page of its own, not a box")
eq(c.args.y.desc, "why"); eq(c.args.y.reason, "Requires: Auctionator")
eq(c.args.enabled, nil)
ok(seen.C, "the feature's settings reach its options")
eq(d2.disabled, nil); eq(d2.name, "Bars", "a page is named by pageTitle"); eq(d2.args.requires, nil)
eq(d2.args.reset, nil)
ok(t2.args.F ~= nil, "a feature without a page field gets its own page")
ok(d2.order < c.order and c.order < t2.args.F.order, "unordered pages follow registration order")
eq(t2.args.qol, nil, "no QoL page without a QoL feature")
local g = t2.args.general.args.G
eq(g.type, "group"); eq(g.inline, true); eq(g.name, "Shared", "a general feature is a group on General")
ok(g.order < t2.args.general.args.unavailable.order, "shared groups, then the unavailable summary")
ok(t2.args.about.order > 9000, "About is the last page, after Profiles")
eq(t2.args.G, nil, "and has no page of its own")

local keys2 = {}
for k in pairs(t2.args) do keys2[#keys2 + 1] = k end
table.sort(keys2, function(x, y) return t2.args[x].order < t2.args[y].order end)
eq(table.concat(keys2, ","), "general,D,C,F,profiles,about", "page order")

local full = {
    A = { key = "A", title = "QS", page = "qol", alwaysOn = true },
    B = { key = "B", title = "TR", pageOrder = 2, alwaysOn = true },
    C = { key = "C", title = "WP", pageOrder = 1, alwaysOn = true },
    D = { key = "D", title = "XP", page = "qol", alwaysOn = true },
}
ns.FEATURE_CLIENTS.A = "all"; ns.FEATURE_CLIENTS.B = "all"
local ctx3 = { isForever = true, isLoaded = function() return true end, profiles = { type = "group", name = "Profiles", args = {} } }
local t5 = ns.BuildOptionsTable(full, { "A", "B", "C", "D" }, ctx3)
local keys5 = {}
for k in pairs(t5.args) do keys5[#keys5 + 1] = k end
table.sort(keys5, function(x, y) return t5.args[x].order < t5.args[y].order end)
eq(table.concat(keys5, ","), "general,C,B,qol,profiles,about", "General, tools by pageOrder, QoL, Profiles last")
ok(t5.args.qol.args.A_header and t5.args.qol.args.D_header, "small helpers share the QoL page")
ok(t5.args.qol.args.A_header.order < t5.args.qol.args.D_header.order, "registration order inside QoL")
eq(t5.args.general.args.unavailable, nil)
local t6 = ns.BuildOptionsTable(full, { "A", "B", "C", "D" }, { isForever = false, isLoaded = ctx3.isLoaded, profiles = { type = "group", name = "Profiles", args = {} } })
ok(t6.args.general and t6.args.profiles, "retail keeps General and Profiles")
ns.FEATURE_CLIENTS.A, ns.FEATURE_CLIENTS.B = "forever", "retail"

eq(ns.RequiresText({ "A", "B" }, function(n) return n == "B" and "|cffff0000Bee|r" or "" end), "Requires: A, Bee")

addon("Core/OptionsModel.lua")
local function valid(tab, name)
    local entries = ns.OptionsModel.Entries(tab)
    ok(#entries > 0, name .. " has entries")
    for _, entry in ipairs(entries) do
        local page = ns.OptionsModel.Page(tab, entry.id)
        ok(page ~= nil, name .. ": " .. entry.id .. " renders")
        if name == "modules" and entry.id ~= "general" then ok(#page.controls > 0, entry.id .. " has controls") end
    end
end
local coreSettings = ns.GetSettings
ns.GetSettings = function(key) if key == "Guidance" then return { provider = "auto" } end return coreSettings(key) end
valid(t, "t"); valid(t2, "t2"); valid(t5, "t5")

ns.IS_FOREVER = true
local specs = {}
local stub = setmetatable({
    RegisterFeature = function(spec) specs[#specs + 1] = spec end,
    GetSettings = function() return {} end,
    UI = { Layout = ns.UI.Layout }, Data = {}, RoutePlanner = {}, WritState = {}, WritSearch = {}, WritPage = { HubSection = { id = "writs" } },
}, { __index = ns })
for _, path in ipairs({ "Features/TustUIXPBar/TustUIXPBar.lua", "Features/QuestSync/QuestieRXPSync.lua", "Features/TurnInRoute/RouteStopRow.lua", "Features/TurnInRoute/RoutePage.lua", "Features/TurnInRoute/TurnInRouteSources.lua", "Features/TurnInRoute/TurnInRoute.lua", "Features/WritCrate/WritCratePlanner.lua" }) do
    addonInto(path, stub)
end
eq(#specs, 4)
local pageOf = {}
local titleOf = {}
for _, spec in ipairs(specs) do
    pageOf[spec.key] = spec.page or "own"
    titleOf[spec.key] = spec.title
    ok(type(spec.help) == "string" and #spec.help > 40, spec.key .. " has a help text")
end
eq(titleOf.QuestieRXPSync, "RestedXP Quest Sync"); eq(titleOf.TustUIXPBar, "TustUI Enhanced XP Bar")
eq(pageOf.QuestieRXPSync, "qol"); eq(pageOf.TurnInRoute, "own"); eq(pageOf.WritCratePlanner, "own"); eq(pageOf.TustUIXPBar, "qol")
local all, keys = {}, {}
for _, spec in ipairs(specs) do all[spec.key] = spec; keys[#keys + 1] = spec.key end
for _, spec in ipairs(specs) do
    for k, arg in pairs(spec.options and spec.options({}) or {}) do
        ok(arg.order and arg.order >= 1, spec.key .. "." .. k .. " order >= 1")
    end
end
local modules = ns.BuildOptionsTable(all, keys, { isForever = true, isLoaded = function() return true end, settings = function() return {} end })
valid(modules, "modules")
ns.GetSettings = coreSettings
local modulePages = {}
for _, entry in ipairs(ns.OptionsModel.Entries(modules)) do modulePages[entry.id] = true end
eq(ns.OptionsPageId("WritCratePlanner", all), "WritCratePlanner"); eq(ns.OptionsPageId("TustUIXPBar", all), "qol")
ok(modulePages[ns.OptionsPageId("WritCratePlanner", all)], "the planner's settings page id resolves")
eq(all.WritCratePlanner.commands[1], "writs")

local SUPPORTED = { group = true, toggle = true, select = true, range = true, execute = true, input = true, list = true,
    description = true, header = true }
local everySpec, everyKey = {}, {}
_G.UnitClass = _G.UnitClass or function() return "Mage", "MAGE" end
local everyStub = setmetatable({
    RegisterFeature = function(spec) everySpec[spec.key] = spec; everyKey[#everyKey + 1] = spec.key end,
}, { __index = stub })
local toc = assert(assert(loadfile(".tools/tests/toc.lua"))().Open())
for line in toc:lines() do
    local path = line:match("^(Features\\%S+%.lua)")
    if path and path ~= "Features\\Modules.lua" then
        local loaded, why = pcall(addonInto, (path:gsub("\\", "/")), everyStub)
        ok(loaded, path .. " loads: " .. tostring(why))
    end
end
toc:close()
local registered = 0
for key in pairs(ns.FEATURE_CLIENTS) do if everySpec[key] then registered = registered + 1 end end
ok(#everyKey >= 8, "every module registers its feature")
eq(#everyKey, registered, "every module feature is listed in FEATURE_CLIENTS")
local function CheckTypes(node, path)
    for k, arg in pairs(node.args or {}) do
        local where = path .. "." .. tostring(k)
        ok(SUPPORTED[arg.type], where .. " has a supported type: " .. tostring(arg.type))
        if arg.type == "group" then CheckTypes(arg, where) end
    end
end
for _, forever in ipairs({ true, false }) do
    CheckTypes(ns.BuildOptionsTable(everySpec, everyKey, { isForever = forever, isLoaded = function() return true end,
        settings = function() return {} end }), forever and "forever" or "retail")
end
local checkSettingsContract
local coverage = {
    -- Related tests are partial; individual setting behavior and profile changes remain unverified unless tested there.
    Guidance = {
        provider = "guidance_options_test.lua: values, disabled rows, fallback text, profile switch and reset",
        routeMarks = "routeoptions_wiring_test.lua: the General control writes features.TurnInRoute.waypoints, marks-provider gate, reason and texts, profile reset; routewiring_test.lua: the planner reads it",
    },
    MinimapButton = { hide = "minimapbutton_test.lua: default, the toggle writes LibDBIcon's hide flag and refreshes the icon, profile switch and reset (stub LibDBIcon, no in-game check)" },
    CraftDemand = {
        profile = "craftdemand_feature_test.lua: default, choices, the setter replaces the character's pick, profile reset; crafting_page_test.lua: the page follows the profile (no in-game check)",
        tooltips = "craftdemand_feature_test.lua: default, off adds no lines to the game tooltip, on adds them again, profile reset (stub tooltip, no in-game check)",
    },
    FarmTracker = { fishIdleMinutes = "farmtracker_test.lua: setter and fishing idle behavior",
        keepZones = "farmtracker_test.lua: farming and fishing across zones, paused, per-zone history" },
    RepTracker = { recentMinutes = "reptracker_test.lua: rate window setter and ETA window", idleMinutes = "reptracker_test.lua: idle pause after the set minutes" },
    TurnInRoute = { useHearth = "routewiring_test.lua: route wiring", useTeleports = "routewiring_test.lua: route wiring", autoFly = "routeoptions_wiring_test.lua: option, default and profile reset; routeautofly_test.lua and routeevents_test.lua: guards and flight", terrainPaths = "routeoptions_wiring_test.lua: option, default, profile change and reset; routeterrain_plan_test.lua: on, off and back on change the model TV.Plan uses (no in-game check)", stripStops = "routerows_test.lua: RR.Strip for 1, 2, 3, default 4 and above the stop count; routeoptions_wiring_test.lua: default (no test of the live redraw on change or profile reset; not seen in game)" },
    TustUIXPBar = { showSessionXP = "xpbar_test.lua: display behavior", rateSource = "xpbar_test.lua: rate behavior" },
    SoulstoneReminder = { instances = "soulstonewiring_test.lua: reminder wiring", banner = "soulstonewiring_test.lua: reminder wiring", announce = "soulstonewiring_test.lua: reminder wiring", whisper = "soulstonewiring_test.lua: reminder wiring", sound = "soulstonewiring_test.lua: reminder wiring", placed = "soulstonewiring_test.lua: placed announcements" },
    ConjuredTrade = { water = "conjuredtrade_feature_test.lua: amounts", food = "conjuredtrade_feature_test.lua: amounts" },
    BossNotes = {
        autoOpen = "bossnotes_settings_test.lua: closed on entry, opened by command, open window kept",
        follow = "bossnotes_settings_test.lua: pinned boss, arrows, switching both ways, profile reset",
        hideEmpty = "bossnotes_settings_test.lua: hidden, stepped boss visible, setting off",
        combatLock = "bossnotes_settings_test.lua: title bar mouse, grip, buttons, a drag cut by combat, off",
        fight = "bossnotes_settings_test.lua: show, fade, hide and back",
        font = "bossnotes_settings_test.lua: both fonts",
        fontSize = "bossnotes_settings_test.lua: size with either font, live preview, profile reset",
        opacity = "bossnotes_settings_test.lua: fill alpha, zero, profile reset",
    },
    MailKeep = {
        on = "mailkeep_feature_test.lua: default on, the toggle writes the account switch; mailkeep_state_test.lua: off keeps nothing (account-wide, no profile data)",
        senders = "mailkeep_feature_test.lua: add, duplicate and empty refused, remove; mailkeep_logic_test.lua: bare name and Name-Realm matching",
        subjects = "mailkeep_feature_test.lua: one list with Contains/Exact modes, add per mode, setMode moves an entry, exact keep in any case, command add and remove; mailkeep_logic_test.lua: case-insensitive plain match, exact, case and spaces ignored",
    },
    Prices = {
        provider = "prices_test.lua: values, not-installed label, unselectable pick ignored, fallback text, Automatic and fallback for each addon combination, late-loading addon, profile reset; writs_tsm_test.lua: the planner replans on a change (stub APIs, no in-game check)",
        tsmPrice = "prices_test.lua: default, valid stored, invalid rejected with a chat line, disabled without TSM, the source prices items, profile reset",
        tsmUsual = "prices_test.lua: default, valid stored, invalid rejected with a chat line, disabled without TSM, profile reset; writs_tsm_test.lua: the verdict compares against it",
    },
    WritCratePlanner = {
        countBank = "writdepthwiring_test.lua: bank option wiring", useFavorForReceipts = "candidates_test.lua: planner math",
        liveMinQty = "writdepthwiring_test.lua: depth wiring", priceMethod = "pricecheck_test.lua: price calculation",
        historyDays = "pricecheck_test.lua: price calculation", halfLife = "market_test.lua: weighted market prices",
        minDays = "pricecheck_test.lua: price calculation", cheapBelow = "pricecheck_test.lua: price calculation",
        highAbove = "pricecheck_test.lua: price calculation", dontBuyAbove = "pricecheck_test.lua: price calculation",
        marketShare = "market_test.lua: market calculation",
    },
}
local settingTypes = { toggle = true, range = true, select = true, input = true, list = true }
local currentSettings
local settingsOf = {}
everyStub.GetSettings = function(key) return settingsOf[key] or currentSettings end
everyStub.GetDB = function() return { global = {} } end
checkSettingsContract = function(featureSpecs, inventory, report)
for feature in pairs(inventory) do
    report(featureSpecs[feature] ~= nil and type(featureSpecs[feature].options) == "function", feature .. " inventory feature is current")
end
for _, spec in pairs(featureSpecs) do
    if spec.options then
        currentSettings = spec.defaults or {}
        local args = spec.options(currentSettings)
        local seenOptions = {}
        local ok = report
        local function checkOptions(options, prefix, defaults)
            for key, arg in pairs(options) do
                local path = prefix .. key
                if arg.type == "group" then
                    checkOptions(arg.args or {}, path .. ".", type(defaults) == "table" and defaults[key] or nil)
                elseif arg.type == "list" then
                    seenOptions[path] = true
                    local entry = inventory[spec.key] and inventory[spec.key][path]
                    ok(entry ~= nil, spec.key .. "." .. path .. " needs a behavior/profile coverage inventory entry")
                    local file = entry and entry:match("^([^:]+): .+")
                    local handle = file and io.open(".tools/tests/" .. file, "r")
                    ok(handle ~= nil, spec.key .. "." .. path .. " references an existing test")
                    if handle then handle:close() end
                    ok(type(arg.get) == "function" and type(arg.add) == "function" and type(arg.remove) == "function", spec.key .. "." .. path .. " has list callbacks")
                    ok(type(arg.arg) == "table" and arg.arg.feature == spec.key and arg.arg.key == key, spec.key .. "." .. path .. " declares the key it stores")
                    ok(type(arg.get()) == "table", spec.key .. "." .. path .. " getter reads a list")
                elseif settingTypes[arg.type] then
                    seenOptions[path] = true
                    local entry = inventory[spec.key] and inventory[spec.key][path]
                    ok(entry ~= nil, spec.key .. "." .. path .. " needs a behavior/profile coverage inventory entry")
                    if entry then
                        local file = entry:match("^([^:]+): .+")
                        local handle = file and io.open(".tools/tests/" .. file, "r")
                        ok(handle ~= nil, spec.key .. "." .. path .. " references an existing test")
                        if handle then handle:close() end
                    end
                    ok(type(arg.get) == "function" and type(arg.set) == "function", spec.key .. "." .. path .. " has callbacks")
                    local default
                    if type(defaults) == "table" then default = defaults[key] end
                    local elsewhere = type(arg.arg) == "table" and arg.arg.feature
                    if type(arg.arg) == "table" and arg.arg.global then
                        elsewhere = nil
                        default = arg.arg.default
                    end
                    if elsewhere then
                        local owner = featureSpecs[elsewhere]
                        ok(owner ~= nil and type(owner.defaults) == "table", spec.key .. "." .. path .. " stores in a registered feature")
                        default = owner and owner.defaults and owner.defaults[arg.arg.key]
                        settingsOf[elsewhere] = owner and owner.defaults
                    end
                    ok(default ~= nil, spec.key .. "." .. path .. " has a default")
                    if arg.type == "toggle" then ok(type(default) == "boolean", spec.key .. "." .. path .. " has a boolean default") end
                    if arg.type == "range" then
                        ok(type(default) == "number" and type(arg.min) == "number" and type(arg.max) == "number" and arg.min <= default and default <= arg.max, spec.key .. "." .. path .. " has a valid range and default")
                        ok(type(arg.step) == "number" and arg.step > 0, spec.key .. "." .. path .. " has a positive step")
                    end
                    if arg.type == "select" and type(arg.values) == "table" then
                        ok(arg.values[default] ~= nil, spec.key .. "." .. path .. " default is a choice")
                    end
                    if type(arg.get) == "function" then ok(arg.get() == default, spec.key .. "." .. path .. " getter reads default") end
                    if elsewhere then
                        local planted
                        for choice in pairs(type(arg.values) == "table" and arg.values or {}) do
                            if choice ~= default then planted = choice end
                        end
                        settingsOf[elsewhere] = { [arg.arg.key] = planted }
                        ok(planted ~= nil and arg.get() == planted, spec.key .. "." .. path .. " reads the setting it declares")
                        settingsOf[elsewhere] = nil
                    end
                elseif arg.type == "execute" then
                    ok(type(arg.func) == "function", spec.key .. "." .. path .. " has an action")
                end
            end
        end
        checkOptions(args, "", currentSettings)
        for key in pairs(inventory[spec.key] or {}) do ok(seenOptions[key], spec.key .. "." .. key .. " inventory entry is current") end
    end
end

end
checkSettingsContract(everySpec, coverage, ok)
local fixtureErrors = {}
checkSettingsContract({ Nested = { key = "Nested", defaults = { group = { value = true } }, options = function() return { group = { type = "group", args = { value = { type = "toggle", get = function() return true end, set = function() end } } } } end } }, { Nested = { ["group.value"] = "options_test.lua: fixture" }, Gone = { old = "options_test.lua: fixture" } }, function(success, message) if not success then fixtureErrors[#fixtureErrors + 1] = message end end)
ok(#fixtureErrors == 1 and fixtureErrors[1]:find("Gone", 1, true), "nested defaults and stale features are checked")

local function SettingTargets(featureSpecs)
    local targets, problems = {}, {}
    local function Walk(spec, options, prefix)
        for key, arg in pairs(options) do
            if arg.type == "group" then
                Walk(spec, arg.args or {}, prefix .. key .. ".")
            elseif settingTypes[arg.type] then
                local declared = type(arg.arg) == "table" and arg.arg or {}
                local target = (declared.feature or spec.key) .. "." .. (declared.key or (prefix .. key))
                targets[target] = targets[target] or {}
                table.insert(targets[target], ns.OptionsPageId(spec.key, featureSpecs) .. ":" .. spec.key .. "." .. prefix .. key)
            end
        end
    end
    for _, spec in pairs(featureSpecs) do
        if spec.options then
            currentSettings = spec.defaults or {}
            Walk(spec, spec.options(currentSettings), "")
        end
    end
    for target, controls in pairs(targets) do
        if #controls > 1 then
            table.sort(controls)
            problems[#problems + 1] = target .. " has " .. #controls .. " controls: " .. table.concat(controls, ", ")
        end
    end
    table.sort(problems)
    return problems, targets
end
local duplicates, targets = SettingTargets(everySpec)
eq(table.concat(duplicates, "; "), "", "every setting has exactly one control")
eq(targets["TurnInRoute.waypoints"][1], "general:Guidance.routeMarks", "the route marks choice is the General control")
eq(targets["Guidance.provider"][1], "general:Guidance.provider"); eq(targets["Prices.provider"][1], "general:Prices.provider")
local seeded = SettingTargets({
    One = { key = "One", options = function() return { x = { type = "toggle" } } end },
    Two = { key = "Two", page = "qol", options = function() return { copy = { type = "toggle", arg = { feature = "One", key = "x" } }, own = { type = "range" } } end },
})
eq(#seeded, 1, "a second control for one setting is caught")
eq(seeded[1], "One.x has 2 controls: One:One.x, qol:Two.copy")
local seededList = SettingTargets({
    One = { key = "One", options = function() return { x = { type = "list" } } end },
    Two = { key = "Two", page = "qol", options = function() return { copy = { type = "list", arg = { feature = "One", key = "x" } } } end },
})
eq(#seededList, 1, "a second list control for one setting is caught")

local SIDEBAR = {
    [true] = "General,Route,Reputation,Library Books,Tracking,Writ & Crate Planner,Crafting,Mail,Boss Notes,QoL,About",
    [false] = "General,Tracking,Mail,Boss Notes,QoL,About",
}
local sharedSettings = ns.GetSettings
ns.GetSettings = function(key) return key == "Guidance" and { provider = "auto" } or {} end
for _, forever in ipairs({ true, false }) do
    local client = forever and "forever" or "retail"
    local root = ns.BuildOptionsTable(everySpec, everyKey, { isForever = forever, isLoaded = function() return true end, settings = function() return {} end })
    local labels, pages = {}, {}
    for i, entry in ipairs(ns.OptionsModel.Entries(root)) do labels[i], pages[entry.id] = entry.label, true end
    eq(table.concat(labels, ","), SIDEBAR[forever], client .. ": the sidebar")
    for _, key in ipairs(everyKey) do
        if ns.ClientAllows(key, forever) then
            local id = ns.OptionsPageId(key, everySpec)
            ok(pages[id], client .. ": " .. key .. " resolves to an existing page: " .. tostring(id))
        end
    end
    local L = ns.UI.Layout
    local function Plain(text) return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
    local M = ns.OptionsModel
    local HEIGHT = { header = 26, text = 16, control = 26, action = 26 }
    local function Rows(id)
        local controls, items = M.Page(root, id).controls, {}
        for i, control in ipairs(controls) do items[i] = { class = control.class, alone = control.switch } end
        local rows = {}
        for i, cell in ipairs(ns.OptionsGrid(items)) do
            local control = controls[i]
            local kind = M.RowKind(control)
            rows[cell.row] = rows[cell.row] or { kind = kind, height = HEIGHT[kind] or 0, controls = {} }
            eq(rows[cell.row].kind, kind, client .. ": " .. id .. ": one row holds one kind of control")
            table.insert(rows[cell.row].controls, control)
        end
        return rows, M.Stack(rows, 28)
    end
    local function GapProblems(rows, bottom)
        local out, prev = {}, nil
        for i, row in ipairs(rows) do
            if row.kind then
                local want = 28
                if prev then
                    local gap = 4
                    if row.kind == "header" then gap = 24
                    elseif prev.kind == "header" then gap = 8
                    elseif prev.kind == "text" and row.kind == "text" then gap = 0
                    elseif prev.kind == "text" or row.kind == "text" then gap = 8 end
                    want = prev.top + prev.height + gap
                end
                if row.top ~= want then out[#out + 1] = "row " .. i .. " (" .. row.kind .. ") at " .. row.top .. ", expected " .. want end
                prev = row
            end
        end
        if prev and bottom ~= prev.top + prev.height + L.BOTTOM then out[#out + 1] = "bottom at " .. bottom end
        return out
    end
    for _, entry in ipairs(M.Entries(root)) do
        local rows, bottom = Rows(entry.id)
        eq(table.concat(GapProblems(rows, bottom), "; "), "", client .. ": " .. entry.id .. ": row tops follow the gap table")
        local block, closed
        for _, row in ipairs(rows) do
            local first = row.controls[1]
            if row.kind == "header" then block, closed = first.feature, false
            elseif row.kind == "action" and (block or first.feature) then closed = true
            elseif row.kind then ok(not closed, client .. ": " .. entry.id .. ": a feature's actions form its last rows: " .. Plain(first.label)) end
            for _, control in ipairs(row.controls) do eq(control.span, nil, client .. ": no control spans: " .. Plain(control.label)) end
        end
        if entry.id == "qol" and forever then
            rows[3].top = rows[3].top + 2
            ok(#GapProblems(rows, bottom) > 0, "seeded: a row 2 px off the gap table is flagged")
        end
    end
    local function Headers(id)
        local out = {}
        for _, control in ipairs(ns.OptionsModel.Page(root, id).controls) do
            if control.kind == "header" then out[#out + 1] = control.label end
        end
        return table.concat(out, ",")
    end
    eq(Headers("tracking"), forever and "Rep Tracker,Farm Tracker" or "Farm Tracker", "the trackers share one page")
    if forever then
        eq(Headers("general"), "Waypoints,Prices,Minimap Button", "General's groups in order")
        eq(Headers("qol"), "Soulstone Reminder,Conjured Trade,Layer Change Prompt,Icon Search,TustUI Enhanced XP Bar,RestedXP Quest Sync", "QoL's helpers in order")
        for key, used in pairs({ TurnInRoute = "Guidance", RepFinder = "Guidance", Books = "Guidance", WritCratePlanner = "Prices" }) do
            local line = root.args[key].args["uses_" .. used]
            ok(line and line.type == "description", key .. " names its shared choice in one description line")
        end
        ok(root.args.Books.args.help ~= nil, "a tool without options keeps a page with its help")
        local marks = 0
        for _, control in ipairs(ns.OptionsModel.Page(root, "TurnInRoute").controls) do
            if control.kind == "description" and control.label:find("checkmark", 1, true) then marks = marks + 1 end
        end
        eq(marks, 1, "the Route page says it once, in its help")
        local lines = {}
        for _, control in ipairs(ns.OptionsModel.Page(root, "general").controls) do
            if control.kind == "description" and control.label:find("^Uses ") then lines[#lines + 1] = control.label end
        end
        eq(table.concat(lines, "|"), "Uses TomTom, ShortestPathForever, EllesmereUIQoL if installed.|Uses Auctionator, TradeSkillMaster if installed.", "General's blocks carry their merged grey line")
    else
        eq(Headers("general"), "Minimap Button")
        eq(Headers("qol"), "Soulstone Reminder,Layer Change Prompt,Icon Search,TustUI Enhanced XP Bar,RestedXP Quest Sync")
    end
end
ns.GetSettings = sharedSettings


_G.LibStub = nil

local callbacks, popups, notified = {}, 0, 0
local fakeDB = { char = {}, global = {}, profile = { features = {} }, RegisterCallback = function(_, event, fn) callbacks[event] = fn end }
local libs = {
    ["AceDB-3.0"] = { New = function() return fakeDB end },
    ["AceDBOptions-3.0"] = { GetOptionsTable = function() return {} end },
}
_G.LibStub = function(name) return libs[name] end
_G.StaticPopup_Show = function() popups = popups + 1 end
ns.NotifyOptionsChanged = function() notified = notified + 1 end
ns.FEATURE_CLIENTS.Sw, ns.FEATURE_CLIENTS.On = "all", "all"
ns.RegisterFeature({ key = "Sw", title = "Switchable", enable = function() end })
local redraws = 0
ns.RegisterFeature({ key = "On", title = "Always", alwaysOn = true, enable = function() end, onReset = function() redraws = redraws + 1 end })
local realLoaded = ns.WasEnabledAtLoad
ns.WasEnabledAtLoad = function(key) return key == "On" end
ns.RegisterOptions()
ok(type(ns.OptionsRoot) == "function", "RegisterOptions exposes the options root builder")
ok(ns.OptionsRoot().args.general, "the root is the built options table")
for _, event in ipairs({ "OnProfileChanged", "OnProfileCopied", "OnProfileReset" }) do
    ok(callbacks[event], event .. " registered")
end
callbacks.OnProfileChanged()
eq(popups, 0, "no reload ask while switchable state matches load"); eq(notified, 1)
fakeDB.profile.features.Sw = { enabled = true }
callbacks.OnProfileReset()
eq(popups, 1, "reload asked once the profile flips a switchable feature"); eq(notified, 2)
eq(redraws, 2, "running features redraw after each profile change")
ns.WasEnabledAtLoad = realLoaded
_G.LibStub = nil; _G.StaticPopup_Show = nil

local t3 = ns.BuildOptionsTable(features, { "A", "B" }, { isForever = false, isLoaded = function() return true end, title = function() end })
eq(t3.args.qol, nil); ok(t3.args.B ~= nil, "retail shows retail features and hides Forever ones")

local fn = {
    E = { key = "E", title = "Fn", alwaysOn = true, requires = { "Auctionator" },
          options = function() return { z = { type = "select", name = "Z", desc = function() return "dyn" end } } end },
}
ns.FEATURE_CLIENTS.E = "forever"
local t4 = ns.BuildOptionsTable(fn, { "E" }, ctx2)
local d = t4.args.E.args.z.desc
eq(type(d), "function"); eq(d(), "dyn", "a function desc is left alone"); eq(t4.args.E.args.z.reason, "Requires: Auctionator")

local hf = { H = { key = "H", title = "Helped", alwaysOn = true, help = "Use it on the map.", enable = function() end } }
ns.FEATURE_CLIENTS.H = "all"
local th = ns.BuildOptionsTable(hf, { "H" }, { isForever = true, isLoaded = function() return true end, title = function() end })
local hs = th.args.H.args.help
eq(hs.type, "description"); eq(hs.name, "Use it on the map.")
ok(hs.order > 0 and hs.order < 0.5, "help sits after the requires line and before the enable toggle")

local optFeatures = {
    P = { key = "P", title = "Plain", alwaysOn = true, optional = { "TomTom" } },
    R = { key = "R", title = "Reasoned", alwaysOn = true, optional = { "TomTom", "Auctionator" }, optionalReason = "waypoints" },
    N = { key = "N", title = "None", alwaysOn = true },
    T = { key = "T", title = "Tabled", alwaysOn = true, optional = { "Questie", "TomTom", "BtWQuests", "Carbonite" },
        optionalReason = { TomTom = "waypoints", BtWQuests = "quest chain names", Carbonite = "waypoints" } },
}
ns.FEATURE_CLIENTS.P, ns.FEATURE_CLIENTS.R, ns.FEATURE_CLIENTS.N, ns.FEATURE_CLIENTS.T = "all", "all", "all", "all"
local function optText(loaded)
    local tt = ns.BuildOptionsTable(optFeatures, { "P", "R", "N", "T" }, { isForever = true,
        isLoaded = function(n) return loaded[n] == true end,
        title = function(n) return ({ TomTom = "|cffffffffTom|rTom" })[n] end })
    local a = tt.args
    return a.P.args.optional and a.P.args.optional.name, a.R.args.optional and a.R.args.optional.name, a.N.args.optional,
        a.T.args.optional and a.T.args.optional.name
end
local p1, r1, n1 = optText({})
eq(p1, "Uses TomTom if installed (not loaded).", "no reason: neutral line")
eq(r1, "Install TomTom, Auctionator for waypoints.", "reason: install hint")
eq(n1, nil, "no optional addons, no line")
local p2, r2 = optText({ TomTom = true, Auctionator = true })
eq(p2, "Uses TomTom if installed."); eq(r2, "Uses TomTom, Auctionator if installed.")
local _, r3 = optText({ TomTom = true })
eq(r3, "Install Auctionator for waypoints.", "only missing addons named")
local _, _, _, o1 = optText({})
eq(o1, "Install TomTom, Carbonite for waypoints. Install BtWQuests for quest chain names. Uses Questie if installed (not loaded).",
    "per-addon reasons: grouped by reason, addons without one listed last")
local _, _, _, o2 = optText({ Questie = true, TomTom = true, Carbonite = true })
eq(o2, "Install BtWQuests for quest chain names.", "per-addon reasons: only the missing addon's reason")
local _, _, _, o3 = optText({ TomTom = true, BtWQuests = true, Carbonite = true })
eq(o3, "Uses Questie, TomTom, BtWQuests, Carbonite if installed (not loaded).", "per-addon reasons: a missing addon without one keeps the neutral line")
local _, _, _, o4 = optText({ Questie = true, TomTom = true, BtWQuests = true, Carbonite = true })
eq(o4, "Uses Questie, TomTom, BtWQuests, Carbonite if installed.", "per-addon reasons: all loaded")

local shared = {
    Tool = { key = "Tool", title = "Tool", page = "general", alwaysOn = true, current = function() return nil end },
    User = { key = "User", title = "User", alwaysOn = true, uses = { "Tool", "Gone", "Mute", "Other" } },
    Mute = { key = "Mute", title = "Mute", page = "general", alwaysOn = true },
    Other = { key = "Other", title = "Other", page = "general", alwaysOn = true, current = function() return "X" end },
}
ns.FEATURE_CLIENTS.Tool, ns.FEATURE_CLIENTS.User, ns.FEATURE_CLIENTS.Mute, ns.FEATURE_CLIENTS.Other = "all", "all", "all", "retail"
local tu = ns.BuildOptionsTable(shared, { "Tool", "User", "Mute", "Other" }, { isForever = true, isLoaded = function() return true end })
local line = tu.args.User.args.uses_Tool
eq(line.type, "description"); eq(line.name(), "Tool: none available (change under General).", "no tool in use reads none available")
ok(line.order > 0.3 and line.order < 0.5, "after the optional line, before the Enable toggle")
eq(tu.args.User.args.uses_Gone, nil, "an unknown feature adds no line"); eq(tu.args.User.args.uses_Mute, nil, "nor one without a current value")
eq(tu.args.User.args.uses_Other, nil, "nor one for the other client")

local joined = {
    Way = { key = "Way", title = "Waypoints", page = "general", alwaysOn = true, help = "Pick one.", optional = { "TomTom", "Questie" },
        current = function() return "TomTom" end },
    Tool = { key = "Tool", title = "Tool", alwaysOn = true, help = "Does it.", optional = { "Questie" }, uses = { "Way" } },
    Dep = { key = "Dep", title = "Dependent", page = "general", alwaysOn = true, help = "Follows it.", optional = { "Questie" }, uses = { "Way" } },
}
ns.FEATURE_CLIENTS.Way, ns.FEATURE_CLIENTS.Tool, ns.FEATURE_CLIENTS.Dep = "all", "all", "all"
local jt = ns.BuildOptionsTable(joined, { "Way", "Tool", "Dep" }, { isForever = true, isLoaded = function() return true end, title = function() end })
local function Notes(root, id)
    local out = {}
    for _, control in ipairs(ns.OptionsModel.Page(root, id).controls) do
        if control.kind == "description" then out[#out + 1] = control.label end
    end
    return out
end
local wayNotes = Notes(jt, "general")
eq(#wayNotes, 4, "each General block has its help and one grey line"); eq(wayNotes[2], "Uses TomTom, Questie if installed.")
eq(wayNotes[4], "Uses Questie if installed. Waypoints: TomTom (change under General).", "a General dependent joins both lines")
local toolNotes = Notes(jt, "Tool")
eq(#toolNotes, 2, "a tool page has its help and one grey line")
eq(toolNotes[2], "Uses Questie if installed. Waypoints: TomTom (change under General).", "the optional and shared-choice lines are one paragraph")
ok(jt.args.Tool.args.uses_Way and jt.args.Tool.args.optional, "each source keeps its own description id")

local qolSpecs = {
    S1 = { key = "S1", title = "First", page = "qol", alwaysOn = true },
    S0 = { key = "S0", title = "Loose", alwaysOn = true },
    S2 = { key = "S2", title = "Second", page = "qol", alwaysOn = true },
}
ns.FEATURE_CLIENTS.S0, ns.FEATURE_CLIENTS.S1, ns.FEATURE_CLIENTS.S2 = "all", "all", "all"
local ts = ns.BuildOptionsTable(qolSpecs, { "S1", "S0", "S2" }, { isForever = true, isLoaded = function() return true end })
local sg = ts.args.qol
eq(sg.type, "group"); eq(sg.inline, nil)
local h1, h2 = sg.args.S1_header, sg.args.S2_header
ok(h1 and h2, "each QoL feature gets a header on the QoL page")
eq(h1.type, "header"); eq(h1.name, "First")
for k, v in pairs(sg.args) do ok(v.type ~= "group", "no box inside the QoL page: " .. k) end
eq(ts.args.S1, nil); eq(ts.args.S2, nil)
ok(ts.args.S0 ~= nil and ts.args.S0.inline == nil, "a tool is its own page")
ok(ts.args.S0.order < sg.order, "QoL comes after the tool pages")
ok(h1.order < h2.order, "registration order inside QoL")
local flat = {
    F1 = { key = "F1", title = "Flat", page = "qol",
        options = function() return {
            a = { type = "toggle", order = 2, name = "A", get = function() end, set = function() end },
            b = { type = "toggle", order = 1, name = "B", get = function() end, set = function() end },
        } end },
    F2 = { key = "F2", title = "Next", page = "qol", alwaysOn = true,
        options = function() return { c = { type = "execute", order = 1, name = "C", func = function() end } } end },
}
ns.FEATURE_CLIENTS.F1, ns.FEATURE_CLIENTS.F2 = "all", "all"
local tf = ns.BuildOptionsTable(flat, { "F1", "F2" }, { isForever = true, isLoaded = function() return true end })
local box = tf.args.qol.args
ok(box.F1_header.order < box.F1_enabled.order, "header before the Enable toggle")
ok(box.F1_enabled.order < box.F1_b.order, "Enable toggle before options")
ok(box.F1_b.order < box.F1_a.order, "options keep their order")
ok(box.F1_a.order < box.F2_header.order, "next feature starts after the last option")
ok(box.F2_c ~= nil, "second feature flattened too")
valid(ts, "ts")
local pageIds = {}
for _, entry in ipairs(ns.OptionsModel.Entries(ts)) do pageIds[entry.id] = true end
eq(ns.OptionsPageId("S0", qolSpecs), "S0", "a tool's page id is its key")
eq(ns.OptionsPageId("S2", qolSpecs), "qol", "a QoL feature opens the QoL page")
eq(ns.OptionsPageId("Tool", shared), "general", "a general feature opens General")
ok(pageIds.S0 and pageIds.qol and pageIds.general, "the page ids resolve in the sidebar")
eq(ns.OptionsPageId("Nope", qolSpecs), nil, "unknown feature has no page")
local noOptions = { N1 = { key = "N1", title = "Bare", alwaysOn = true, help = "Bare help." } }
ns.FEATURE_CLIENTS.N1 = "all"
local tn = ns.BuildOptionsTable(noOptions, { "N1" }, { isForever = true, isLoaded = function() return true end })
eq(ns.OptionsPageId("N1", noOptions), "N1", "the default is a page of its own")
eq(tn.args.N1.args.help.name, "Bare help.", "a feature without options still gets a page with its help")
local openedPage
local realOpen = ns.OpenOptions
ns.OpenOptions = function(id) openedPage = id end
ns.features.N1 = noOptions.N1
ns.OpenFeatureOptions("N1")
eq(openedPage, "N1", "OpenFeatureOptions opens the feature's page")
ns.features.N1, ns.OpenOptions = nil, realOpen

local gated = { Gate = { key = "Gate", title = "Gated", alwaysOn = true, requires = { "Nope" }, options = function()
    return { own = { type = "toggle", name = "Own", reason = "Mine" }, note = { type = "description", name = "N" },
        sub = { type = "group", name = "Sub", args = { deep = { type = "toggle", name = "Deep" }, hdr = { type = "header", name = "H" } } } }
end } }
ns.FEATURE_CLIENTS.Gate = "all"
local gt = ns.BuildOptionsTable(gated, { "Gate" }, { isForever = true, isLoaded = function() return false end, title = function() end })
local ga = gt.args.Gate.args
eq(ga.own.reason, "Mine", "an option's own reason survives the gate")
eq(ga.sub.args.deep.reason, "Requires: Nope", "a nested control gets the reason")
eq(ga.note.reason, nil, "a description gets none"); eq(ga.sub.args.hdr.reason, nil, "nor a header")
