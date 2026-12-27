local _, ns = ...

local FL = {}
ns.FarmLoot = FL

local LOOT_SLOT_ITEM = 1
local ANON, ITEM = {}, {}

local function SourceKey(guid)
    if not ns.Plain.Text(guid) then return ANON end
    if guid:sub(1, 5) == "Item-" then return ITEM end
    return guid
end

local function SlotSources(sourceInfo, i, quantity)
    local out = {}
    if sourceInfo then
        local info = { sourceInfo(i) }
        for j = 1, #info, 2 do
            local amount = #info > 2 and (ns.Plain.Number(info[j + 1]) or 0) or quantity
            out[#out + 1] = { key = SourceKey(info[j]), quantity = amount }
        end
    end
    if #out == 0 then out[1] = { key = ANON, quantity = quantity } end
    return out
end

local function ReadSlot(i)
    local link = _G.GetLootSlotLink(i)
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    local slotType = _G.GetLootSlotType and _G.GetLootSlotType(i)
    if not id or (slotType ~= nil and slotType ~= LOOT_SLOT_ITEM) then return { quantity = 0 } end
    local _, name, quantity, _, quality = _G.GetLootSlotInfo(i)
    return { itemID = id, name = name, quality = quality, quantity = quantity or 1 }
end

-- What earlier windows left in these sources was counted then.
local function LeftBehind(open, seen, used)
    local total = 0
    for _, source in ipairs(open.sources) do
        local known = seen[source.key]
        if known then
            local usedHere = used[source.key] or {}
            used[source.key] = usedHere
            local take = math.min(open.quantity - total, (known.left[open.itemID] or 0) - (usedHere[open.itemID] or 0))
            usedHere[open.itemID] = (usedHere[open.itemID] or 0) + take
            total = total + take
        end
    end
    return total
end

--- seen: what a farming session knows of each source, { items = { [id] = true }, left = { [id] = count } }.
function FL.Read(seen)
    local count = _G.GetNumLootItems() or 0
    if count == 0 then return end
    seen = seen or {}
    local sourceInfo = type(_G.GetLootSourceInfo) == "function" and _G.GetLootSourceInfo or nil
    local byID, slots, counted, used, window, sources, other = {}, {}, {}, {}, {}, 0, false
    for i = 1, count do
        local open = ReadSlot(i)
        open.sources = {}
        for _, source in ipairs(SlotSources(sourceInfo, i, open.quantity)) do
            local key = source.key
            if key ~= ITEM then
                other = true
                open.sources[#open.sources + 1] = source
                if not counted[key] and not seen[key] then
                    counted[key] = true
                    sources = sources + 1
                end
            end
        end
        window[i] = open
        local id = open.itemID
        local fresh = id and #open.sources > 0 and open.quantity - LeftBehind(open, seen, used) or 0
        if fresh > 0 then
            local from = byID[id] and byID[id].from or {}
            local slot = byID[id] and byID[id].slot
            if not slot then
                slot = { itemID = id, quantity = 0, sources = 0 }
                byID[id] = { slot = slot, from = from }
                slots[#slots + 1] = slot
            end
            slot.name, slot.quality = open.name or slot.name, open.quality or slot.quality
            slot.quantity = slot.quantity + fresh
            for _, source in ipairs(open.sources) do
                local key = source.key
                if not from[key] and not (seen[key] and seen[key].items[id]) then
                    from[key] = true
                    slot.sources = slot.sources + 1
                end
            end
        end
    end
    return { sources = sources, slots = slots, window = window, fromItem = not other }
end

--- Everything in the window counts as left behind until FL.Cleared.
function FL.Remember(seen, data)
    data.seen, data.before = seen, {}
    for _, open in ipairs(data.window) do
        for _, source in ipairs(open.sources) do
            local key, id = source.key, open.itemID
            if key ~= ANON then
                if data.before[key] == nil then
                    local old = seen[key]
                    data.before[key] = old or false
                    seen[key] = { items = {}, left = {} }
                    for item in pairs(old and old.items or {}) do seen[key].items[item] = true end
                end
                if id then
                    seen[key].items[id] = true
                    seen[key].left[id] = (seen[key].left[id] or 0) + source.quantity
                end
            end
        end
    end
end

function FL.Cleared(data, slot)
    local open = data.seen and data.window[slot]
    if not open or open.cleared or not open.itemID then return end
    open.cleared = true
    for _, source in ipairs(open.sources) do
        local known = data.seen[source.key]
        if known then known.left[open.itemID] = math.max(0, (known.left[open.itemID] or 0) - source.quantity) end
    end
end

function FL.Forget(data)
    for key, old in pairs(data.before or {}) do data.seen[key] = old or nil end
end
