local _, ns = ...

local L = {}
ns.FarmLogic = L

function L.NewSession(kind, areaKey, now)
    return { kind = kind, areaKey = areaKey, started = now, lastCast = now, attempts = 0, gold = 0, items = {},
        seen = {}, areas = { [areaKey or ""] = true } }
end

local function record(target, loot, sign)
    target.attempts = (target.attempts or 0) + sign * (loot.sources or 0)
    target.items = target.items or {}
    for _, slot in ipairs(loot.slots or {}) do
        local item = target.items[slot.itemID] or { count = 0, drops = 0 }
        target.items[slot.itemID] = item
        item.count = (item.count or 0) + sign * (slot.quantity or 0)
        item.drops = (item.drops or 0) + sign * (slot.sources or 0)
        item.name = slot.name or item.name
        item.quality = slot.quality or item.quality
        if item.count <= 0 then target.items[slot.itemID] = nil end
    end
end

function L.Record(session, area, loot)
    record(session, loot, 1)
    record(area, loot, 1)
end

function L.Unrecord(session, area, loot)
    record(session, loot, -1)
    record(area, loot, -1)
end

function L.AddGold(session, area, copper)
    session.gold = (session.gold or 0) + copper
    area.gold = (area.gold or 0) + copper
end

function L.FishingEnds(session, now, subzoneKey, idleMinutes)
    return session.areaKey ~= subzoneKey or now - session.lastCast >= idleMinutes * 60
end

local function totalItems(items)
    local total = 0
    for _, item in pairs(items or {}) do total = total + (item.count or 0) end
    return total
end

function L.ItemTotal(session)
    return totalItems(session.items)
end

--- The history of every area a session visited, as one.
function L.Combine(keys, areas)
    local only = next(keys)
    if next(keys, only) == nil then return areas[only] or {} end
    local out = { seconds = 0, attempts = 0, gold = 0, failed = 0, items = {} }
    for key in pairs(keys) do
        local area = areas[key] or {}
        for _, field in ipairs({ "seconds", "attempts", "gold", "failed" }) do out[field] = out[field] + (area[field] or 0) end
        for id, item in pairs(area.items or {}) do
            local sum = out.items[id] or { count = 0, drops = 0 }
            out.items[id] = sum
            sum.count, sum.drops = sum.count + (item.count or 0), sum.drops + (item.drops or 0)
            sum.name, sum.quality = item.name or sum.name, item.quality or sum.quality
        end
    end
    return out
end

local function percent(value, total)
    if total == 0 then return 0 end
    return value * 100 / total
end

function L.Rows(session, area)
    local rows = {}
    local fishing = session.kind == "fish"
    local sTotal = fishing and totalItems(session.items) or (session.attempts or 0)
    local aTotal = fishing and totalItems(area.items) or (area.attempts or 0)
    for id, item in pairs(area.items or {}) do
        local s = (session.items or {})[id] or {}
        local sCount, aCount = s.count or 0, item.count or 0
        rows[#rows + 1] = { itemID = id, name = item.name or s.name or "", quality = item.quality or s.quality or 0,
            sCount = sCount, sPct = percent(fishing and sCount or (s.drops or 0), sTotal),
            aCount = aCount, aPct = percent(fishing and aCount or (item.drops or 0), aTotal) }
    end
    table.sort(rows, function(a, b)
        if a.quality ~= b.quality then return a.quality > b.quality end
        if a.sCount ~= b.sCount then return a.sCount > b.sCount end
        if a.aCount ~= b.aCount then return a.aCount > b.aCount end
        if a.name ~= b.name then return a.name < b.name end
        return a.itemID < b.itemID
    end)
    return rows
end

function L.Clock(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    return string.format("%02d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
end

function L.Reserve(text)
    return (tostring(text):gsub("%d", "0"))
end

function L.SessionLine(label, session, all)
    local value = (all == nil or all == session) and session or (session .. " (" .. all .. ")")
    local tooltip = { { label, "gold" }, { "This session: " .. session, "white" } }
    if all ~= nil then tooltip[3] = { "All time: " .. all, "white" } end
    return { label = label .. ":", value = value, tooltip = tooltip }
end

function L.ElapsedLine(session, all)
    local line = L.SessionLine("Elapsed", L.Clock(session), all and L.Clock(all))
    line.reserve = L.Reserve(line.value)
    return line
end

function L.Lines(view)
    local lines = {}
    local function add(label, value, color) lines[#lines + 1] = { label = label .. ":", value = value, color = color } end
    if view.kind == "fish" and view.skill then
        add("Skill", string.format("%d%+d", view.skill.rank or 0, view.skill.modifier or 0), "green")
    end
    lines[#lines + 1] = L.ElapsedLine(view.sSeconds, view.aSeconds or 0)
    if view.kind == "farm" then
        lines[#lines + 1] = L.SessionLine("Gold", ns.UI.FormatMoney(view.sGold or 0), ns.UI.FormatMoney(view.aGold or 0))
    end
    if view.kind == "fish" then
        lines[#lines + 1] = L.SessionLine("Failed", ns.Numbers.Format(view.sFailed or 0), ns.Numbers.Format(view.aFailed or 0))
    end
    lines[#lines + 1] = L.SessionLine("Totals", ns.Numbers.Format(view.sTotal or 0), ns.Numbers.Format(view.aTotal or 0))
    local percents = view.showPercent ~= false
    for _, row in ipairs(view.rows or {}) do
        local colour = _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[row.quality]
        local hex = colour and colour.hex or "|cffffffff"
        local cells = { "(", ns.Numbers.Format(row.sCount) }
        if percents then cells[#cells + 1] = " : "; cells[#cells + 1] = ns.Numbers.Decimal(row.sPct, 1) .. "%" end
        cells[#cells + 1] = ", "
        cells[#cells + 1] = ns.Numbers.Format(row.aCount)
        if percents then cells[#cells + 1] = " : "; cells[#cells + 1] = ns.Numbers.Decimal(row.aPct, 1) .. "%" end
        cells[#cells + 1] = ")"
        lines[#lines + 1] = { name = hex .. row.name .. "|r", cells = cells }
    end
    return lines
end

local FISH_FAILURES = { "ERR_FISH_ESCAPED", "ERR_FISH_NOT_HOOKED" }

local function Plain(value, secret)
    return not (secret and secret(value)) and type(value) == "string"
end

function L.FishFailed(session, message, now, strings, secret)
    if not (session and session.kind == "fish" and not session.paused and session.castPending) then return false end
    if not Plain(message, secret) or (session.castStopped and now - session.castStopped > 2) then return false end
    for _, key in ipairs(FISH_FAILURES) do
        if Plain(strings[key], secret) and message == strings[key] then return true end
    end
    return false
end

local GP = ns.GlobalPatterns

local COINS = { { "GOLD_AMOUNT", 10000 }, { "SILVER_AMOUNT", 100 }, { "COPPER_AMOUNT", 1 } }
local OWN_MONEY = { "YOU_LOOT_MONEY_GUILD", "LOOT_MONEY_SPLIT_GUILD", "YOU_LOOT_MONEY", "LOOT_MONEY_SPLIT" }

function L.Copper(text, strings)
    local total, found = 0, false
    for _, coin in ipairs(COINS) do
        local template = strings[coin[1]]
        if type(template) == "string" then
            for _, p in ipairs(GP.Patterns(template, "(%d[%d%.,]*)")) do
                local digits = text:match(p)
                if digits then
                    total, found = total + (tonumber((digits:gsub("%D", ""))) or 0) * coin[2], true
                    break
                end
            end
        end
    end
    if found then return total end
end

function L.LootMoney(text, strings)
    if type(text) ~= "string" then return end
    if GP.Match(text, strings.LOOT_MONEY, "(.-)") then return end
    for _, key in ipairs(OWN_MONEY) do
        local amount = GP.Match(text, strings[key], "(.-)")
        if amount then return L.Copper(amount, strings) end
    end
end
