local _, ns = ...

local Plain = ns.Plain

local Bags = {}
ns.Bags = Bags

local carried, bank

local function IDs()
    local E = type(_G.Enum) == "table" and _G.Enum.BagIndex or {}
    local first = E.Backpack or _G.BACKPACK_CONTAINER or 0
    local last = first + (_G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4)
    carried, bank = {}, { E.Bank }
    for id = first, last do carried[#carried + 1] = id end
    local i = 1
    while E["CharacterBankTab_" .. i] do
        bank[#bank + 1] = E["CharacterBankTab_" .. i]
        i = i + 1
    end
end

local function Copy(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = v end
    return out
end

local function Carried()
    if not carried then IDs() end
    return carried
end

function Bags.Carried()
    return Copy(Carried())
end

function Bags.Bank()
    if not bank then IDs() end
    return Copy(bank)
end

local PLACES = { bags = { false, false }, bank = { true, false }, reagents = { false, true } }

function Bags.Count(itemID, where)
    local place = PLACES[where or "bags"]
    if not place then error("ns.Bags.Count: unknown place " .. tostring(where), 2) end
    local C = _G.C_Item
    if not (C and C.GetItemCount) then return 0, false end
    local n = Plain.Number(C.GetItemCount(itemID, place[1], false, place[2]))
    return n or 0, n ~= nil
end

function Bags.Each(ids, fn)
    local C = _G.C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return 0 end
    local slots = 0
    for _, bag in ipairs(ids or Carried()) do
        local n = Plain.Number(C.GetContainerNumSlots(bag)) or 0
        slots = slots + n
        for slot = 1, n do
            local info = C.GetContainerItemInfo(bag, slot)
            if not Plain.IsSecret(info) and type(info) == "table" then
                local id = Plain.Number(info.itemID)
                if id then
                    local locked = info.isLocked
                    if Plain.IsSecret(locked) then locked = nil else locked = locked == true end
                    fn(bag, slot, id, Plain.Number(info.stackCount), locked, info)
                end
            end
        end
    end
    return slots
end

function Bags.List(ids, keep)
    local out = {}
    Bags.Each(ids, function(bag, slot, itemID, count, locked, info)
        if not keep or keep(itemID, count, locked, info) then
            out[#out + 1] = { bag = bag, slot = slot, itemID = itemID, count = count, locked = locked }
        end
    end)
    return out
end
