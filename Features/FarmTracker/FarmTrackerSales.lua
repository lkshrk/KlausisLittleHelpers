local _, ns = ...

local FS = {}
ns.FarmSales = FS

local SETTLE = 1

local last, sold, gained, expected, visit, hooked = nil, 0, false, {}, 0, false

local function Money()
    return ns.Plain.Number(_G.GetMoney())
end

local function Expect(amount, refund)
    amount = ns.Plain.Number(amount)
    local money = Money()
    if not last or not amount or amount <= 0 or not money or amount > money then return end
    expected[#expected + 1] = { amount = amount, refund = refund }
    gained = false
end

local function Refund(entry)
    return entry.refund and math.min(entry.amount, sold) or 0
end

local function Hook()
    if hooked or not _G.hooksecurefunc then return end
    hooked = true
    _G.hooksecurefunc("RepairAllItems", function(guild)
        if not guild then Expect((_G.GetRepairAllCost())) end
    end)
    _G.hooksecurefunc("BuybackItem", function(index)
        Expect(select(3, _G.GetBuybackItemInfo(index)), true)
    end)
end

-- The client can merge a sale and a bill into one money change, so whatever a bill lacks came from a sale.
local function Unmask(paid)
    local gain = -paid
    for i = #expected, 1, -1 do
        gain = gain + expected[i].amount - Refund(expected[i])
        expected[i] = nil
    end
    return gain
end

function FS.Watching()
    return last ~= nil
end

function FS.Open()
    Hook()
    visit = visit + 1
    last, sold, gained, expected = Money(), 0, false, {}
end

--- Copper sold for since the last call; negative when an item was bought back.
function FS.Change()
    local money = Money()
    if not last or not money then return 0 end
    local delta = money - last
    last = money
    local gain = 0
    if delta > 0 then
        gain, gained = delta, true
    elseif delta < 0 then
        local bills = 0
        for i, entry in ipairs(expected) do
            if entry.amount == -delta then
                gain = -Refund(entry)
                table.remove(expected, i)
                sold = sold + gain
                return gain
            end
            bills = bills + entry.amount
        end
        gain = Unmask(math.min(-delta, bills))
    end
    sold = sold + gain
    return gain
end

--- The last money change can arrive after the window closes; onDone(copper) ends the visit.
function FS.Close(onDone)
    local mine = visit
    _G.C_Timer.After(SETTLE, function()
        if mine ~= visit or not last then return end
        local gain = gained and #expected > 0 and Unmask(0) or 0
        last = nil
        onDone(gain)
    end)
end
