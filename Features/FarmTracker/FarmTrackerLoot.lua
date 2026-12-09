local _, ns = ...

local FL = {}
ns.FarmLoot = FL

local LOOT_SLOT_ITEM = 1
local ANON, ITEM, OLD = {}, {}, {}

local function SourceKey(guid, seen)
    if guid == nil or (_G.issecretvalue and _G.issecretvalue(guid)) or type(guid) ~= "string" then return ANON end
    if guid:sub(1, 5) == "Item-" then return ITEM end
    if seen and seen[guid] then return OLD end
    return guid
end

local function SlotSources(sourceInfo, i, seen)
    local keys = {}
    if sourceInfo then
        local info = { sourceInfo(i) }
        for j = 1, #info, 2 do keys[#keys + 1] = SourceKey(info[j], seen) end
    end
    if #keys == 0 then keys[1] = ANON end
    return keys
end

function FL.Read(seen)
    local count = _G.GetNumLootItems() or 0
    if count == 0 then return end
    local sourceInfo = type(_G.GetLootSourceInfo) == "function" and _G.GetLootSourceInfo or nil
    local byID, order, counted, guids, sources, other = {}, {}, {}, {}, 0, false
    for i = 1, count do
        local fresh = {}
        for _, key in ipairs(SlotSources(sourceInfo, i, seen)) do
            if key ~= ITEM then other = true end
            if key ~= ITEM and key ~= OLD then
                fresh[#fresh + 1] = key
                if not counted[key] then
                    counted[key] = true
                    sources = sources + 1
                    if key ~= ANON then guids[#guids + 1] = key end
                end
            end
        end
        local link = _G.GetLootSlotLink(i)
        local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
        local slotType = _G.GetLootSlotType and _G.GetLootSlotType(i)
        if #fresh > 0 and id and (slotType == nil or slotType == LOOT_SLOT_ITEM) then
            local _, name, quantity, _, quality = _G.GetLootSlotInfo(i)
            local slot = byID[id]
            if not slot then
                slot = { itemID = id, quantity = 0, from = {}, sources = 0 }
                byID[id] = slot
                order[#order + 1] = slot
            end
            slot.name, slot.quality = name or slot.name, quality or slot.quality
            slot.quantity = slot.quantity + (quantity or 1)
            for _, key in ipairs(fresh) do
                if not slot.from[key] then
                    slot.from[key] = true
                    slot.sources = slot.sources + 1
                end
            end
        end
    end
    local slots = {}
    for _, slot in ipairs(order) do
        slots[#slots + 1] = { itemID = slot.itemID, name = slot.name, quality = slot.quality,
            quantity = slot.quantity, sources = slot.sources }
    end
    return { sources = sources, slots = slots, guids = guids, fromItem = not other }
end
