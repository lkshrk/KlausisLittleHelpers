local names = { [274895] = "Darkspear Islands Mark of Honor", [20560] = "Alterac Valley Mark of Honor" }
local held = { [274895] = 2 }
_G.C_Item = {
    GetItemCount = function(id) return held[id] or 0 end,
    GetItemNameByID = function(id) return names[id] end,
    GetItemIconByID = function() return 1 end,
}
local log = {}
ns.QuestItemCounts = {
    Objectives = function(id) return log[id] or {} end,
    Extra = function(id) if id == 8385 then return { { id = 274895, count = 3 } } end return {} end,
}
addon("Features/TurnInRoute/RouteStopItems.lua")
local Items = ns.RouteStopItems

local function stop(id) return { questIds = { id }, sourceKeys = { "quests" } } end

log[8385] = { { type = "item", text = "Alterac Valley Mark of Honor: 3/3", numFulfilled = 3, numRequired = 3 } }
local items = Items.Of(stop(8385))
eq(#items, 2, "the extra item joins the log objectives")
eq(items[1].name, "Alterac Valley Mark of Honor"); eq(items[2].id, 274895)
eq(items[2].name, "Darkspear Islands Mark of Honor"); eq(items[2].have, 2); eq(items[2].need, 3)
eq(Items.CountText(items[2]), "2/3")

log[8385][2] = { type = "item", text = "Darkspear Islands Mark of Honor: 2/3", numFulfilled = 2, numRequired = 3 }
eq(#Items.Of(stop(8385)), 2, "an extra item the log already lists is not added twice")

log[8385] = nil
eq(#Items.Of(stop(8385)), 0, "a quest not in the log gets no extra items")

log[1] = { { type = "item", text = "Feather: 1/5", numFulfilled = 1, numRequired = 5 } }
eq(#Items.Of(stop(1)), 1, "a quest without extra items keeps its log objectives")

ns.QuestItemCounts.Extra = nil
log[8385] = { { type = "item", text = "Alterac Valley Mark of Honor: 3/3", numFulfilled = 3, numRequired = 3 } }
eq(#Items.Of(stop(8385)), 1, "without Extra only the log is read")
