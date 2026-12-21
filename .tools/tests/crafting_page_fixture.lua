local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ZoneHeader", "HideToggle", "EmptyState", "Window",
    "ProgressBar", "Grid", "TitleBand", "Panel", "ScrollBar", "ScrollList", "TwoLineRow", "TableRow", "FilterButton", "Menu", "SearchBox" }
local FILES = { "DemandConfig", "DemandStrings", "DemandCooldown", "DemandFormat", "DemandRemaining", "DemandMaterials", "DemandLogic", "DemandState", "DemandTsm", "DemandCatalog", "DemandStore", "DemandScan", "DemandTooltip",
    "DemandView", "UI/TeachTool", "UI/SearchHead", "UI/RecipeList", "UI/Page", "CraftDemand" }
local PROFESSIONS = { [171] = "Alchemy", [197] = "Tailoring", [165] = "Leatherworking" }
local LINES = { 171, 197, 165 }
local LONG = "A recipe whose name is far longer than any real one so that the row has to cut its title short "

local STATES = {
    typical = { recipes = 12, open = true, profession = "all" },
    coloured = { recipes = 12, open = true, profession = "all", quality = { [1] = 1, [5] = 3, [2] = 0, [9] = 4 } },
    outdated = { recipes = 12, open = true, profession = "all", stale = true },
    passing = { recipes = 12, profession = "all" },
    mine = { recipes = 12, open = true, profession = "mine" },
    unlearned = { recipes = 12, open = true, profession = "all", learned = "unlearned" },
    single = { recipes = 12, open = true, profession = 171 },
    one = { recipes = 1, open = true, profession = "all" },
    none = { recipes = 1, profession = 165 },
    folded = { recipes = 12, profession = 165, noPass = true },
    full = { recipes = 40, open = true, profession = "all" },
    huge = { recipes = 2300, open = true, profession = "all" },
    long = { recipes = 12, open = true, profession = "all", long = true },
    scanning = { recipes = 40, open = true, profession = "all", hold = true },
    setup = { recipes = 12, profession = "all", invalid = { reggold = true, regprofit = true } },
    notsm = { recipes = 12, profession = "all", notsm = true },
}

local function Facade(accent, looks)
    local function Noop() end
    return {
        GetAccentColor = function() return accent[1], accent[2], accent[3] end,
        GetPanelColor = function() return 0.1, 0.11, 0.12, 0.9 end,
        OnLooksChanged = function(fn) looks[#looks + 1] = fn end,
        Shell = Noop, Button = Noop, EditBox = Noop, Panel = Noop, Inset = Noop, PageButton = Noop, CloseButton = Noop,
        ApplyBarFill = Noop,
    }
end

local function Data(st)
    local data = { professions = PROFESSIONS, list = {}, byItem = {} }
    local items = {}
    for i = 1, st.recipes do
        local item = 1000 + i
        local name = (st.long and LONG or "Recipe ") .. i
        data.list[i] = { 5000 + i, LINES[i % 3 + 1], item, 1, name, { 20, 2 }, i % 5 == 0 and 342000 or nil,
            teach = i % 2 == 0 and { 7000 + i, 8000 + i } or nil, q = st.quality and st.quality[i] or nil }
        data.byItem[item] = { i }
        local kind = i % 4
        if kind == 1 and not st.noPass then
            items[item] = { cost = 1000, rate = 0.5, sold = 20, regprofit = 5000 * i, reggold = 20000 * i, hvprofit = 1, hvgold = 1 }
        elseif kind == 2 or (kind == 1 and st.noPass) then
            items[item] = { cost = 1000, rate = 0.1, sold = 1234, regprofit = 5000 }
        elseif kind == 3 then
            items[item] = { cost = 1000, rate = 1, sold = 0.5 }
        else
            items[item] = {}
        end
    end
    return data, items
end

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function(opts)
    opts = opts or {}
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local K = setfenv(assert(loadfile(".tools/tests/craftdemand_kit.lua")), getfenv(1))()
    local env = F.Install()
    env.realWidths = opts.realWidths and true or false
    local saved = {}
    local function SetG(name, value)
        if not saved[name] then saved[name] = { rawget(_G, name) } end
        _G[name] = value
    end
    ns = { Data = {} }
    local register
    if opts.skinned then SetG("EllesmereUI", { RegisterSkin = function(_, fn) register = fn end }) end
    addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs(CORE) do addon("Core/UI/" .. f .. ".lua") end
    local settings, charData = {}, opts.charData or {}
    ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.LABEL = "Klausi's Little Helpers"
    ns.Print = function() end
    ns.RegisterSlashCommand = function() end
    local errors = {}
    SetG("geterrorhandler", function() return function(e) errors[#errors + 1] = tostring(e) end end)
    SetG("UISpecialFrames", {})
    SetG("InCombatLockdown", function() return false end)
    SetG("C_Item", { GetItemIconByID = function(id) return id end, GetItemNameByID = function(id) return "Item " .. id end })
    SetG("GetProfessions", function() return 1, 2 end)
    SetG("GetProfessionInfo", function(i) return "n", "t", 1, 1, 1, 1, LINES[i] end)
    SetG("TSMAPI_FOUR", nil)
    SetG("TradeSkillMasterDB", nil)
    local clock = { now = 1800000000 }
    SetG("time", function() return clock.now end)
    SetG("date", function(_, at) return "date " .. tostring(at) end)
    local hubFx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install({ noToday = true, noHelpers = true })
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    local looks = {}
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 }, looks)) end
    if opts.probe ~= false then hubFx.Probe() end

    local spec
    local realRegister = ns.RegisterFeature
    ns.RegisterFeature = function(s) spec = s end
    for _, name in ipairs(FILES) do addon("Features/CraftDemand/" .. name .. ".lua") end
    ns.RegisterFeature = realRegister
    for k, v in pairs(spec.defaults) do settings.CraftDemand = settings.CraftDemand or {}; settings.CraftDemand[k] = v end
    local D = ns.CraftDemand
    local fx = { ns = ns, env = env, errors = errors, clock = clock, SetG = SetG, charData = charData, keepScans = opts.keepScans == true, hubFx = hubFx, skinned = opts.skinned == true, D = D, spec = spec, held = {} }
    local build = D.Page.HubSection.build
    D.Page.HubSection.build = function(...)
        fx.page = build(...)
        return fx.page
    end
    ns.Hub.RegisterSection(D.Page.HubSection, nil)
    hubFx.Other()
    if opts.enable ~= false then spec.enable() end
    local later = D.Scan.Later
    D.Scan.Later = function(fn)
        if fx.hold then fx.held[#fx.held + 1] = fn else later(fn) end
    end

    local function Apply(name)
        local st = assert(STATES[name], "crafting_page_fixture: unknown state " .. tostring(name))
        fx.state, fx.hold, fx.held = name, st.hold == true, {}
        local data, items = Data(st)
        ns.Data.Recipes = data
        fx.tsm = K.Tsm(items, { invalid = st.invalid })
        SetG("TSM_API", not st.notsm and fx.tsm or nil)
        local char = ns.CharData("craftDemand")
        char.sort, char.passOnly, char.profession, char.learned = st.sort or "regular", nil, st.profession, st.learned
        char.order = nil
        if not fx.keepScans then char.scans = nil end
        char.collapsed = st.open and { fail = false, loss = false, nodata = false } or nil
        D.Catalog.Reset()
        D.Scan.Refresh()
    end
    function fx.Flush() env.RunTimers() end

    function fx.Scanned()
        local n = 0
        for _, asked in ipairs(fx.tsm.asked) do
            if asked:sub(1, 9) ~= "crafting|" then n = n + 1 end
        end
        return n
    end
    function fx.StepScan()
        local list = fx.held
        fx.held = {}
        for _, fn in ipairs(list) do fn() end
        env.RunTimers()
    end
    function fx.Open()
        assert(hubFx.Open("crafting"), "crafting_page_fixture: the Crafting section did not open: " .. table.concat(errors, "; "))
        env.RunTimers()
        if fx.hold then fx.StepScan() end
        if STATES[fx.state].stale then
            clock.now = clock.now + 3 * 86400
            D.Page.Update()
        end
        fx.hub = hubFx.Frame()
        return fx.hub
    end
    function fx.SetState(name)
        Apply(name)
        fx.Open()
    end
    function fx.Done()
        eq(#errors, 0, "crafting_page_fixture: errors under the hub's error handler: " .. tostring(errors[1]))
        D.Scan.STEP = 200
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    D.Scan.STEP = 10
    Apply(opts.state or "typical")
    fx.Open()
    return fx
end
