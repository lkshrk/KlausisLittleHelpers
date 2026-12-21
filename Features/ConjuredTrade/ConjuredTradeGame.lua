local _, ns = ...

local Plain = ns.Plain

local G = {}
ns.ConjuredTradeGame = G

local TRADE_SLOTS = 6
local maxStacks = {}

function G.Class()
    local _, class = _G.UnitClass("player")
    return Plain.Text(class)
end

function G.Known(spellID)
    return Plain.Flag(C_SpellBook.IsSpellKnown(spellID))
end

local function MaxStack(id)
    local max = maxStacks[id]
    if max == nil then
        max = Plain.Number(C_Item.GetItemMaxStackSizeByID(id))
        maxStacks[id] = max
    end
    return max
end

function G.Bag(itemSet)
    if type(itemSet) ~= "table" then return {} end
    local out = ns.Bags.List(nil, function(id, count) return count and itemSet[id] and MaxStack(id) end)
    for _, e in ipairs(out) do e.max, e.locked = MaxStack(e.itemID), e.locked ~= false end
    return out
end

local function TradeItem(i)
    local _, _, _, _, _, _, _, id = _G.GetTradePlayerItemInfo(i)
    id = Plain.Number(id)
    if id and id > 0 then return id end
    return nil
end

function G.Trade()
    local out = {}
    for i = 1, TRADE_SLOTS do out[i] = TradeItem(i) end
    return out
end

function G.TradeOpen()
    return Plain.Flag(_G.TradeFrame:IsShown())
end

function G.CursorHolds()
    return Plain.Flag(_G.CursorHasItem())
end

function G.Tradable(unit)
    if not Plain.Flag(_G.UnitExists(unit)) then return false end
    if not Plain.Flag(_G.UnitIsPlayer(unit)) then return false end
    local same = _G.UnitIsUnit(unit, "player")
    if Plain.IsSecret(same) or same then return false end
    if not Plain.Flag(_G.UnitCanCooperate("player", unit)) then return false end
    local near = _G.CheckInteractDistance(unit, 2)
    if Plain.Flag(near) then return true end
    if Plain.IsSecret(near) then return false end
    return false, "range"
end

function G.Name(unit)
    return Plain.Text(_G.UnitName(unit))
end

function G.Now()
    return Plain.Number(GetTime())
end

function G.InGroup(unit)
    return Plain.Flag(_G.UnitInParty(unit)) or Plain.Number(_G.UnitInRaid(unit)) ~= nil
end

function G.Combat()
    return Plain.Flag(InCombatLockdown())
end
