local function Fresh()
    addon("Core/Bags.lua")
    return ns.Bags
end

_G.Enum = { BagIndex = { Backpack = 0, ReagentBag = 5, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7,
    CharacterBankTab_3 = 8, AccountBankTab_1 = 15 } }
_G.NUM_TOTAL_EQUIPPED_BAG_SLOTS, _G.NUM_BAG_SLOTS = 5, 4
local B = Fresh()
local bags, bank = B.Carried(), B.Bank()
eq(#bags, 6); eq(bags[1], 0); eq(bags[6], 5)
eq(#bank, 3); eq(bank[1], 6); eq(bank[3], 8)
local again = B.Carried()
ok(again ~= bags and #again == 6, "each call hands out a fresh copy")
bags[1] = 99; eq(B.Carried()[1], 0, "a caller's change does not leak")
_G.Enum, _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS, _G.NUM_BAG_SLOTS = nil, nil, nil
B = Fresh()
eq(#B.Carried(), 5); eq(B.Carried()[5], 4); eq(#B.Bank(), 0)
_G.Enum = { BagIndex = { Backpack = 0, Bank = -1, CharacterBankTab_1 = 6 } }
B = Fresh()
eq(#B.Carried(), 5); eq(#B.Bank(), 2); eq(B.Bank()[1], -1); eq(B.Bank()[2], 6)
_G.Enum = nil

local SECRET = {}
_G.issecretvalue = function(v) return v == SECRET end
local contents = {
    [0] = {
        { itemID = 5512, stackCount = 1, isLocked = true, hyperlink = "|cff[Healthstone]|r", iconFileID = 135230 },
        false,
        { itemID = 8079 },
        { itemID = SECRET, stackCount = 3 },
    },
    [1] = { { itemID = 22895, stackCount = SECRET, isLocked = SECRET, hyperlink = SECRET, iconFileID = SECRET } },
    [2] = SECRET,
}
_G.C_Container = {
    GetContainerNumSlots = function(bag)
        local c = contents[bag]
        if c == SECRET then return SECRET end
        return c and #c or 0
    end,
    GetContainerItemInfo = function(bag, slot)
        local v = contents[bag][slot]
        if v == false then return nil end
        return v
    end,
}

local seen = {}
local slots = B.Each({ 0, 1, 2, 3 }, function(...) seen[#seen + 1] = { ... } end)
eq(slots, 5, "slots of readable bags only")
eq(#seen, 3, "empty slots and secret ids are skipped")
eq(seen[1][1], 0); eq(seen[1][2], 1); eq(seen[1][3], 5512); eq(seen[1][4], 1); eq(seen[1][5], true)
eq(seen[1][6], contents[0][1], "the info table is handed on for other fields")
eq(seen[2][3], 8079); eq(seen[2][4], nil, "a missing stack count stays nil"); eq(seen[2][5], false)
eq(seen[3][3], 22895); eq(seen[3][4], nil, "a secret stack count reads nil"); eq(seen[3][5], nil, "a secret lock reads nil")

contents[0][1] = SECRET
seen = {}
B.Each({ 0 }, function(...) seen[#seen + 1] = { ... } end)
eq(#seen, 1, "a secret info table is skipped")

contents[0][1] = { itemID = 5512, stackCount = 1, isLocked = true }
local list = B.List({ 0, 1 })
eq(#list, 3); eq(list[1].itemID, 5512); eq(list[1].count, 1); eq(list[1].locked, true); eq(list[1].bag, 0); eq(list[1].slot, 1)
eq(list[2].count, nil, "List keeps a missing count as nil")
list = B.List({ 0, 1 }, function(id, count) return count ~= nil end)
eq(#list, 1, "keep filters"); eq(list[1].itemID, 5512)

local carried = {}
_G.NUM_BAG_SLOTS = 1
B = Fresh()
contents[0][1] = { itemID = 1 }
B.Each(nil, function(bag) carried[bag] = true end)
ok(carried[0] and carried[1] and not carried[2], "nil ids walk the carried bags")

_G.C_Container = { GetContainerNumSlots = function() return 1 end }
eq(B.Each({ 0 }, function() error("no call") end), 0, "a partial container API reads nothing")
_G.C_Container = nil
eq(B.Each({ 0 }, function() error("no call") end), 0, "no container API reads nothing")

local args
_G.C_Item = { GetItemCount = function(...) args = { ... }; if args[1] == 9 then return SECRET end return args[1] == 7 and 3 or nil end }
local n, known = B.Count(7); eq(n, 3); eq(known, true); eq(args[2], false); eq(args[3], false); eq(args[4], false)
B.Count(7, "bank"); eq(args[2], true, "bank"); eq(args[4], false)
B.Count(7, "reagents"); eq(args[2], false); eq(args[4], true, "reagent bank")
ok(not pcall(B.Count, 7, "bnak"), "an unknown place is an error")
n, known = B.Count(8); eq(n, 0, "an unknown count is zero"); eq(known, false, "and says so")
n, known = B.Count(9); eq(n, 0, "a secret count is zero"); eq(known, false)
_G.C_Item = nil
n, known = B.Count(7); eq(n, 0, "no item API counts zero"); eq(known, false)
