local K = KLHSim

K.Test("the stand-in addons count as loaded", function()
    for _, name in ipairs({ "Questie", "TradeSkillMaster", "Auctionator" }) do
        K.True(C_AddOns.IsAddOnLoaded(name), name .. " is not loaded")
    end
    for _, key in ipairs({ "TurnInRoute", "CraftDemand", "WritCratePlanner" }) do
        K.True(KLH.IsRunning(key), key .. " does not run")
    end
end)

local TIMBERMAW = 576

local function Texts(root)
    local out = {}
    for _, frame in ipairs(K.Walk(root)) do
        for _, region in ipairs({ frame:GetRegions() }) do
            if region:GetObjectType() == "FontString" and region:IsShown() then out[#out + 1] = region:GetText() end
        end
    end
    return table.concat(out, "\n")
end

local function Sees(root, text, what)
    K.True(Texts(root):find(text, 1, true), (what or "page") .. " does not show " .. text)
end

local function Type(root, text)
    for _, frame in ipairs(K.Walk(root)) do
        if frame:GetObjectType() == "EditBox" then
            frame:SetText(text)
            local changed = frame:GetScript("OnTextChanged")
            if changed then changed(frame, true) end
        end
    end
    K.Pump(1)
end

--- Clicks every button of a view, which is opened anew before each click.
local function ClickAll(root, what, open)
    local function Buttons()
        local out = {}
        for _, frame in ipairs(K.Walk(root())) do
            if frame:IsObjectType("Button") and frame:GetScript("OnClick") then out[#out + 1] = frame end
        end
        return out
    end
    open()
    for i = 1, #Buttons() do
        open()
        local button = Buttons()[i]
        if button then
            local ok, err = pcall(button.GetScript(button, "OnClick"), button, "LeftButton", true)
            K.True(ok, ("%s, button %d: %s"):format(what, i, tostring(err)))
            K.Pump(0.1)
            K.Clean(what .. ", button " .. i)
        end
    end
    KLH.UI.CloseMenus()
end

local function Page() return KLHHubWindow end

local function OpenFaction()
    K.Open("reputation")
    K.Pump(5)
    KLH.RepFinder.OpenFaction(TIMBERMAW)
    KLH.RepFinder.Render()
    K.Pump(3)
end

K.Test("a faction lists its quests, chains and details", function()
    local R = KLH.RepFinder
    OpenFaction()
    Sees(KLHHubWindow, "Timbermaw", "the faction page")
    Sees(KLHHubWindow, "Sim Delivery", "the quest list")
    K.HoverAll(KLHHubWindow, "hover on a faction")
    R.SelectQuest(TIMBERMAW, 90003)
    R.Redraw()
    K.Pump(1)
    Sees(KLHHubWindow, "Sim Hand-in", "the quest detail")
    K.HoverAll(KLHHubWindow, "hover on a quest")
    R.SelectQuest(TIMBERMAW, 90002)
    R.Redraw()
    K.Pump(1)
    Sees(KLHHubWindow, "Sim Follow-up", "the chain")
    K.HoverAll(KLHHubWindow, "hover on a chain")
    K.Later(function() KLH.RoutePlanner.Abort() end)
    ClickAll(Page, "faction page", function()
        R.OpenFaction(TIMBERMAW)
        R.Redraw()
        K.Pump(0.1)
    end)
end)

K.Test("the faction search finds a faction by name", function()
    K.Open("reputation")
    KLH.RepFinder.ShowOverview()
    K.Later(function() KLH.RepFinder.SetSearch("") end)
    Type(Page(), "timber")
    Sees(Page(), "Timbermaw", "the search")
    K.True(not Texts(Page()):find("Thorium", 1, true), "other factions stay listed")
end)

K.Test("the faction search clears with Escape", function()
    K.Open("reputation")
    KLH.RepFinder.ShowOverview()
    Type(Page(), "timber")
    for _, frame in ipairs(K.Walk(Page())) do
        if frame:GetObjectType() == "EditBox" then frame:GetScript("OnEscapePressed")(frame) end
    end
    K.Pump(1)
    Sees(Page(), "Thorium", "the cleared search")
end)

K.Test("a vendor line says who sells and where", function()
    local line = KLH.RepFinder.UI.VendorLine(UIParent)
    K.Later(function() line:Hide() end)
    line:Set({ name = "Sim Vendor", zone = "Winterspring",
        npc = { name = "Sim Vendor", mapID = 1452, x = 0.61, y = 0.38 } }, 300)
    K.True(line.text:GetText():find("Sim Vendor", 1, true), "the vendor's name is missing")
    K.HoverAll(line, "hover on a vendor")
    local marked
    K.Stub(KLH.Waypoints, "Show", function(target) marked = target end)
    line.pin:GetScript("OnClick")(line.pin, "LeftButton")
    K.Pump(0.2)
    K.True(marked, "the pin marks nothing")
end)

K.Test("the map gets a route button", function()
    local button
    local lib = LibStub:NewLibrary("Krowi_WorldMapButtons-1.4", 1)
    K.True(lib, "another map button library is loaded")
    function lib.SetPoints() end
    function lib.Add()
        button = CreateFrame("Button", nil, WorldMapFrame)
        return button
    end
    K.Later(function() WorldMapFrame:Hide() KLH.UI.CloseMenus() end)
    WorldMapFrame:Show()
    K.Pump(0.5)
    K.True(button, "no button on the map")
    K.HoverAll(button, "hover on the map button")
    local items
    K.Stub(KLH.UI, "ContextMenu", function(_, list) items = list end)
    button:GetScript("OnClick")(button, "RightButton")
    K.True(items and #items > 0, "the map button opens no menu")
    button:GetScript("OnClick")(button, "LeftButton")
    K.Pump(1)
end)

K.Test("a planned route shows its stops and stops when confirmed", function()
    local R, RP = KLH.RepFinder, KLH.RoutePlanner
    K.Later(function() RP.Abort() end)
    OpenFaction()
    R.AddFactionToRoute(TIMBERMAW)
    K.Pump(20)
    K.True(RP.LegCount() > 0, "no stops planned: " .. tostring(KLH.RouteMix.LastMessage()))
    K.Open("route")
    Sees(KLHHubWindow, "Sim Giver", "the Route page")
    K.HoverAll(KLHHubWindow, "hover on the route")
    RP.ShowWindow()
    K.Pump(0.5)
    K.HoverAll(UIParent, "hover on the route window")
    WorldMapFrame:Show()
    WorldMapFrame:SetMapID(1448)
    K.Pump(2)
    WorldMapFrame:Hide()
    RP.ConfirmStop()
    local dialog = _G[_G.StaticPopup_Visible("KLH_STOP_ROUTE")]
    K.True(dialog, "Stop does not ask")
    _G[dialog:GetName() .. "Button1"]:Click()
    K.Pump(0.5)
    K.Equal(0, RP.LegCount(), "stops left after Stop")
end)

local function PlannerButton()
    for _, frame in ipairs(K.Walk(UIParent)) do
        if frame:GetObjectType() == "Button" and frame.market then return frame end
    end
end

K.Test("the writ planner finds and shows plans", function()
    local P = KLH.WritPlanner
    K.Later(function()
        A_Admin.FireEvent("AUCTION_HOUSE_CLOSED")
        if KLHWritCratePlannerWindow then KLHWritCratePlannerWindow:Hide() end
    end)
    A_Admin.FireEvent("AUCTION_HOUSE_SHOW")
    P.OpenWindow(false)
    K.Pump(1)
    P.SetMode("favor")
    Type(KLHWritCratePlannerWindow, "40")
    P.Search()
    K.Pump(30)
    local result = P.LastResult()
    K.True(result and result.options and #result.options > 0, "no plan found: " .. tostring(result and result.message))
    P.Pick(1)
    K.Pump(1)
    Sees(KLHWritCratePlannerWindow, "Cheapest", "the planner")
    K.HoverAll(KLHWritCratePlannerWindow, "hover on the planner")
    local lists = 0
    K.Stub(Auctionator.API.v1, "CreateShoppingList", function() lists = lists + 1 end)
    K.Stub(C_Item, "GetItemNameByID", function(id) return "Item " .. id end)
    K.Stub(C_Item, "GetItemInfo", function(id) return "Item " .. tostring(id) end)
    P.CreateList()
    K.Pump(1)
    K.Equal(1, lists, "shopping lists made")
end)

K.Test("the writ button docks at the auction house and opens the planner", function()
    K.Later(function() A_Admin.FireEvent("AUCTION_HOUSE_CLOSED") end)
    A_Admin.FireEvent("AUCTION_HOUSE_SHOW")
    K.Pump(3)
    local button = PlannerButton()
    K.True(button, "no button at the auction house")
    K.Equal(AuctionHouseFrame, button:GetParent(), "window it sits on")
    K.HoverAll(button, "hover on the writ button")
    button:Click()
    K.True(KLHWritCratePlannerWindow:IsShown(), "the button does not open the planner")
    A_Admin.FireEvent("AUCTION_HOUSE_CLOSED")
    K.Pump(0.5)
    K.True(not KLHWritCratePlannerWindow:IsShown(), "the planner stays open after the auction house")
    K.True(not PlannerButton(), "the button stays after the auction house")
end)

K.Test("the writ button follows TradeSkillMaster's window and can be dragged", function()
    local settings, open = KLH.GetSettings("WritCratePlanner"), false
    K.Stub(TSM_API, "IsUIVisible", function(name) return open and name == "AUCTION" end)
    K.Stub(settings, "ahButtonPoint", nil)
    local window = CreateFrame("Frame", nil, UIParent)
    window:SetSize(900, 500)
    window:SetPoint("CENTER")
    window:SetMovable(true)
    window:EnableMouse(true)
    window:SetToplevel(true)
    window:Hide()
    K.Stub(_G, tostring(window), window)
    K.Later(function()
        A_Admin.FireEvent("AUCTION_HOUSE_CLOSED")
        window:Hide()
    end)
    A_Admin.FireEvent("AUCTION_HOUSE_SHOW")
    K.Pump(1)
    open = true
    window:Show()
    K.Pump(1)
    local button = PlannerButton()
    K.True(button, "no button beside TradeSkillMaster")
    K.Equal(window, (select(2, button:GetPoint(1))), "docked to")
    window:Hide()
    K.Pump(1)
    K.Equal(UIParent, (select(2, button:GetPoint(1))), "undocked to")
    button:GetScript("OnDragStart")(button)
    button:GetScript("OnDragStop")(button)
    K.True(type(settings.ahButtonPoint) == "table", "the dragged place is not kept")
end)

K.Test("the route entry plans, runs and stops", function()
    local RP = KLH.RoutePlanner
    local spec = KLH.features.TurnInRoute
    local helper = spec.hub.helper
    K.Later(function() RP.Abort() KLH.RepFinder.ShowOverview() end)
    K.Equal(nil, spec.hub.running(), "running without a route")
    helper.toggle()
    K.Pump(5)
    OpenFaction()
    KLH.RepFinder.AddFactionToRoute(TIMBERMAW)
    K.Pump(20)
    K.True(helper.running(), "a planned route does not run")
    K.True(spec.hub.running().detail:find(RP.LegCount() .. " stop", 1, true), "running entry: " .. spec.hub.running().detail)
    A_Admin.FireEvent("QUEST_LOG_UPDATE")
    K.Pump(0.5)
    helper.toggle()
    K.True(_G.StaticPopup_Visible("KLH_STOP_ROUTE"), "Stop does not ask")
    _G.StaticPopup_Hide("KLH_STOP_ROUTE")
end)

K.Test("Crafting ranks recipes by gold", function()
    K.Open("crafting")
    K.Pump(30)
    local model, last = KLH.CraftDemand.View.Model(), nil
    K.Equal("ready", model.state, "state of the scan")
    local ranked = model.sections[1].rows
    K.True(#ranked > 20, "only " .. #ranked .. " recipes ranked")
    for _, row in ipairs(ranked) do
        K.True(not last or row.e.gold <= last, "a recipe with more gold comes later")
        last = row.e.gold
    end
    local drawn = {}
    for _, frame in ipairs(K.Walk(KLHHubWindow)) do
        if frame.row and frame.row.item then drawn[frame.row.item] = true end
    end
    for i = 1, 5 do K.True(drawn[ranked[i].entry.item], "recipe " .. i .. " is not drawn") end
    K.HoverAll(KLHHubWindow, "hover on Crafting")
end)

K.Test("a teaching item names its vendor and marks it", function()
    local Teach = KLH.CraftDemand.TeachTool
    local row = CreateFrame("Frame", nil, UIParent)
    row:SetSize(200, 20)
    row:SetPoint("CENTER")
    K.Later(function() row:Hide() KLH.UI.CloseMenus() end)
    local tool = Teach.Create(row)
    tool:SetPoint("LEFT")
    Teach.Set(tool, 16224)
    local text = {}
    for _, line in ipairs(Teach.Lines(tool)) do text[#text + 1] = tostring(line[1] or line.left) end
    K.True(table.concat(text, " "):find("mark on the map", 1, true), "no hint to mark: " .. table.concat(text, " "))
    K.HoverAll(row, "hover on a teaching item")
    local marked
    K.Stub(KLH.Waypoints, "Show", function(target) marked = target end)
    K.Stub(_G, "IsControlKeyDown", function() return true end)
    K.True(Teach.Click(tool), "Ctrl+click does nothing")
    K.Equal(1452, marked and marked.mapID, "map of the mark")
end)

K.Test("the crate buttons aim at the right bag slots", function()
    local U, crate = KLH.WritUse, KLH.Data.UnlabeledCrate.itemID
    local slots = { { bag = 0, slot = 1, itemID = crate, count = 1 } }
    K.Stub(KLH.Bags, "Count", function() return 1 end)
    K.Stub(KLH.Bags, "List", function() return slots end)
    K.Stub(_G, "SpellIsTargeting", function() return false end)
    for _, name in ipairs({ "KLHApplyReceiptButton", "KLHFillCrateButton" }) do
        local button = _G[name]
        K.True(button, name .. " is missing")
        local said = K.Printed(function() button:GetScript("PreClick")(button) end)
        K.True(said ~= "", name .. " says nothing without a match")
        button:GetScript("PostClick")(button)
    end
    local labeled = KLH.Data.WaylaidCrates[1]
    local bundle = labeled.bundles[1]
    slots = {
        { bag = 0, slot = 1, itemID = crate, count = 1 },
        { bag = 0, slot = 3, itemID = KLH.Data.DeliveryReceipt, count = 1 },
        { bag = 1, slot = 5, itemID = labeled.itemID, count = 1 },
        { bag = 2, slot = 7, itemID = bundle.itemID, count = bundle.count },
    }
    local function Aim(name)
        K.Pump(30)
        local button = _G[name]
        button:GetScript("PreClick")(button)
        return ("%s > %s %s"):format(tostring(button:GetAttribute("item")), tostring(button:GetAttribute("target-bag")),
            tostring(button:GetAttribute("target-slot")))
    end
    K.Equal("item:262902 > 0 1", Aim("KLHApplyReceiptButton"), "receipt")
    K.Equal("1 5 > 2 7", Aim("KLHFillCrateButton"), "fill")
    local made = {}
    K.Stub(_G, "GetMacroIndexByName", function(name) return made[name] or 0 end)
    K.Stub(_G, "GetNumMacros", function() return 0 end)
    K.Stub(_G, "CreateMacro", function(name) made[name] = 1 made[#made + 1] = name return #made end)
    K.Stub(_G, "ShowMacroFrame", function() end)
    K.True(U.MakeMacros(), "no macros made")
    K.Equal(2, #made, "macros made")
end)
