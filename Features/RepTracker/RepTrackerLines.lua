local _, ns = ...

local Lines = {}
ns.RepTrackerLines = Lines

local MAX_ALSO = 2
local HEADER = { "Looted", "Held", "Need", "Rep" }

local function fmt(n)
    return ns.UI.FormatNumber(n or 0)
end

local function rateText(rate)
    return rate and fmt(rate) or "-"
end

local function itemsOf(turnIns, itemID)
    local found = {}
    for _, t in ipairs(turnIns or {}) do
        for _, item in ipairs(t.items) do
            if item[1] == itemID then found[#found + 1] = t end
        end
    end
    return found
end

local function itemName(m, itemID)
    local info = (m.itemNames or {})[itemID] or {}
    return info.name or ("Item " .. itemID)
end

local function moreFor(m, itemID, standing)
    local more
    for _, t in ipairs(itemsOf(m.turnIns, itemID)) do
        if not t.unknown and ns.RepTrackerTurnIns.Allowed(t, standing, m.observed) then
            for _, item in ipairs(t.items) do
                local n = item[1] == itemID and item[2] - ((m.left or {})[itemID] or 0)
                if n and n > 0 and (not more or n < more) then more = n end
            end
        end
    end
    return more
end

local function repCell(m, itemID, exalted, standing)
    if exalted then return "capped", "grey" end
    local allowed, known, needs = false, false, nil
    for _, t in ipairs(itemsOf(m.turnIns, itemID)) do
        if ns.RepTrackerTurnIns.Allowed(t, standing, m.observed) then
            allowed = true
            if not t.unknown then known = true end
        elseif standing and t.minRep and standing < t.minRep and (not needs or t.minRep < needs) then
            needs = t.minRep
        end
    end
    if not allowed then
        if needs then return "locked", "grey", "Needs " .. ns.Reputation.StandingLabel(needs) .. "." end
        return "capped", "grey"
    end
    if not known then return "?", "grey", "Turn-in count not known yet." end
    local rep = m.perItem and m.perItem[itemID] or 0
    if rep > 0 then return "+" .. fmt(rep), "green", "+" .. fmt(rep) .. " " .. m.name .. " when turned in", "white" end
    local more = moreFor(m, itemID, standing)
    if more then return "-", "grey", fmt(more) .. " more for a turn-in." end
    return "-", "grey", "Needs the other items of a turn-in."
end

local function capLabel(cap)
    local st = ns.Reputation.Standing(nil, cap)
    if st.cur == 0 then return st.label end
    return st.label .. " " .. fmt(st.cur)
end

local function needCell(m, itemID, exalted, short, options)
    if exalted or short <= 0 then return "-", "grey" end
    local best, capped
    for _, option in ipairs(options) do
        local n, isCapped = ns.RepTrackerTurnIns.Need(option, short, m.left, itemID)
        if n and not isCapped and (not best or n < best) then best = n end
        if n and isCapped and (not capped or option.room > capped.room) then capped = { n = n, room = option.room, cap = option.cap } end
    end
    if best then return fmt(best) end
    if capped then return fmt(capped.n), nil, "Need counts up to the cap at " .. capLabel(capped.cap) .. "." end
    return "-", "grey"
end

local function qualityHex(quality)
    local colour = _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[quality]
    return colour and colour.hex or "|cffffffff"
end

local function itemRows(m, exalted, standing, standingLabel, short, options)
    local rows = {}
    local mark = (m.bankState == "unknown" or m.bankState == "stale") and "*" or ""
    for itemID in pairs(ns.RepTrackerTurnIns.ItemIDs(m.turnIns)) do
        local looted, held = (m.looted or {})[itemID] or 0, (m.held or {})[itemID] or 0
        if looted > 0 or held > 0 then
            local info = (m.itemNames or {})[itemID] or {}
            local name = itemName(m, itemID)
            local cell, color, detail, detailColor = repCell(m, itemID, exalted, standing)
            local need, needColor, needNote = needCell(m, itemID, exalted, short, options)
            rows[#rows + 1] = {
                itemID = itemID,
                sortName = name,
                name = qualityHex(info.quality) .. name .. "|r",
                cells = { fmt(looted), fmt(held) .. mark, need, cell },
                colors = { [3] = needColor, [4] = color },
                tooltip = {
                    { fmt(looted) .. " looted this session", "white" },
                    { fmt(m.allLooted and m.allLooted[itemID] or looted) .. " looted all time", "white" },
                    { fmt(held) .. " in your bags and bank", "white" },
                    { detail or ("No reputation at " .. standingLabel .. "."), detailColor or "grey" },
                },
            }
            if needNote then rows[#rows].tooltip[5] = { needNote, "grey" } end
        end
    end
    table.sort(rows, function(a, b)
        if a.sortName ~= b.sortName then return a.sortName < b.sortName end
        return a.itemID < b.itemID
    end)
    return rows
end

local function etaText(m, remaining, value, rate)
    local L = ns.RepTrackerLogic
    if m.hasTurnIns and remaining > 0 and value >= remaining then return "now with turn-ins", "green" end
    if not rate then return "-", "grey" end
    local text = L.FormatEta(L.Eta(remaining, 0, rate))
    if m.hasTurnIns and value > 0 then
        local withItems = L.FormatEta(L.Eta(remaining, value, rate))
        if withItems ~= text then return text, nil, withItems end
    end
    return text
end

local function dropEta(m, target, remaining, dropRate, pastCap)
    local L = ns.RepTrackerLogic
    local seconds, stop = ns.RepTrackerTurnIns.DropTime(m.turnIns, m.looted, m.elapsed, m.sAfter,
        m.data.currentStanding + remaining, m.observed)
    if not seconds then
        return "-", "grey", { { "To " .. target, "gold" }, { "Turn-ins stop at " .. capLabel(stop) .. ".", "white" } }
    end
    local text = L.FormatEta(seconds)
    return text .. " items only", nil, {
        { "To " .. target, "gold" }, { text, "white" },
        { "From turn-in items looted this session: " .. fmt(dropRate) .. " rep/hour.", "grey" },
        { pastCap and ("Kills stop giving reputation at " .. capLabel(m.killCap) .. ".")
            or ("No reputation from kills in the last " .. (m.recentMinutes or 10) .. " minutes."), "grey" },
    }
end

local function withItemsLine(text)
    return { label = "with turn-ins", value = text, color = "green", indent = true, labelColor = "grey", tooltip = {
        { "With turn-ins", "gold" }, { text, "white" }, { "Counts the rep your held items give when turned in.", "grey" } } }
end

local function setText(m, t)
    local parts = {}
    for i, item in ipairs(t.items) do parts[i] = fmt(item[2]) .. " " .. itemName(m, item[1]) end
    return table.concat(parts, ", ")
end

function Lines.MainItem(m, open)
    if not open then
        open = {}
        for _, t in ipairs(m.turnIns or {}) do open[#open + 1] = { t = t } end
    end
    local best, bestOption
    for _, option in ipairs(open) do
        for _, item in ipairs(option.t.items) do
            local id = item[1]
            local held, looted = m.held[id] or 0, m.looted[id] or 0
            if not best or held > (m.held[best] or 0) or (held == (m.held[best] or 0) and looted > (m.looted[best] or 0)) then
                best, bestOption = id, option
            end
        end
    end
    return best, bestOption
end

local function itemsLine(m, target, toNext, short, options)
    if #options == 0 or short <= 0 then return end
    local T, open = ns.RepTrackerTurnIns, {}
    for _, option in ipairs(options) do
        if not select(2, T.Gives(option, short)) then open[#open + 1] = option end
    end
    local label, value, tooltip
    local lines = {}
    for _, option in ipairs(options) do
        local gives, capped = T.Gives(option, short)
        local n = math.ceil(gives / option.rep)
        local text = fmt(n) .. " x " .. setText(m, option.t) .. " (+" .. fmt(option.rep) .. " each)"
        lines[#lines + 1] = capped and { text .. ", capped at " .. capLabel(option.cap), "grey" } or { text, "white" }
    end
    local itemID, option = Lines.MainItem(m, open)
    if itemID then
        local perSet = 0
        for _, item in ipairs(option.t.items) do if item[1] == itemID then perSet = item[2] end end
        local total = math.ceil(toNext / option.rep) * perSet
        local need = T.Need(option, short, m.left, itemID)
        label, value = "items", fmt(math.max(0, total - need)) .. " / " .. fmt(total)
        tooltip = { { "Items to " .. target, "gold" }, { fmt(need) .. " more " .. itemName(m, itemID), "white" } }
    else
        label, value = "rep", fmt(toNext - short) .. " / " .. fmt(toNext)
        tooltip = { { "Rep to " .. target, "gold" }, { fmt(short) .. " more rep", "white" } }
    end
    for _, line in ipairs(lines) do tooltip[#tooltip + 1] = line end
    tooltip[#tooltip + 1] = { itemID and ("Held counts all items in your bags and bank, as " .. itemName(m, itemID) .. ".")
        or "Held counts the items in your bags and bank.", "grey" }
    return { label = label, value = value, indent = true, labelColor = "grey", tooltip = tooltip }
end

local function alsoLine(also)
    local sorted = {}
    for _, entry in ipairs(also or {}) do sorted[#sorted + 1] = entry end
    if #sorted == 0 then return end
    table.sort(sorted, function(a, b)
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.name < b.name
    end)
    local parts = {}
    for i = 1, math.min(#sorted, MAX_ALSO) do parts[i] = "+" .. fmt(sorted[i].gain) .. " " .. sorted[i].name end
    local text = table.concat(parts, ", ")
    if #sorted > MAX_ALSO then text = text .. " and " .. (#sorted - MAX_ALSO) .. " more" end
    local tooltip = { { "Also gained this session", "gold" } }
    for _, entry in ipairs(sorted) do tooltip[#tooltip + 1] = { "+" .. fmt(entry.gain) .. " " .. entry.name, "white" } end
    return { label = "Also:", value = text, tooltip = tooltip }
end

local function hint(m)
    if not m.hasTurnIns or (m.bankState ~= "unknown" and m.bankState ~= "stale") then return end
    if m.bankState == "unknown" then
        return {
            text = "Bank not seen: open your bank once",
            tooltip = { { "Bank count unknown", "gold" }, { "Held counts show your bags only. Open your bank to include it.", "grey" } },
        }
    end
    return {
        text = "Bank count from " .. (m.bankAge or "an earlier login"),
        tooltip = {
            { "Bank count from an earlier login", "gold" },
            { "Items moved by mail or other characters since then are not counted. Open your bank to refresh.", "grey" },
        },
    }
end

local function standingValue(st, exalted)
    local hex = ns.UI.HexCode(ns.Reputation.Color(exalted and 8 or st.reaction))
    local name = "|cff" .. hex .. (exalted and "Exalted" or st.label) .. "|r"
    if exalted then return name end
    return name .. " " .. fmt(st.cur) .. "/" .. fmt(st.max)
end

function Lines.HeldValue(m)
    if not m.hasTurnIns then return end
    return m.value or 0
end

function Lines.View(m)
    local Rep, L, T, F = ns.Reputation, ns.RepTrackerLogic, ns.RepTrackerTurnIns, ns.FarmLogic
    local data = m.data or {}
    local st = Rep.Standing(m.data, m.start)
    local standing = data.currentStanding
    local exalted = standing ~= nil and standing >= Rep.EXALTED
    local toNext, toExalted = L.Remaining(data)
    local value = m.value or 0
    local short = math.max(0, toNext - (m.valueToNext or 0))
    local options = m.hasTurnIns and T.Options(m.turnIns, m.sAfter, m.observed) or {}
    local summary = {}
    local function add(label, text, color, tooltip)
        summary[#summary + 1] = { label = label .. ":", value = text, color = color, tooltip = tooltip }
    end

    local standingText = exalted and "Exalted" or (st.label .. " " .. fmt(st.cur) .. "/" .. fmt(st.max))
    add("Standing", standingValue(st, exalted))
    summary[#summary + 1] = F.ElapsedLine(m.elapsed, m.allElapsed)
    summary[#summary + 1] = F.SessionLine("Gained", fmt(m.gain), fmt(m.allGain))

    local rateTooltip = {
        { "Reputation per hour", "gold" },
        { "Last " .. (m.recentMinutes or 10) .. " minutes, without hand-ins: " .. rateText(m.recentRate), "white" },
        { "Session: " .. rateText(m.sessionRate), "white" },
        { "All time: " .. rateText(m.allRate), "white" },
    }
    if m.hasTurnIns then rateTooltip[#rateTooltip + 1] = { "With looted items: " .. rateText(m.itemRate), "white" } end
    rateTooltip[#rateTooltip + 1] = { "Session and all time count hand-ins too.", "grey" }
    add("Rep/hour", rateText(m.recentRate), (not m.recentRate) and "grey" or nil, rateTooltip)

    local heldValue = Lines.HeldValue(m)
    if heldValue then add("Held items", "+" .. fmt(heldValue) .. " rep") end

    if not exalted and standing ~= nil then
        local pastCap = m.killCap ~= nil and standing >= m.killCap
        local rate = not pastCap and m.recentRate or nil
        local dropRate = not rate and m.hasTurnIns and L.Rate(T.DropValue(m.turnIns, m.looted, m.sAfter, m.observed), m.elapsed)
        local nextLabel = Rep.TierLabel(math.min(st.reaction + 1, #Rep.STANDINGS))
        local function section(target, remaining, held)
            local text, color, withItems, tooltip
            if not dropRate or (remaining > 0 and held >= remaining) then
                text, color, withItems = etaText(m, remaining, held, rate)
                if rate and color == nil then
                    tooltip = { { "To " .. target, "gold" }, { text, "white" },
                        { "From reputation gained in the last " .. (m.recentMinutes or 10) .. " minutes, hand-ins left out.", "grey" } }
                end
            else
                text, color, tooltip = dropEta(m, target, remaining, dropRate, pastCap)
            end
            add("To " .. target, text, color, tooltip)
            if withItems then summary[#summary + 1] = withItemsLine(withItems) end
            local turnIns = m.hasTurnIns and itemsLine(m, target, remaining, math.max(0, remaining - held), options)
            if turnIns then summary[#summary + 1] = turnIns end
        end
        section(nextLabel, toNext, m.valueToNext or 0)
        if toExalted ~= toNext then section(Rep.TierLabel(#Rep.STANDINGS), toExalted, value) end
    end

    local also = alsoLine(m.also)
    if also then summary[#summary + 1] = also end

    local bar
    if not exalted and standing ~= nil then
        bar = { cur = st.cur, max = st.max, projected = st.cur + math.min(value, toNext), reaction = st.reaction,
            name = m.name, standingText = standingText }
    end
    local rows = itemRows(m, exalted, standing, exalted and "Exalted" or st.label, short, options)
    return { summary = summary, rows = rows, header = #rows > 0 and HEADER or nil, hint = hint(m), bar = bar }
end
