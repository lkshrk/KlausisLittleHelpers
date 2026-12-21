addon("Features/CraftDemand/DemandConfig.lua")
local C = ns.CraftDemand.Config

local function Profile(key, label, profit, gold)
    local p = C.profiles[key]
    eq(p.label, label); eq(p.profit, profit, key); eq(p.gold, gold, key)
    local n = 0
    for _ in pairs(p) do n = n + 1 end
    eq(n, 3, key .. " holds a label and two source names only")
end
Profile("high", "High volume", "hvprofit", "hvgold")
Profile("regular", "Regular", "regprofit", "reggold")
Profile("premium", "Premium", "premprofit", "premgold")
local top, profiles = 0, 0
for _ in pairs(C) do top = top + 1 end
for _ in pairs(C.profiles) do profiles = profiles + 1 end
eq(top, 1, "profiles only: no threshold, rate or factor"); eq(profiles, 3)

local FILES = { "DemandConfig", "DemandStrings", "DemandCooldown", "DemandFormat", "DemandRemaining", "DemandMaterials", "DemandLogic", "DemandState", "DemandTsm", "DemandCatalog", "DemandStore", "DemandScan", "DemandTooltip",
    "DemandView", "UI/TeachTool", "UI/SearchHead", "UI/RecipeList", "UI/Page", "CraftDemand" }
local FIELDS = { "minSaleRate", "minSoldPerDay", "minROI", "minProfit", "postCap", "marketShare", "cooldowns", "postDays",
    "depositRate", "priceWarnRatio" }
local MEASURES = { "saleRate", "soldPerDay", "gold", "profit", "cost", "loss" }
local ALLOWED = { ["0.5"] = "rounding" }

local function Stray(source)
    local found = {}
    local code = source:gsub('"[^"\n]*"', '""')
    for literal in code:gmatch("%f[%w_.]%d+%.%d+%f[^%w_.]") do
        if not ALLOWED[literal] then found[#found + 1] = literal end
    end
    for _, field in ipairs(FIELDS) do
        if code:find("%f[%w_]" .. field .. "%f[^%w_]") then found[#found + 1] = field end
    end
    for _, measure in ipairs(MEASURES) do
        local name = "%f[%w_]" .. measure .. "%f[^%w_]"
        if code:find(name .. "%s*[<>]=?%s*[%d%-]") or code:find(name .. "%s*[~=]=%s*%d") then
            found[#found + 1] = measure .. " compared with a number"
        end
        if code:find(name .. "%s*[%*%+%^]") or code:find("[%*%+%^]%s*[%w_.]*" .. name) then
            found[#found + 1] = measure .. " in arithmetic"
        end
    end
    return found
end

local EXCEPTIONS = {
    DemandCooldown = { "profit in arithmetic", "a cooldown is recipe data TSM cannot see: gold a day is capped at profit x crafts a day" },
}
for _, name in ipairs(FILES) do
    local file = assert(io.open("Features/CraftDemand/" .. name .. ".lua"))
    local source = file:read("*a")
    file:close()
    local found = Stray(source)
    local allowed = EXCEPTIONS[name]
    if allowed then
        eq(table.concat(found, ", "), allowed[1], name .. ".lua holds exactly its one listed formula (" .. allowed[2] .. ")")
        local _, uses = source:gsub("%f[%w_]profit%f[^%w_]", "")
        eq(uses, 2, name .. ".lua names the profit once as a parameter and once in the cap")
    else
        eq(#found, 0, name .. ".lua holds a gate or formula: " .. table.concat(found, ", "))
    end
end
eq(#Stray("return math.max(1, math.floor(profit * quantity * C.DAY / seconds + 0.5))"), 1, "seeded: the cap formula in any other file fails")
eq(#Stray("if e.saleRate < 0.30 then end"), 2, "seeded: a literal gate and its comparison")
eq(#Stray("if e.soldPerDay >= 5 then end"), 1, "seeded: a whole-number gate")
eq(#Stray("local units = e.saleRate * cap"), 1, "seeded: arithmetic on the sale rate")
eq(#Stray("local day = 2 * e.soldPerDay"), 1, "seeded: arithmetic on sold a day")
eq(#Stray("local day = e.profit * units"), 1, "seeded: a gold a day formula")
eq(#Stray("if e.profit < 10000 then end"), 1, "seeded: a profit gate")
eq(#Stray("p.depositRate = x"), 1, "seeded: a removed config field")
eq(#Stray("if e.loss > 5000 then end"), 1, "seeded: a loss gate")
eq(#Stray("local net = e.loss * units"), 1, "seeded: arithmetic on the loss")
eq(#Stray("return e.profit or e.loss and 0 - e.loss or nil"), 0, "showing a loss TSM returned with its sign is no formula")
eq(#Stray("local share = 0.2"), 1, "seeded: a fraction")
eq(#Stray("return function(a, b) return a >= b end"), 0, "comparing two values TSM returned, by the operator of the user's own gate, is no threshold")
eq(#Stray('local s = "0.3 * dbregionsalerate" local n = math.floor(v + 0.5) local t = e.gold and 1 or e.profit'), 0,
    "strings, rounding and presence checks are not flagged")
