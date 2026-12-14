local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local LIST_REP, LIST_FAVOR = "KLH Writs", "KLH Crates"

local function Api()
    local A = _G.Auctionator
    return type(A) == "table" and type(A.API) == "table" and A.API.v1 or nil
end

local LIST = {
    auctionator = { label = "Create Auctionator list", tip = "Makes an Auctionator shopping list of the plan." },
    tsm = { label = "Copy TSM search", tip = "Shows the plan as a TradeSkillMaster Shopping search to copy." },
}
local NO_LIST = "Auctionator's shopping list API changed; update Auctionator or Klausi's Little Helpers."

function P.Usable()
    return ns.Prices.Usable()
end

--- What the list button makes: an Auctionator shopping list while Auctionator offers one, else a TSM search.
function P.ListKind()
    local auc = Api()
    if auc and auc.CreateShoppingList and auc.ConvertToSearchString then return "auctionator" end
    return ns.Tsm.Available() and "tsm" or nil
end

function P.ListTexts()
    local kind = P.ListKind()
    return LIST[kind or "auctionator"], not kind and NO_LIST or nil
end

function P.SearchString(terms)
    local parts = {}
    for _, t in ipairs(terms) do
        local name = type(t.name) == "string" and t.name:match("^%s*(.-)%s*$") or ""
        local count = type(t.count) == "number" and math.floor(t.count) or 0
        if name:find("[;/]") then name = type(t.itemID) == "number" and ("i:%d"):format(t.itemID) or "" end
        if name ~= "" and count >= 1 then
            parts[#parts + 1] = name:find("^i:") and ("%s/x%d"):format(name, count) or ("%s/exact/x%d"):format(name, count)
        end
    end
    return table.concat(parts, ";")
end

function P.MissingNames(terms)
    local item = _G.C_Item
    local missing = {}
    if not (item and item.GetItemNameByID and item.RequestLoadItemDataByID) then return missing end
    for _, t in ipairs(terms) do
        local name = item.GetItemNameByID(t.itemID)
        if not (type(name) == "string" and name ~= "") then missing[t.itemID] = true end
    end
    return missing
end

local NAME_WAIT = 2
local nameWait, nameFrame, nameResult, nameView
local function OpenListSource() end

function P.CancelNames()
    nameWait, nameResult, nameView = nil, nil, nil
    if nameFrame then nameFrame:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end
end

function P.OpenShoppingList(name)
    local ah, tab = _G.AuctionHouseFrame, _G.AuctionatorTabs_Shopping
    if not (ah and ah.IsShown and ah:IsShown() and type(tab) == "table" and tab.Click) then return false end
    tab:Click()
    pcall(function()
        local A = _G.Auctionator
        local list = A.Shopping.ListManager:GetByName(name)
        if not list then return end
        A.EventBus:RegisterSource(OpenListSource, "KlausisLittleHelpers shopping list")
        A.EventBus:Fire(OpenListSource, A.Shopping.Tab.Events.ListSearchRequested, list)
        A.EventBus:UnregisterSource(OpenListSource)
    end)
    return true
end

local function FinishNames()
    local result, view = nameResult, nameView
    P.CancelNames()
    local last = P.LastResult()
    if last == result and (last.view or last) == view then P.CreateList(true) end
end

local function WaitForNames(missing, result, view)
    for itemID in pairs(missing) do _G.C_Item.RequestLoadItemDataByID(itemID) end
    nameWait, nameResult, nameView = missing, result, view
    if not nameFrame then
        nameFrame = CreateFrame("Frame")
        nameFrame:SetScript("OnEvent", function(_, _, itemID)
            if not nameWait then return end
            nameWait[itemID] = nil
            if next(nameWait) == nil then FinishNames() end
        end)
    end
    nameFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(NAME_WAIT, function() if nameWait == missing then FinishNames() end end)
    else
        ns.Print(("Loading item names: click %s again."):format((P.ListTexts()).label))
    end
end

function P.CreateList(retried)
    local last = P.LastResult()
    if P.Stale(last) then
        ns.Print("Progress changed - search again before shopping.")
        if last then P.Show(last) end
        return
    end
    local kind = P.ListKind()
    local r = last and (last.view or last)
    if not kind then
        ns.Print(NO_LIST)
        return
    end
    if not (r and r.plan and #r.plan.lines > 0) then
        ns.Print("No plan to shop for.")
        return
    end
    local shopping = P.ShoppingTerms(r.plan, r.input.owned, r.bundleOf, r.input.onQuest)
    if #shopping == 0 then
        ns.Print("You already own everything on this plan.")
        return
    end
    if retried ~= true then
        if nameWait then return end
        local missing = P.MissingNames(shopping)
        if next(missing) then
            WaitForNames(missing, last, r)
            return
        end
    end
    if kind == "tsm" then
        ns.UI.CopyText("KLH_WRIT_TSM_SEARCH", {
            text = "Copy this into the search box of TradeSkillMaster's Shopping tab.",
            value = P.SearchString(shopping),
        })
        return
    end
    local auc, caller = Api(), ns.WritState.CALLER
    local terms = {}
    for _, t in ipairs(shopping) do
        terms[#terms + 1] = auc.ConvertToSearchString(caller, { searchString = t.name, isExact = true, quantity = t.count })
    end
    local name = r.mode == "favor" and LIST_FAVOR or LIST_REP
    auc.CreateShoppingList(caller, name, terms)
    if P.TsmFront() then
        ns.Print(("Auctionator list %s: %s. Switch to the default auction house window to open it."):format(name, P.Plural(#terms, "item")))
        return
    end
    ns.Print(("Auctionator list %s: %s."):format(name, P.Plural(#terms, "item")))
    P.OpenShoppingList(name)
end
