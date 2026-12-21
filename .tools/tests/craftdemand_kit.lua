local K = {}

K.FILES = { "DemandConfig", "DemandStrings", "DemandCooldown", "DemandFormat", "DemandRemaining", "DemandMaterials", "DemandLogic", "DemandState", "DemandTsm", "DemandCatalog", "DemandStore", "DemandScan", "DemandTooltip",
    "DemandView", "UI/TeachTool", "UI/SearchHead", "UI/RecipeList", "UI/Page", "CraftDemand" }

local ALIASES = { cost = "crafting", rate = "dbregionsalerate * 1000", sold = "dbregionsoldperday * 1000" }
local SCALED = { rate = true, sold = true }

local function Arith(text)
    if not text:match("^[%d%.%s%+%-%*/%(%)]+$") or not text:match("%d") then return nil end
    local fn = loadstring("return " .. text)
    local ok, v = pcall(fn)
    return ok and type(v) == "number" and v or nil
end

local function Number(v)
    return v == math.floor(v) and ("%d"):format(v) or tostring(v)
end

-- Folds KLH's material texts into numbers so a fake answers by the plain text: "(2 * matprice(i:20))" -> "600".
function K.Fold(source, items)
    local text = source:gsub("(%a+)%(i:(%d+)%)", function(word, id)
        local entry = items and items[tonumber(id)]
        local v = entry and entry[word]
        return type(v) == "number" and Number(v) or nil
    end)
    local changed = true
    while changed do
        changed = false
        text = text:gsub("min%(([^()]*)%)", function(args)
            local least
            for part in args:gmatch("[^,]+") do
                local v = Arith(part)
                if not v then return nil end
                least = least and math.min(least, v) or v
            end
            changed = true
            return Number(least)
        end)
        text = text:gsub("([%w_]?)(%([^()]*%))", function(before, group)
            if before ~= "" then return nil end
            local v = Arith(group)
            if not v then return nil end
            changed = true
            return Number(v)
        end)
    end
    return text
end

function K.Tsm(items, opts)
    opts = opts or {}
    local api = { asked = {}, validated = {}, items = items, invalid = opts.invalid or {} }
    function api.GetCustomPriceValue(source, item)
        api.asked[#api.asked + 1] = source .. "|" .. tostring(item)
        source = K.Fold(source, api.items)
        local folded = Arith(source)
        if folded then return folded end
        local id = tonumber(tostring(item):match("^i:(%d+)$"))
        local entry = id and api.items[id]
        if not entry then return nil, "no value" end
        if entry.error then error("tsm error") end
        if api.invalid[source] then return nil, "invalid" end
        for field, alias in pairs(ALIASES) do
            if source == alias and entry[field] ~= nil then return SCALED[field] and entry[field] * 1000 or entry[field] end
        end
        if entry[source] == nil and api.eval then return api.eval(source, id) end
        return entry[source]
    end
    function api.IsCustomPriceValid(source)
        api.validated[#api.validated + 1] = source
        if api.invalid[source] or source:find("broken", 1, true) then return false, "invalid" end
        return true
    end
    return api
end

function K.Items()
    return {
        [2] = { cost = 100000, rate = 0.5, sold = 20, hvprofit = 310000, regprofit = 300000, premprofit = 300000,
            hvgold = 1200000, reggold = 300000, premgold = 150000 },
        [3] = { cost = 100000, rate = 0.5, sold = 20, hvprofit = 82000, regprofit = 80000, premprofit = 80000,
            hvgold = 320000, reggold = 80000 },
        [4] = { cost = 20000, rate = 0.25, sold = 2.5, hvprofit = 5200, regprofit = 5000, premprofit = 5000, hvgold = 20000 },
        [5] = { cost = 50000, rate = 0.5, sold = 20 },
        [6] = {},
    }
end

function K.Recipes()
    local data = { professions = { [197] = "Tailoring", [171] = "Alchemy" }, byItem = {}, list = {
        { 102, 197, 2, 1, "Best", { 20, 2 } },
        { 103, 197, 3, 1, "Good", { 20, 1 } },
        { 104, 171, 4, 1, "Miss", { 21, 1 } },
        { 105, 171, 5, 1, "Loss", { 21, 2 }, 7200 },
        { 106, 171, 6, 1, "Gap", { 22, 1 } },
    } }
    for i, row in ipairs(data.list) do
        data.byItem[row[3]] = data.byItem[row[3]] or {}
        table.insert(data.byItem[row[3]], i)
    end
    return data
end

function K.Entries(list)
    local out = {}
    for i, row in ipairs(list) do out[i] = { item = row[2], name = row[1], profession = row[3] or 197, recipes = row[4] } end
    return out
end

function K.Reader(items, invalid)
    local api = K.Tsm(items, { invalid = invalid })
    return {
        api = api,
        value = function(source, id) return (api.GetCustomPriceValue(source, "i:" .. id)) end,
        valid = function(source) return (api.IsCustomPriceValid(source)) end,
    }
end

function K.Build(opts)
    opts = opts or {}
    local fx = { printed = {}, char = {}, settings = opts.settings or {}, commands = {}, colors = {}, timers = {}, toggles = {},
        refreshes = 0, now = 100 }
    local defaults = {}
    ns.Print = function(s) fx.printed[#fx.printed + 1] = tostring(s) end
    ns.CharData = function(key)
        fx.char[key] = fx.char[key] or {}
        return fx.char[key]
    end
    ns.GetSettings = function() return setmetatable(fx.settings, { __index = defaults }) end
    ns.RegisterSlashCommand = function(name, fn) fx.commands[name] = fn end
    ns.RegisterFeature = function(spec) fx.spec = spec end
    ns.Hub = {
        Toggle = function(id) fx.toggles[#fx.toggles + 1] = id end,
        Refresh = function() fx.refreshes = fx.refreshes + 1 end,
        Current = function() return fx.current end,
        IsShown = function() return fx.current ~= nil end,
    }
    ns.UI = {
        Style = { SEP = " - ", Color = function(name)
            fx.colors[#fx.colors + 1] = name
            return 1, 1, 1
        end },
        Plural = function(n, one, many) return n == 1 and one or many:format(n) end,
    }
    ns.Data = ns.Data or {}
    ns.Data.Recipes = opts.recipes or K.Recipes()
    fx.restore = K.Globals({
        C_Timer = { After = function(_, fn) fx.timers[#fx.timers + 1] = fn end },
        GetTime = function() return fx.now end,
        TSM_API = opts.tsm or false, TSMAPI_FOUR = false, TradeSkillMasterDB = opts.db or false,
        geterrorhandler = function() return function(e) fx.errors = fx.errors or {}; fx.errors[#fx.errors + 1] = tostring(e) end end,
    })
    for _, name in ipairs(K.FILES) do addon("Features/CraftDemand/" .. name .. ".lua") end
    for k, v in pairs(fx.spec.defaults) do defaults[k] = v end
    fx.D = ns.CraftDemand
    function fx.Step()
        local list = fx.timers
        fx.timers = {}
        for _, fn in ipairs(list) do fn() end
        return #list
    end
    function fx.Run()
        local n = 0
        while fx.Step() > 0 do n = n + 1 end
        return n
    end
    function fx.Printed(text)
        local n = 0
        for _, line in ipairs(fx.printed) do if line:find(text, 1, true) then n = n + 1 end end
        return n
    end
    return fx
end

function K.Tip(owner)
    local tip = { lines = {}, shows = 0 }
    function tip:AddLine(text)
        self.lines[#self.lines + 1] = text
        _G["KLHTestTipTextLeft" .. #self.lines] = { GetText = function() return text end }
    end
    function tip:AddDoubleLine(left, right, ...)
        self:AddLine(left)
        self.lines[#self.lines] = left .. " = " .. tostring(right)
        self.doubles = (self.doubles or 0) + 1
        self.colors = select("#", ...)
    end
    function tip:Show() self.shows = self.shows + 1 end
    function tip:GetName() return "KLHTestTip" end
    function tip:NumLines() return #self.lines end
    function tip:GetOwner() return self.owner end
    function tip:Clear() self.lines = {} end
    function tip:Text() return table.concat(self.lines, "\n") end
    tip.owner = owner
    return tip
end

function K.Flat(lines)
    local out = {}
    for i, line in ipairs(lines) do
        local right = {}
        for k, seg in ipairs(line.right) do
            right[k] = (seg.coins and "$" .. seg.coins or seg.text) .. (seg.color and "[" .. seg.color .. "]" or "")
        end
        out[i] = line.left .. " = " .. table.concat(right)
    end
    return out
end

function K.Globals(values)
    local saved = {}
    for k, v in pairs(values) do
        saved[k] = rawget(_G, k)
        _G[k] = v or nil
    end
    return function()
        for k in pairs(values) do _G[k] = saved[k] end
    end
end

return K
