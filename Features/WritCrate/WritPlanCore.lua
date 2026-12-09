local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local STEPS = { [4] = 3000, [5] = 6000, [6] = 12000, [7] = 21000 }
local STANDING_NAMES = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local WRIT_PREFIX = "Craftsman's Writ: "
local CRATE_PREFIX = "Waylaid Crate: "

function P.GainTo(standing, target)
    local s = standing and standing.standingID
    if not s then return nil end
    if s >= target then return 0 end
    local gain = math.max(0, (STEPS[s] or standing.max or 0) - (standing.current or 0))
    for r = s + 1, target - 1 do gain = gain + (STEPS[r] or 0) end
    return gain
end

function P.ParseAmount(text)
    local digits = tostring(text or ""):gsub("[,%.%s]", ""):match("%d+")
    return digits and tonumber(digits) or nil
end

function P.CleanAmount(text)
    return (tostring(text or ""):gsub("%D", ""):sub(1, 9))
end

function P.FormatNumber(n)
    return ns.UI.FormatNumber(n)
end

function P.ResetText(seconds)
    if type(seconds) ~= "number" or seconds < 0 then return nil end
    local minutes = math.floor(seconds / 60)
    return ("Writs reset in %dh %dm"):format(math.floor(minutes / 60), minutes % 60)
end

function P.DailyReset()
    local dt = _G.C_DateAndTime
    return dt and dt.GetSecondsUntilDailyReset and dt.GetSecondsUntilDailyReset()
end

local function ItemName(itemID, fallback)
    local item = _G.C_Item
    local name = item and item.GetItemNameByID and item.GetItemNameByID(itemID)
    if type(name) == "string" and name ~= "" then return name end
    return fallback
end

local function CrateItemName(ref)
    return ref.labeled == false and ref.name or CRATE_PREFIX .. ref.name
end
P.CrateItemName = CrateItemName

--- Every item label in the planner is the game's full item name; ours is only the fallback until the item is cached.
function P.ItemLabel(itemID, fallback)
    return ItemName(itemID, fallback)
end

function P.WritName(ref)
    return ItemName(ref.writID, WRIT_PREFIX .. ref.name)
end

function P.CrateName(ref)
    return ItemName(ref.itemID, CrateItemName(ref))
end

function P.FormatMoney(copper)
    return ns.UI.FormatMoney(copper)
end

local function Terms(plan, bundleOf, onQuest)
    local terms, at = {}, {}
    local function add(itemID, name, count, minusOwned, mat)
        if not (itemID and name) or count <= 0 then return end
        local t = at[itemID]
        if not t then
            t = { itemID = itemID, name = name, count = 0, minusOwned = minusOwned, mat = mat }
            at[itemID] = t
            terms[#terms + 1] = t
        end
        t.count = t.count + count
    end
    for _, line in ipairs(plan.lines) do
        local ref = line.ref
        if line.kind == "writ" then
            if not (onQuest and onQuest[ref.questID]) then add(ref.writID, WRIT_PREFIX .. ref.name, line.count, true) end
            add(ref.itemID, ref.item, (ref.qty or 1) * line.count, true, true)
        elseif line.kind == "crate" then
            if not line.owned then add(ref.itemID, CrateItemName(ref), line.count, false) end
            local bundle = bundleOf and bundleOf[ref]
            if bundle then add(bundle.itemID, bundle.name, bundle.count * line.count, true, true) end
        elseif line.kind == "receipt" and line.crateRef then
            add(line.crateRef.itemID, CrateItemName(line.crateRef), line.bought or 0, false)
        end
    end
    return terms
end

function P.OwnedMats(plan, owned, bundleOf, onQuest)
    local out = {}
    for _, t in ipairs(Terms(plan, bundleOf, onQuest)) do
        local used = t.mat and math.min(t.count, owned and owned[t.itemID] or 0) or 0
        if used > 0 then out[t.itemID] = used end
    end
    return out
end

function P.BankText(plan, bundleOf, onQuest)
    local from = plan.fromBank
    if not from then return nil end
    local parts, listed = {}, {}
    local function part(id, name)
        local n = from[id]
        if listed[id] or not (n and n > 0) then return end
        listed[id] = true
        parts[#parts + 1] = ("%d %s"):format(n, ItemName(id, name))
    end
    for _, t in ipairs(Terms(plan, bundleOf, onQuest)) do part(t.itemID, t.name) end
    local rest = {}
    for id in pairs(plan.bankNames or {}) do rest[#rest + 1] = id end
    table.sort(rest)
    for _, id in ipairs(rest) do part(id, plan.bankNames[id]) end
    if #parts == 0 then return nil end
    return table.concat(parts, ", ")
end

function P.ShoppingTerms(plan, owned, bundleOf, onQuest)
    local terms = Terms(plan, bundleOf, onQuest)
    local out = {}
    for _, t in ipairs(terms) do
        local n = t.count - (t.minusOwned and owned and owned[t.itemID] or 0)
        if n > 0 then out[#out + 1] = { itemID = t.itemID, name = ItemName(t.itemID, t.name), count = n } end
    end
    return out
end
P.Terms = Terms

local function StandingName(id)
    local label = id and _G["FACTION_STANDING_LABEL" .. id]
    if type(label) == "string" and label ~= "" then return label end
    return STANDING_NAMES[id] or "?"
end
P.StandingName = StandingName

local function EmptyCrateRows(data)
    local rows = {}
    for _, row in ipairs(data and data.WaylaidCrates or {}) do rows[#rows + 1] = row end
    if data and data.UnlabeledCrate then rows[#rows + 1] = data.UnlabeledCrate end
    return rows
end
P.EmptyCrateRows = EmptyCrateRows

function P.EmptyCrates(input)
    local ownedEmpty, bestCost, bestRow = 0, nil, nil
    for _, row in ipairs(EmptyCrateRows(input.data)) do
        ownedEmpty = ownedEmpty + (input.owned[row.itemID] or 0)
        local cost = input.prices[row.itemID]
        if cost and (not bestCost or cost < bestCost) then bestCost, bestRow = cost, row end
    end
    return ownedEmpty, bestCost, bestRow
end

function P.SwitchMode(st, mode)
    if st.mode == mode then return false end
    st.mode = mode
    return true
end

-- The market index ignores the player (owned items, done writs, bank) so it reads the same for everyone on this AH.
function P.NeutralInput(input)
    local out = {}
    for k, v in pairs(input) do out[k] = v end
    out.owned, out.bags, out.doneToday, out.onQuest, out.level = {}, {}, {}, {}, nil
    return out
end

function P.BankAge(scannedAt, now)
    now = now or (_G.time and _G.time())
    if not (scannedAt and now) then return "" end
    local days = math.floor((now - scannedAt) / 86400)
    if days < 1 then return "" end
    return (" (bank seen %d day%s ago)"):format(days, days == 1 and "" or "s")
end

function P.CostSplit(plan)
    local own = plan.ownValue or 0
    return ("Cost %s: buy %s, your mats %s"):format(P.ShortMoney(plan.cost), P.ShortMoney(math.max(0, (plan.cost or 0) - own)),
        P.ShortMoney(own))
end

function P.Frontier(options)
    local sorted = {}
    for _, o in ipairs(options) do sorted[#sorted + 1] = o end
    table.sort(sorted, function(x, y)
        if x.plan.cost ~= y.plan.cost then return x.plan.cost < y.plan.cost end
        return x.level < y.level
    end)
    local out, fewest = {}, nil
    for _, o in ipairs(sorted) do
        local zones = o.plan.zones
        if #out == 0 or (zones and fewest and zones < fewest) then
            out[#out + 1] = o
            fewest = zones
        end
    end
    return out
end

function P.ShortMoney(copper)
    return P.FormatMoney(copper)
end

function P.RestoreState(st, saved)
    if type(saved) ~= "table" then return "" end
    if saved.mode == "rep" or saved.mode == "favor" then st.mode = saved.mode end
    return type(saved.target) == "string" and saved.target or ""
end

-- Owned mats still cost their price so options compare at full value.
function P.RepriceLines(plan, prices, input, bundleOf)
    local onQuest, left, bags = input.onQuest or {}, {}, {}
    for id, n in pairs(input.owned or {}) do left[id] = n end
    for id, n in pairs(input.bags or input.owned or {}) do bags[id] = n end
    local fromBank, bankNames, ownValue = {}, {}, 0
    local function take(id, n)
        local used = math.min(n, left[id] or 0)
        left[id] = (left[id] or 0) - used
        local inBags = math.min(used, bags[id] or 0)
        bags[id] = (bags[id] or 0) - inBags
        local banked = used - inBags
        if banked > 0 then fromBank[id] = (fromBank[id] or 0) + banked end
        return n - used, used, banked
    end
    local function takeEmpties(n)
        local rows, banked = EmptyCrateRows(input.data), 0
        for _, row in ipairs(rows) do
            local inBags = math.min(n, bags[row.itemID] or 0, left[row.itemID] or 0)
            if inBags > 0 then
                take(row.itemID, inBags)
                n = n - inBags
            end
        end
        for _, row in ipairs(rows) do
            if n <= 0 then break end
            local missing, _, b = take(row.itemID, n)
            n = missing
            if b > 0 then
                banked = banked + b
                bankNames[row.itemID] = CrateItemName(row)
            end
        end
        return banked
    end
    local attributable = true
    local function mat(id, n)
        local missing, used, banked = take(id, n)
        local price = prices[id]
        if not price and n > 0 then attributable = false end
        if price then ownValue = ownValue + price * used end
        local cost = price and price * n or (missing == 0 and 0 or nil)
        return cost, banked
    end
    local total, lines, costByItem = 0, {}, {}
    local function charge(id, amount)
        if amount and amount ~= 0 then costByItem[id] = (costByItem[id] or 0) + amount end
    end
    for i, src in ipairs(plan.lines) do
        local line = {}
        for k, v in pairs(src) do line[k] = v end
        local ref, cost = line.ref, nil
        line.fromBank = nil
        if line.kind == "writ" then
            local count = line.count or 1
            local writs, writBank = 0, 0
            if not onQuest[ref.questID] then
                local missing, _, banked = take(ref.writID, count)
                writs, writBank = missing, banked
            end
            local itemPart, itemBank = mat(ref.itemID, (ref.qty or 1) * count)
            local writPart = writs == 0 and 0 or (prices[ref.writID] and prices[ref.writID] * writs)
            if writPart and itemPart then
                cost = writPart + itemPart
                charge(ref.writID, writPart)
                charge(ref.itemID, itemPart)
            end
            if writBank + itemBank > 0 then line.fromBank = writBank + itemBank end
        elseif line.kind == "crate" then
            local bundle, count = bundleOf[ref], line.count or 1
            local fill, banked
            if bundle then fill, banked = mat(bundle.itemID, bundle.count * count) end
            local buy = line.owned and 0 or (prices[ref.itemID] and prices[ref.itemID] * count)
            if fill and buy then
                cost = fill + buy
                charge(bundle.itemID, fill)
                charge(ref.itemID, buy)
            end
            banked = banked or 0
            if line.owned then
                local _, _, crateBank = take(ref.itemID, count)
                if crateBank > 0 then bankNames[ref.itemID] = CrateItemName(ref) end
                banked = banked + crateBank
            end
            if banked > 0 then line.fromBank = banked end
        elseif line.kind == "receipt" then
            local bought = line.bought or 0
            local price = bought > 0 and line.crateRef and prices[line.crateRef.itemID]
            if bought == 0 then cost = 0 elseif price then cost = bought * price end
            if price then charge(line.crateRef.itemID, cost) end
        end
        if cost then line.cost = cost else attributable = false end
        total = total + (line.cost or 0)
        lines[i] = line
    end
    for _, line in ipairs(lines) do
        local own = line.kind == "receipt" and (line.count or 0) - (line.bought or 0) or 0
        if own > 0 then
            local banked = takeEmpties(own)
            if banked > 0 then line.fromBank = banked end
        end
    end
    local out = {}
    for k, v in pairs(plan) do out[k] = v end
    out.lines, out.cost, out.ownValue = lines, total, ownValue
    out.costByItem = attributable and costByItem or nil
    out.fromBank = next(fromBank) and fromBank or nil
    out.bankNames = next(bankNames) and bankNames or nil
    return out
end
