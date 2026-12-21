ns.Data = {
    WaylaidCrates = {
        { itemID = 248682, name = "Apprentice Herbs", bundles = { { itemID = 2447, name = "Peacebloom", count = 20 }, { itemID = 765, name = "Silverleaf", count = 20 } } },
        { itemID = 248688, name = "Journeyman Textiles", bundles = { { itemID = 2592, name = "Wool Cloth", count = 20 } } },
    },
    UnlabeledCrate = { itemID = 248549, name = "Waylaid Crate" },
}
addon("Features/WritCrate/WritCrateUse.lua")
local U = ns.WritUse

local items = {
    { bag = 0, slot = 3, itemID = 999, count = 1 },
    { bag = 1, slot = 5, itemID = 262902, count = 4 },
    { bag = 2, slot = 1, itemID = 248688, count = 1 },
    { bag = 2, slot = 2, itemID = 248549, count = 1 },
    { bag = 3, slot = 7, itemID = 262902, count = 2 },
}
local plan = U.ReceiptPlan(items)
eq(plan.receipts, 6, "receipts counted across stacks")
eq(plan.crates, 2, "labeled and unlabeled empty crates count")
eq(plan.uses, 2, "as many uses as the smaller of the two")
eq(U.ReceiptPlan({ { bag = 0, slot = 1, itemID = 262902, count = 3 } }).uses, 0, "no crates: nothing to do")
eq(U.ReceiptPlan({ { bag = 0, slot = 1, itemID = 248682, count = 1 } }).uses, 0, "no receipts: nothing to do")

local fill = U.FillPlan({
    { bag = 0, slot = 1, itemID = 248682, count = 1 },
    { bag = 0, slot = 2, itemID = 248682, count = 1 },
    { bag = 0, slot = 3, itemID = 248688, count = 1 },
    { bag = 0, slot = 4, itemID = 248549, count = 1 },
    { bag = 1, slot = 1, itemID = 2447, count = 10 },
    { bag = 1, slot = 2, itemID = 765, count = 45 },
    { bag = 1, slot = 3, itemID = 2592, count = 19 },
})
eq(fill.uses, 2, "two herb crates from one 45 Silverleaf stack; 10 Peacebloom and 19 Wool are too few; unlabeled crate skipped")

eq(U.MacroBody("receipt"), "#showtooltip item:262902\n/click KLHApplyReceiptButton")
eq(U.MacroBody("fill"), "/click KLHFillCrateButton", "fill macro keeps its fixed crate icon")

local skip = U.ReceiptPlan(items, { [248688] = true })
eq(skip.target and skip.target.itemID, 248549, "a crate kind that refused the receipt is skipped")
eq(skip.uses, 1, "and not counted")
eq(plan.target.bag, 2); eq(plan.target.slot, 1)
eq(fill.crate.bag, 0); eq(fill.crate.slot, 1); eq(fill.stack.bag, 1); eq(fill.stack.slot, 2)
local fillSkip = U.FillPlan({
    { bag = 0, slot = 1, itemID = 248682, count = 1 },
    { bag = 0, slot = 3, itemID = 248688, count = 1 },
    { bag = 1, slot = 2, itemID = 765, count = 45 },
    { bag = 1, slot = 3, itemID = 2592, count = 20 },
}, { [248682] = true })
eq(fillSkip.crate and fillSkip.crate.itemID, 248688, "a crate kind that refused filling is skipped")

local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

local function NamedFrames(fx, name)
    local out = {}
    for _, f in ipairs(fx.env.frames) do
        if f.name == name then out[#out + 1] = f end
    end
    return out
end

do
    local fx = Build({ atlases = "all", feature = true, ahOpen = false, noOpen = true })
    eq(fx.win, nil, "the hub was never opened: no page exists")
    local made = 0
    fx.ns.WritUse.MakeMacros = function() made = made + 1 end
    local opened = 0
    local toggle = fx.ns.Hub.Toggle
    fx.ns.Hub.Toggle = function(...) opened = opened + 1; return toggle(...) end
    fx.Enable()
    eq(#NamedFrames(fx, "KLHApplyReceiptButton"), 1, "the receipt button exists without the hub")
    eq(#NamedFrames(fx, "KLHFillCrateButton"), 1, "and so does the fill button")
    fx.slash("macros")
    eq(made, 1, "/klh writs macros makes the macros")
    eq(opened, 0, "without opening the hub")
    eq(fx.ns.Hub.IsShown(), false)
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, ahOpen = false, noOpen = true })
    fx.env.combat = true
    fx.Enable()
    eq(#NamedFrames(fx, "KLHApplyReceiptButton"), 0, "in combat no secure button exists yet")
    eq(#NamedFrames(fx, "KLHFillCrateButton"), 0)
    fx.env.combat = false
    fx.env.FireEvent("PLAYER_REGEN_ENABLED")
    eq(#NamedFrames(fx, "KLHApplyReceiptButton"), 1, "the KLH_WritUseInit deferral builds them after combat")
    eq(#NamedFrames(fx, "KLHFillCrateButton"), 1)
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, ahOpen = false, noOpen = true })
    local W, env = fx.ns.WritUse, fx.env
    local crate = fx.ns.Data.UnlabeledCrate.itemID
    local held, bag, scans = {}, {}, 0
    local oldItem = _G.C_Item or {}
    _G.C_Item = setmetatable({ GetItemCount = function(id) return held[id] or 0 end }, { __index = oldItem })
    _G.C_Container = {
        GetContainerNumSlots = function(b) return b == 0 and #bag or 0 end,
        GetContainerItemInfo = function(b, slot) return b == 0 and bag[slot] or nil end,
    }
    local scan = W.ScanBags
    W.ScanBags = function() scans = scans + 1; return scan() end
    fx.Enable()
    local receiptButton = NamedFrames(fx, "KLHApplyReceiptButton")[1]
    eq(scans, 0, "no crate held: the buttons do not scan the bags")
    for _ = 1, 3 do env.FireEvent("BAG_UPDATE_DELAYED") end
    env.RunTimers(1)
    eq(scans, 0, "bag updates without a crate scan nothing")

    held[crate] = 1
    bag[1] = { itemID = 262902, stackCount = 1 }
    bag[2] = { itemID = crate, stackCount = 1 }
    for _ = 1, 3 do env.FireEvent("BAG_UPDATE_DELAYED") end
    eq(scans, 0, "bag updates wait a moment")
    env.RunTimers(1)
    eq(scans, 1, "three bag updates, one scan")
    ok(receiptButton.aim ~= nil, "receipt button armed on the crate")
    env.FireEvent("PLAYER_REGEN_ENABLED")
    eq(scans, 2, "leaving combat rescans at once")

    held[crate], bag[1], bag[2] = nil, nil, nil
    env.FireEvent("BAG_UPDATE_DELAYED")
    env.RunTimers(1)
    eq(scans, 2, "the crate gone: no scan")
    eq(receiptButton.aim, nil, "and the button is disarmed")
    fx.Done()
end
