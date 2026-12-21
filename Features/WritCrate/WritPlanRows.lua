local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local GREY, ORANGE = "|cff9d9d9d", "|cffff8800"
local UNCONFIRMED = " " .. ORANGE .. "(unconfirmed)|r"
local CRATE_TIP = "Favor for Artisan crates is player-reported and not yet confirmed."
local RECEIPT_TIP = "Each receipt costs 15 Merchant's Favor from the camp's Uncertified Scribe and goes on one empty crate."

local MarksOf = P.MarksOf

local function OwnedNote(line, input)
    local ref, owned = line.ref, input.owned
    local writ = (owned[ref.writID] or 0) > 0 or (input.onQuest and input.onQuest[ref.questID]) == true
    local item = (owned[ref.itemID] or 0) >= (ref.qty or 1)
    if writ and item then return " " .. GREY .. "(owned)|r" end
    if writ then return " " .. GREY .. "(writ owned)|r" end
    if item then return " " .. GREY .. "(item owned)|r" end
    return ""
end

local function LineItems(line, r)
    local ref = line.ref
    if line.kind == "writ" then return { ref.writID, ref.itemID } end
    if line.kind == "crate" then
        local bundle = r.bundleOf[ref]
        return { not line.owned and ref.itemID or nil, bundle and bundle.itemID or nil }
    end
    return { line.crateRef and line.crateRef.itemID or nil }
end

local function ShortNote(line, r)
    local marks = MarksOf(r)
    if not marks then return "" end
    local items = LineItems(line, r)
    for i = 1, 2 do
        local mark = items[i] and marks[items[i]]
        if mark and mark.atScan then return " " .. ORANGE .. ("(only %s listed at last scan)"):format(P.FormatNumber(mark.short)) .. "|r" end
        if mark and mark.short == 0 then return " " .. ORANGE .. "(none listed)|r" end
        if mark and mark.short then return " " .. ORANGE .. ("(only %s listed)"):format(P.FormatNumber(mark.short)) .. "|r" end
    end
    return ""
end

local function BaseEntry(line, r)
    local ref = line.ref
    if line.kind == "writ" then
        local tip = ("Requests %d %s. Turn in to %s"):format(ref.qty or 1, P.ItemLabel(ref.itemID, ref.item or "?"), ref.npc or "?")
        if ref.x and ref.y then tip = tip .. (" in %s (%.1f, %.1f)."):format(ref.zone or "?", ref.x, ref.y) else tip = tip .. "." end
        return { text = P.WritName(ref) .. OwnedNote(line, r.input), right = P.FormatMoney(line.cost), extra = ("+%s"):format(P.FormatNumber(line.gain)),
            tooltip = tip, itemID = ref.writID }
    elseif line.kind == "crate" then
        local text = ("%sx %s"):format(P.FormatNumber(line.count), P.CrateName(ref)) .. (line.owned and (" " .. GREY .. "(owned)|r") or "")
        local bundle = r.bundleOf[ref]
        local tip = bundle and ("Fill each with %d %s."):format(bundle.count, P.ItemLabel(bundle.itemID, bundle.name)) or nil
        if line.confirmed == false then
            text = text .. UNCONFIRMED
            tip = (tip and tip .. "\n" or "") .. CRATE_TIP
        end
        return { text = text, right = P.FormatMoney(line.cost), extra = ("+%s Favor"):format(P.FormatNumber(line.gain)),
            tooltip = tip, itemID = ref.itemID }
    end
    return {
        text = ("%sx Forged Delivery Receipt"):format(P.FormatNumber(line.count)),
        right = P.FormatMoney(line.cost), extra = ("+%s"):format(P.FormatNumber(line.gain)),
        tooltip = RECEIPT_TIP, itemID = ns.Data.DeliveryReceipt,
    }
end

local function BankNote(line)
    if not line.fromBank then return "" end
    return " " .. ORANGE .. ("(%s from bank)"):format(P.FormatNumber(line.fromBank)) .. "|r"
end

local function LineEntry(line, r)
    local entry = BaseEntry(line, r)
    entry.text = entry.text .. BankNote(line) .. ShortNote(line, r)
    return entry
end

local function Plural(n, word)
    return ("%s %s%s"):format(P.FormatNumber(n), word, n == 1 and "" or "s")
end
P.Plural = Plural

local OTHER_GROUP = "Crates & receipts"
local RECEIPT_GROUP = "Receipts"
local SCRIBE_TIP = "At the camp's Uncertified Scribe: %s Favor buys %s (15 each). "
    .. "Put one on each empty crate and turn it in for +50 reputation."

function P.Groups(plan, mode)
    local groups, byName = {}, {}
    local function group(name)
        local g = byName[name]
        if not g then
            g = { title = name, lines = {}, count = 0, cost = 0, gain = 0 }
            byName[name] = g
            if name ~= OTHER_GROUP then groups[#groups + 1] = g end
        end
        return g
    end
    for _, line in ipairs(plan.lines) do
        local g = group(line.kind == "writ" and (line.zone or "?") or OTHER_GROUP)
        g.lines[#g.lines + 1] = line
        g.cost = g.cost + (line.cost or 0)
        g.count = g.count + (line.count or 1)
        if (line.kind == "crate") == (mode == "favor") then g.gain = g.gain + (line.gain or 0) end
    end
    local other = byName[OTHER_GROUP]
    if other then
        groups[#groups + 1] = other
        for _, line in ipairs(other.lines) do
            if line.kind == "receipt" and mode ~= "favor" then
                other.title, other.receipt, other.count = RECEIPT_GROUP, line, line.count or 0
            end
        end
    end
    return groups, #groups > 1 or (groups[1] and groups[1].title ~= OTHER_GROUP)
end

local MACRO_TIP = "The KLH Fill Crate and KLH Receipt macros do the filling and the receipts one key press at a time "
    .. "(Writ & Crate Planner settings, Create macros)."

local function NameList(names)
    if #names <= 1 then return names[1] or "" end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

function P.ReceiptHowTo(g, r)
    local receipt, favor = g.receipt, r.plan.favor
    local fills, seen = {}, {}
    for _, line in ipairs(g.lines) do
        local name = line.kind == "crate" and P.CrateName(line.ref)
        if name and not seen[name] then
            seen[name] = true
            fills[#fills + 1] = name
        end
    end
    local count = receipt.count or 0
    local own = favor and favor.fromBalance > 0
    local parts = {}
    if #fills > 0 then parts[#parts + 1] = ("Fill and turn in every %s for Favor."):format(NameList(fills)) end
    local pay = #fills > 0 and (own and "that and your own Favor" or "that Favor") or "your Favor"
    parts[#parts + 1] = ("Buy %s at the Scribe with %s."):format(Plural(count, "receipt"), pay)
    local bought = receipt.bought or 0
    local target = bought > 0 and bought == count and receipt.crateRef and "empty " .. P.CrateName(receipt.crateRef) or "empty crate"
    parts[#parts + 1] = ("Put one on each %s and turn it in."):format(target)
    return table.concat(parts, " ")
end

function P.ReceiptSteps(g, r)
    local receipt, favor, rows = g.receipt, r.plan.favor, {}
    for _, line in ipairs(g.lines) do
        if line.kind == "crate" then
            local bundle = r.bundleOf[line.ref]
            local tip = bundle and ("Fill each with %d %s and turn it in at the camp for Favor."):format(bundle.count,
                P.ItemLabel(bundle.itemID, bundle.name))
                or "Fill each and turn it in at the camp for Favor."
            if line.confirmed == false then tip = tip .. "\n" .. CRATE_TIP end
            rows[#rows + 1] = {
                text = ("%sx %s"):format(P.FormatNumber(line.count), P.CrateName(line.ref)) .. (line.owned and (" " .. GREY .. "(owned)|r") or "")
                    .. (line.confirmed == false and UNCONFIRMED or "") .. BankNote(line) .. ShortNote(line, r),
                right = P.FormatMoney(line.cost), extra = ("+%s Favor"):format(P.FormatNumber(line.gain)), tooltip = tip,
                itemID = line.ref.itemID,
            }
        end
    end
    local bought = receipt.bought or 0
    if bought > 0 then
        local name = receipt.crateRef and P.CrateName(receipt.crateRef) or "Waylaid Crate"
        rows[#rows + 1] = { text = ("%sx %s"):format(P.FormatNumber(bought), name) .. " " .. GREY .. "(empty)|r" .. ShortNote(receipt, r),
            right = P.FormatMoney(receipt.cost), tooltip = "Empty crates to put the receipts on.",
            itemID = receipt.crateRef and receipt.crateRef.itemID }
    end
    local own = (receipt.count or 0) - bought
    if own > 0 then
        rows[#rows + 1] = { text = ("%sx empty crate%s you have"):format(P.FormatNumber(own), own == 1 and "" or "s") .. BankNote(receipt),
            tooltip = "Empty crates you already carry take a receipt each." }
    end
    local need = favor and favor.need or (receipt.count or 0) * 15
    rows[#rows + 1] = {
        text = ("%sx Forged Delivery Receipt"):format(P.FormatNumber(receipt.count or 0)),
        extra = ("+%s"):format(P.FormatNumber(receipt.gain or 0)),
        tooltip = SCRIBE_TIP:format(P.FormatNumber(need), Plural(receipt.count or 0, "Forged Delivery Receipt")),
        itemID = ns.Data.DeliveryReceipt,
    }
    rows[#rows + 1] = {
        text = GREY .. P.ReceiptHowTo(g, r) .. "|r",
        tooltip = SCRIBE_TIP:format(P.FormatNumber(need), Plural(receipt.count or 0, "Forged Delivery Receipt")) .. "\n\n" .. MACRO_TIP,
    }
    return rows
end

local function GroupTitle(g)
    return ("%s (%s)"):format(g.title, P.FormatNumber(g.count))
end
P.GroupTitle = GroupTitle

local function GroupExtra(g)
    if g.gain > 0 then return ("+%s"):format(P.FormatNumber(g.gain)) end
end
P.GroupExtra = GroupExtra

--- Groups are open unless view.closed names them.
function P.Entries(r, view)
    local entries = {}
    local groups, headed = P.Groups(r.plan, r.mode)
    for _, g in ipairs(groups) do
        local closed = headed and view ~= nil and view.closed ~= nil and view.closed[g.title] == true
        if headed then
            entries[#entries + 1] = { text = (closed and "+ " or "- ") .. GroupTitle(g), header = true, data = { group = g.title },
                title = g.title, count = g.count, closed = closed, right = P.FormatMoney(g.cost), extra = GroupExtra(g) }
        end
        if not closed then
            local rows = g.receipt and P.ReceiptSteps(g, r) or nil
            if not rows then
                rows = {}
                for _, line in ipairs(g.lines) do rows[#rows + 1] = LineEntry(line, r) end
            end
            for _, e in ipairs(rows) do
                e.indent = headed
                entries[#entries + 1] = e
            end
        end
    end
    return entries
end
