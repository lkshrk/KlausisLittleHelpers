local _, ns = ...

local L = {}
ns.RepTrackerLogic = L

local CAPTURES = { s = "(.-)", d = "(%d[%d%.,]*)" }
local TEMPLATES = {
    { "FACTION_STANDING_INCREASED_ACH_BONUS", 1 },
    { "FACTION_STANDING_INCREASED_BONUS", 1 },
    { "FACTION_STANDING_INCREASED", 1 },
    { "FACTION_STANDING_DECREASED", -1 },
}
local MIN_SECONDS = 60
local MAX_ETA_HOURS = 999

local function secret(value)
    return _G.issecretvalue ~= nil and _G.issecretvalue(value)
end

local function number(value)
    if secret(value) or type(value) ~= "number" then return nil end
    return value
end

function L.ParseFactionMessage(text, strings)
    if type(text) ~= "string" or secret(text) or type(strings) ~= "table" then return end
    for _, entry in ipairs(TEMPLATES) do
        local template = strings[entry[1]]
        if type(template) == "string" and template ~= "" then
            local name, amount = ns.GlobalPatterns.Match(text, template, CAPTURES)
            local value = amount and tonumber((amount:gsub("[,%.]", "")))
            if name and value then return name, value * entry[2] end
        end
    end
end

function L.Remaining(data)
    local standing = number(data and data.currentStanding)
    if not standing then return 0, 0 end
    local nextThreshold = number(data.nextReactionThreshold)
    local toNext = nextThreshold and math.max(0, nextThreshold - standing) or 0
    return toNext, math.max(0, ns.Reputation.EXALTED - standing)
end

function L.Rate(gain, seconds)
    gain, seconds = number(gain), number(seconds)
    if not gain or not seconds or seconds < MIN_SECONDS or gain <= 0 then return end
    return gain / (seconds / 3600)
end

function L.RecentGain(samples, now, window)
    local gain = 0
    for _, sample in ipairs(samples or {}) do
        if sample[1] > now - window then gain = gain + sample[2] end
    end
    return gain
end

function L.RecentRate(samples, now, window)
    return L.Rate(L.RecentGain(samples, now, window), math.min(window, now))
end

function L.ItemRate(gain, turnInGain, lootedValue, seconds)
    gain, turnInGain, lootedValue = number(gain or 0), number(turnInGain or 0), number(lootedValue or 0)
    if not gain or not turnInGain or not lootedValue then return end
    return L.Rate(gain - turnInGain + lootedValue, seconds)
end

function L.Eta(remaining, value, perHour)
    remaining, value, perHour = number(remaining), number(value), number(perHour)
    if not remaining or not value or not perHour or perHour <= 0 then return end
    return math.max(0, remaining - value) / perHour * 3600
end

function L.FormatEta(seconds)
    if seconds == nil then return "-" end
    if seconds <= 0 then return "now" end
    if seconds > MAX_ETA_HOURS * 3600 then return "> " .. MAX_ETA_HOURS .. "h" end
    local minutes = math.ceil(seconds / 60)
    if minutes < 60 then return minutes .. "m" end
    return string.format("%dh %02dm", math.floor(minutes / 60), minutes % 60)
end

function L.Plausible(observed, base)
    observed, base = number(observed), number(base)
    return observed ~= nil and base ~= nil and observed > 0 and math.abs(observed - base) <= base * 0.5
end

function L.BankState(seen, seenThisLogin)
    if seen == nil then return "unknown" end
    return seenThisLogin and "fresh" or "stale"
end

function L.BankAge(seen, nowEpoch)
    seen, nowEpoch = number(seen), number(nowEpoch)
    if not seen or not nowEpoch then return end
    local age = math.max(0, nowEpoch - seen)
    if age < 3600 then return math.max(1, math.floor(age / 60)) .. " min ago" end
    if age < 48 * 3600 then return math.floor(age / 3600) .. " h ago" end
    return math.floor(age / 86400) .. " days ago"
end
