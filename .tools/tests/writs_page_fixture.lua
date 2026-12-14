local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "Menu", "ScrollArea", "ZoneHeader", "EmptyState", "Window" }
local PLAN = { "WritPlanCore", "WritPlanOptions", "WritPlanPrice", "WritPlanRows", "WritPlanText", "WritPlanRun", "WritPlanDepth",
    "WritPlanList", "WritPlanEvents" }
local PAGE = { "AHHost", "AHButton", "Layout", "OptionRow", "LineRow", "Controls", "PlanPane", "Page" }
local NOW = 1900000000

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

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function(opts)
    opts = opts or {}
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local env = F.Install()
    local saved = {}
    local function SetG(name, value)
        if not saved[name] then saved[name] = { rawget(_G, name) } end
        _G[name] = value
    end
    ns = { Data = {} }
    local register
    if opts.skinned then SetG("EllesmereUI", { RegisterSkin = function(_, fn) register = fn end }) end
    addon("Core/Plain.lua"); addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs(CORE) do addon("Core/UI/" .. f .. ".lua") end
    local settings = { countBank = false, useFavorForReceipts = false, liveMinQty = 1, priceMethod = "typical", historyDays = 14,
        minDays = 5, halfLife = 4, cheapBelow = 15, highAbove = 15, dontBuyAbove = 50, marketShare = 25 }
    local charData = {}
    ns.GetSettings = function() return settings end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.LABEL = "Klausi's Little Helpers"
    local errors = {}
    SetG("geterrorhandler", function() return function(e) errors[#errors + 1] = tostring(e) end end)
    SetG("UISpecialFrames", {})
    local hubfx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install({ noToday = true, noHelpers = not opts.helpers })
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    local looks = {}
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 }, looks)) end
    if opts.probe ~= false then hubfx.Probe() end

    SetG("time", function(t) if t then return os.time(t) end return NOW end)
    SetG("date", os.date)
    SetG("GetServerTime", function() return NOW end)
    SetG("GetTime", function() return 0 end)
    SetG("C_Item", { GetItemCount = function() return 0 end, GetItemNameByID = function() end })
    SetG("C_Container", { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() end })
    SetG("C_Reputation", { GetFactionDataByID = function()
        return { name = "Alliance Camp", reaction = 5, currentStanding = 4000, currentReactionThreshold = 3000, nextReactionThreshold = 9000 }
    end })
    SetG("C_CurrencyInfo", { GetCurrencyInfo = function() return { quantity = 120 } end })
    SetG("UnitFactionGroup", function() return "Alliance" end)
    SetG("UnitLevel", function() return 60 end)
    if opts.quests then
        local titles = { [100360] = "You're Hired!", [100362] = "Special Deliveries" }
        SetG("C_QuestLog", {
            IsQuestFlaggedCompleted = function(id) return id == 98247 end,
            IsOnQuest = function() return false end,
            GetTitleForQuestID = function(id) return opts.quests == "titles" and titles[id] and titles[id] .. " (client)" or nil end,
        })
    end
    local usable = opts.usable ~= false
    local function Price(_, id) return 20000 + (id % 17) * 1500 end
    local api = {}
    if usable then api.GetAuctionPriceByItemID = Price end
    if usable and not opts.noList then
        api.ConvertToSearchString = function(_, t) return t.searchString end
        api.CreateShoppingList = function() end
    end
    local day0 = time({ year = 2020, month = 1, day = 1, hour = 0 })
    local today = math.floor((NOW - day0) / 86400)
    SetG("TSM_API", opts.tsm or nil)
    SetG("TSMAPI_FOUR", nil)
    SetG("Auctionator", opts.auctionator ~= false and {
        API = { v1 = api },
        Database = { GetPriceHistory = function(_, key)
            local id, rows = tonumber(key), {}
            for d = 1, 10 do rows[d] = { rawDay = today - d, minSeen = math.floor(Price(nil, id) * (id % 2 == 0 and 0.7 or 1.25)) } end
            return rows
        end },
    } or nil)

    ns.IS_FOREVER = true
    addon("Data/Writs.lua"); addon("Data/WaylaidCrates.lua")
    for _, f in ipairs({ "WritCrateSearch", "WritCrateQuests", "WritCrateState", "WritCrateDepth", "WritCrateHistory" }) do addon("Features/WritCrate/" .. f .. ".lua") end
    for _, f in ipairs(PLAN) do addon("Features/WritCrate/" .. f .. ".lua") end
    for _, f in ipairs(PAGE) do addon("Features/WritCrate/UI/" .. f .. ".lua") end
    local P = ns.WritPlanner
    local spec, slash
    local printed = {}
    if opts.feature then
        ns.RegisterFeature = function(s) spec = s end
        ns.RegisterSlashCommand = function(_, fn) slash = fn end
        local print = ns.Print
        ns.Print = function(msg) printed[#printed + 1] = msg; return print(msg) end
        addon("Features/WritCrate/WritCrateUse.lua")
        addon("Features/WritCrate/WritCratePlanner.lua")
    end

    local queue = { cancelled = false, cleared = 0 }
    function queue:Run(ids, progress, done)
        self.pending = { ids = ids, progress = progress, done = done }
        self.cancelled = false
    end
    function queue:Cancel()
        self.cancelled = true
        self.pending = nil
    end
    function queue:Clear() self.cleared = self.cleared + 1 end
    function queue:OnEvent() end
    function queue.Finish()
        local run = queue.pending
        queue.pending = nil
        run.done({}, false)
    end
    P.depth.queue = queue

    local fx = { ns = ns, env = env, errors = errors, hubfx = hubfx, skinned = opts.skinned == true, P = P, queue = queue, settings = settings,
        charData = charData, printed = printed }
    if opts.feature then
        fx.spec = spec
        function fx.Enable(keepQueue)
            spec.enable()
            if not keepQueue then P.depth.queue = queue end
            fx.slash = slash
        end
    end
    local build = ns.WritPage.CreatePage
    ns.WritPage.CreatePage = function(...)
        fx.win = build(...)
        return fx.win
    end
    if opts.helpers and spec then ns.Hub.AddFeature(spec) end
    hubfx.Other()
    if opts.reputation then
        ns.Hub.RegisterSection({ id = "reputation", group = "track", order = 10, title = "Reputation",
            build = function(host) return CreateFrame("Frame", nil, host) end,
            show = function(_, target) fx.repTarget = target end }, nil)
    end
    function fx.Open(id)
        if id and id ~= "writs" then
            if P.Window() then P.Window():Hide() end
            hubfx.Open(id)
        elseif usable then
            P.OpenWindow(false)
            fx.hub = P.Window()
        else
            fx.win = fx.win or ns.WritPage.CreatePage(UIParent, 800, 470)
            ns.WritPage.Show(fx.win)
            fx.hub = fx.win
        end
        env.RunTimers()
        return fx.hub
    end
    function fx.Type(text) fx.win.controls.box:SetText(text) end
    function fx.Search(text)
        if text then fx.Type(text) end
        P.Search()
    end
    function fx.Complete()
        for _ = 1, 6 do
            if not queue.pending then break end
            queue.Finish()
        end
    end
    function fx.Pick(i) P.Pick(i) end
    function fx.Done()
        eq(#errors, 0, "writs_page_fixture: errors under the hub's error handler: " .. tostring(errors[1]))
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    if opts.noOpen then return fx end
    if opts.ahOpen ~= false and usable then P.OnAHOpened() end
    fx.Open()
    return fx
end
