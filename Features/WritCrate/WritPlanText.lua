local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local GREY, ORANGE = "|cff9d9d9d", "|cffff8800"
local Plural, GroupTitle, GroupExtra = P.Plural, P.GroupTitle, P.GroupExtra

local function Planned(r)
    return r.target and r.target > 0 and r.plan and #r.plan.lines > 0
end
P.Planned = Planned

local function Zones(n)
    return n == 1 and "1 zone" or ("%d zones"):format(n)
end

local function ColorCode(rgb)
    return "|cff" .. ns.UI.HexCode(rgb[1], rgb[2], rgb[3])
end

function P.QuestLine(q, mode)
    local amount = mode == "favor" and q.favor or q.rep
    local todo = "ready to hand in"
    if q.need > 0 then
        todo = q.kind == "crate" and ("hand in %s"):format(Plural(q.need, "stocked crate"))
            or ("fulfill %s"):format(Plural(q.need, "writ"))
    end
    return ("%s: +%s %s (%s)"):format(q.name, P.FormatNumber(amount), mode == "favor" and "Favor" or "rep", todo)
end

local YOUNG_DAYS = 10

function P.YoungNote(pc)
    local days = pc and pc.days
    if not days or days >= YOUNG_DAYS then return "" end
    return " " .. GREY .. ("(%d day%s)"):format(days, days == 1 and "" or "s") .. "|r"
end

function P.PricePct(pc, level)
    local v = pc and pc.byLevel and pc.byLevel[level]
    if not v then return nil end
    return ColorCode(ns.WritHistory.TIER_COLOR[v.tier]) .. ("%+d%%"):format(math.floor(v.pct * 100 + 0.5)) .. "|r"
end

local PRICE_REASON = {
    none = "No price history",
    empty = "No usual price for this target",
    short = "No usual price for this target",
}

local function PriceReason(pc)
    if pc.reason == "few" then return ("Not enough price history (%d days)"):format(pc.days or 0) end
    return PRICE_REASON[pc.reason]
end

function P.Summary(r)
    local unit = r.mode == "favor" and "Favor" or "rep"
    local lines = {}
    local function add(text) lines[#lines + 1] = text end
    if r.waiting and r.refreshing then
        add("|cffffd100Refreshing outdated Auctionator prices first...|r")
        add(GREY .. "Auctionator is scanning the auction house; the search starts when it is done.|r")
        return { text = table.concat(lines, "\n") }
    elseif r.waiting then
        add("|cffffd100Waiting for Auctionator...|r")
        add(GREY .. "Its auction house scan is still running; the search starts when it is done.|r")
        return { text = table.concat(lines, "\n") }
    end
    if r.progress then
        add("|cffffd100Adding up AH listings...|r")
        add(GREY .. ("%d of %d items"):format(r.progress[1], r.progress[2]) .. "|r")
        return { text = table.concat(lines, "\n") }
    end
    if r.idle then
        if r.offline then
            add("Search at the auction house to see a plan.")
        elseif r.settingsChanged then
            add("Planner settings changed. Press Search to update the plan.")
        elseif r.target and r.target > 0 then
            add(("Press Search to plan +%s %s."):format(P.FormatNumber(r.target), unit))
        else
            add(r.mode == "favor" and "Type a target amount." or "Type a target amount, or pick a standing.")
        end
    elseif Planned(r) and r.options and #r.options > 0 and not r.selected then
        return nil
    elseif Planned(r) then
        local plan = r.plan
        local v = r.view or r
        local bank = P.BankText(plan, v.bundleOf, v.input and v.input.onQuest)
        if bank then add(ORANGE .. "Get from your bank first: " .. bank .. P.BankAge(r.input and r.input.bankAt) .. "|r") end
        if (plan.ownValue or 0) > 0 then add(GREY .. P.CostSplit(plan) .. "|r") end
        for _, q in ipairs(plan.quests or {}) do add(GREY .. "Includes " .. P.QuestLine(q, r.mode) .. "|r") end
        if plan.short > 0 then
            add(ORANGE .. ("Reaches +%s of +%s; nothing available covers the other %s %s."):format(P.FormatNumber(plan.gain),
                P.FormatNumber(r.target), P.FormatNumber(plan.short), unit) .. "|r")
        end
    else
        if not r.target then
            add(r.mode == "favor" and "Type a target amount." or "Type a target amount, or pick a standing.")
        elseif r.target <= 0 then
            add("Already reached.")
        elseif r.plan and r.plan.quests and r.plan.short == 0 then
            add("Quests cover it, nothing to buy:")
            for _, q in ipairs(r.plan.quests) do add(P.QuestLine(q, r.mode)) end
        else
            local cands = r.cands or {}
            if cands.lowLevel and r.mode == "rep" then
                add(ORANGE .. "Writs need level 10.|r")
            elseif r.allDone then
                add(cands.needLevel and ("Every writ for your level is done. More writs need level %d."):format(cands.needLevel)
                    or "Every writ is done. A writ can be fulfilled only once.")
            elseif cands.unpriced and #cands.unpriced > 0 then
                add("Nothing priced to plan with. Scan the AH with Auctionator first.")
            else
                add("Nothing to plan with: no writs or crates are available.")
            end
        end
    end
    if #lines == 0 then return nil end
    return { text = table.concat(lines, "\n") }
end

function P.OptionLabel(r, i)
    local o, first = r.options[i], r.options[1]
    if o.kind == "buys" then return ("Fewest buys (%s)"):format(Plural(o.buys or 0, "item")) end
    if i == 1 then return "Cheapest" end
    if not (o.plan.zones and first.plan.zones) then return ("Option %d"):format(i) end
    local fewer = first.plan.zones - o.plan.zones
    return ("-%d zone%s, +%s"):format(fewer, fewer == 1 and "" or "s", P.ShortMoney(o.plan.cost - first.plan.cost))
end

local function TrendText(trend)
    if not trend then return "Insufficient reliable history" end
    return ("%+.1f%%/day (%d days, %d-day span)"):format(trend.pctPerDay, trend.count, trend.span)
end

function P.PlanLines(r, o, title)
    local unit = r.mode == "favor" and "Favor" or "rep"
    local plan = o.plan
    local lines = { { left = title or "Plan", gold = true } }
    local function stat(name, value) lines[#lines + 1] = { left = name, right = value, label = true } end
    stat("Cost", P.FormatMoney(plan.cost))
    if (plan.ownValue or 0) > 0 then
        stat("  To buy", P.FormatMoney(math.max(0, plan.cost - plan.ownValue)))
        stat("  Your mats", P.FormatMoney(plan.ownValue))
    end
    stat("Gain", ("+%s %s"):format(P.FormatNumber(plan.gain or 0), unit))
    for _, q in ipairs(plan.quests or {}) do
        stat("  " .. q.name, ("+%s"):format(P.FormatNumber(r.mode == "favor" and q.favor or q.rep)))
    end
    local pc = r.priceCheck
    if pc then
        local pct = P.PricePct(pc, o.level)
        local value = pct and (pct .. P.YoungNote(pc)) or PriceReason(pc)
        if value then stat("Price check", value) end
        local v = pct and pc.byLevel[o.level]
        if v then
            stat("  Per " .. unit, P.FormatMoney(v.unit))
            stat("  Usual", P.FormatMoney(pc.usualUnit))
            stat("  Trend estimate", TrendText(pc.trend))
        end
    end
    if plan.zones and r.mode ~= "favor" then stat("Zones", tostring(plan.zones)) end
    if o.buys then stat("Items to buy", tostring(o.buys)) end
    local favor = plan.favor
    if favor then
        stat("Favor for receipts", P.FormatNumber(favor.need))
        if favor.fromBalance > 0 then stat("Paid with your Favor", P.FormatNumber(favor.fromBalance)) end
        stat("From crates", P.FormatNumber(math.max(0, favor.need - favor.fromBalance)))
    end
    if (plan.short or 0) > 0 then
        lines[#lines + 1] = { left = ("Reaches +%s of +%s."):format(P.FormatNumber(plan.gain), P.FormatNumber(r.target)), warn = true }
    end
    local bank = P.BankText(plan, (o.from or r).bundleOf, (o.from or r).input and (o.from or r).input.onQuest)
    if bank then lines[#lines + 1] = { left = "Get from your bank first: " .. bank, warn = true } end
    lines[#lines + 1] = { left = " " }
    for _, g in ipairs((P.Groups(plan, r.mode))) do
        local extra = GroupExtra(g)
        lines[#lines + 1] = { left = GroupTitle(g), right = P.FormatMoney(g.cost) .. (extra and (GREY .. "  " .. extra .. "|r") or "") }
    end
    return lines
end

function P.OptionRows(r)
    local rows = {}
    for i, o in ipairs(r.options or {}) do
        local plan = o.plan
        local extra = (plan.zones and r.mode ~= "favor") and Zones(plan.zones) or ("+%s Favor"):format(P.FormatNumber(plan.gain or 0))
        local label = P.OptionLabel(r, i)
        local text = label
        if (plan.short or 0) > 0 then text = text .. " " .. ORANGE .. "(short)|r" end
        local loading = r.progress ~= nil
        local v = r.priceCheck and r.priceCheck.byLevel and r.priceCheck.byLevel[o.level]
        local tier = v and ns.WritHistory.TIER_ICON[v.tier] and v.tier or nil
        rows[#rows + 1] = {
            text = text, right = P.FormatMoney(plan.cost), extra = extra,
            data = not loading and i or nil, selected = i == r.selected or nil,
            tooltipLines = not loading and P.PlanLines(r, o, label) or nil,
            tier = tier,
        }
    end
    return rows
end

local MARKET_LABEL = { rep = "Writs", favor = "Crates" }

--- One market's change for the button, "+27%" in its tier colour, and its tier; nil without a verdict.
function P.MarketPart(m)
    if not (m and m.tier) then return nil end
    return ColorCode(ns.WritHistory.TIER_COLOR[m.tier]) .. ("%+d%%"):format(math.floor(m.pct * 100 + 0.5)) .. "|r", m.tier
end

function P.MarketLines(mi)
    local lines = { { left = "Writ & Crate Planner", gold = true } }
    for _, which in ipairs({ "rep", "favor" }) do
        local m = mi and mi[which]
        if m then
            local label = ("%s, cheapest %d%%"):format(MARKET_LABEL[which], m.share or 25)
            local value
            if m.tier then
                value = ColorCode(ns.WritHistory.TIER_COLOR[m.tier]) .. ("%+d%%"):format(math.floor(m.pct * 100 + 0.5)) .. "|r"
                    .. P.YoungNote(m)
            else
                value = PriceReason(m) or "No price"
            end
            if #lines > 1 then lines[#lines + 1] = { left = " " } end
            lines[#lines + 1] = { left = label, right = value }
            if m.tier then
                local unit = which == "rep" and "rep" or "Favor"
                lines[#lines + 1] = { left = "  Verdict", right = ns.WritHistory.TIER_LABEL[m.tier], label = true }
                lines[#lines + 1] = { left = "  Per " .. unit, right = P.FormatMoney(m.unit), label = true }
                lines[#lines + 1] = { left = "  Usual", right = P.FormatMoney(m.usualUnit), label = true }
                lines[#lines + 1] = { left = "  Trend estimate", right = TrendText(m.trend), label = true }
                if m.low and m.high then
                    lines[#lines + 1] = { left = ("  Last %d days"):format(m.window or 14),
                        right = P.FormatMoney(m.low) .. " - " .. P.FormatMoney(m.high), label = true }
                end
            end
            if (m.total or 0) > 0 then
                lines[#lines + 1] = { left = "  Counted", right = ("%d of %d %s"):format(m.count, m.total,
                    which == "rep" and "writs" or "crates"), label = true }
            end
            if m.best and #m.best > 0 then
                lines[#lines + 1] = { left = "  Cheapest now", label = true, right = " " }
                for i = 1, math.min(3, #m.best) do
                    lines[#lines + 1] = { left = "    " .. m.best[i].name, right = P.FormatMoney(m.best[i].unit) }
                end
            end
        end
    end
    lines[#lines + 1] = { left = " " }
    lines[#lines + 1] = { left = "Today's cheapest writs and crates against their usual price from your Auctionator history, "
        .. "for everyone on this auction house (your own items and done writs do not count). Updated after each scan. Click to plan.",
        grey = true }
    return lines
end
