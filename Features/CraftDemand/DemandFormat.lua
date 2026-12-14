local _, ns = ...

ns.CraftDemand = ns.CraftDemand or {}
local D = ns.CraftDemand
local F = {}
D.Format = F

F.NONE = "-"
F.COINS = { g = "ffd70a", s = "c7c7cf", c = "eda55f" }

local MINUTE, HOUR, DAY_HOURS, LONG_HOURS = 60, 3600, 24, 48

local function Round(v)
    return math.floor(v + 0.5)
end

local function Split(amount)
    local c = Round(math.abs(amount))
    return amount < 0 and c > 0 and "-" or "", c
end

function F.Money(amount)
    local sign, c = Split(amount)
    if c < 100 then return ("%s%dc"):format(sign, c) end
    local silver = Round(c / 100)
    if silver < 100 then return ("%s%ds"):format(sign, silver) end
    local tenths = Round(c / 1000)
    if tenths < 1000 then return ("%s%d.%dg"):format(sign, math.floor(tenths / 10), tenths % 10) end
    return ("%s%dg"):format(sign, Round(c / 10000))
end

local function Part(n, unit, hex)
    local digits = hex and ("|cff%s%d|r"):format(hex, n) or tostring(n)
    return ("%s|cff%s%s|r"):format(digits, F.COINS[unit], unit)
end

function F.Coins(amount, hex)
    local sign, c = Split(amount)
    local parts = {}
    if c >= 10000 then
        local silver = Round(c / 100)
        parts[1] = Part(math.floor(silver / 100), "g", hex)
        if silver % 100 > 0 then parts[2] = Part(silver % 100, "s", hex) end
    elseif c >= 100 then
        parts[1] = Part(math.floor(c / 100), "s", hex)
        if c % 100 > 0 then parts[2] = Part(c % 100, "c", hex) end
    else
        parts[1] = Part(c, "c", hex)
    end
    return sign .. table.concat(parts, " ")
end

function F.Percent(v)
    return ("%d%%"):format(Round(100 * v))
end

function F.Count(v)
    if v >= 10 then return ("%d"):format(Round(v)) end
    if v * 10 < 1 then return "<0.1" end
    return (("%.1f"):format(v):gsub("%.0$", ""))
end

function F.Ago(seconds)
    local s = type(seconds) == "number" and seconds or 0
    if s < 60 then return "just now" end
    if s < 3600 then return ("%d min ago"):format(math.floor(s / 60)) end
    if s < 86400 then return ("%dh ago"):format(math.floor(s / 3600)) end
    local days = math.floor(s / 86400)
    return days == 1 and "1 day ago" or ("%d days ago"):format(days)
end

function F.Stamp(at)
    if type(_G.date) ~= "function" or type(at) ~= "number" then return nil end
    local ok, text = pcall(_G.date, "%Y-%m-%d %H:%M", at)
    return ok and type(text) == "string" and text or nil
end

function F.Duration(seconds)
    local hours = Round(seconds / HOUR)
    if hours < LONG_HOURS then return hours .. "h" end
    return ("%dd %dh"):format(math.floor(hours / DAY_HOURS), hours % DAY_HOURS)
end

function F.Left(seconds)
    if seconds < HOUR then return math.max(1, math.ceil(seconds / MINUTE)) .. " min" end
    return F.Duration(seconds)
end
