local _, ns = ...

ns.Books = ns.Books or {}
local B = ns.Books

local NO_FINISHER = "Hand in at the librarian in your capital."
local EVENTS = {
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "GET_ITEM_INFO_RECEIVED",
}

local states, dirty, scheduled, eventFrame, bookItems, named, forceRender
local namesStale, renamedPending = true, false
local progress, progressStale, hubDirty = nil, true, false

local Plain = ns.Plain.Value

function B.MapKnown(mapID)
    return ns.Waypoints.MapKnown(mapID)
end

function B.Continent()
    local TV = ns.RouteTravel
    if not (TV and TV.PlayerContinent) then return nil, false end
    return TV.PlayerContinent()
end

local function ReadQuest(facts, quest)
    if Plain(C_QuestLog.IsQuestFlaggedCompleted(quest)) == true then facts.completed[quest] = true end
    if type(Plain(C_QuestLog.GetLogIndexForQuestID(quest))) == "number" then
        facts.inLog[quest] = true
        if Plain(C_QuestLog.IsComplete(quest)) == true then facts.complete[quest] = true end
    end
end

function B.Facts()
    local data = ns.Data.Books
    local level = Plain(UnitLevel("player"))
    local continent, inInstance = B.Continent()
    local facts = {
        completed = {}, inLog = {}, complete = {}, items = {},
        continent = continent, inInstance = inInstance, level = type(level) == "number" and level or 0,
    }
    for _, book in ipairs(data.list) do
        ReadQuest(facts, book.quest)
        local count = Plain(C_Item.GetItemCount(book.item, true))
        facts.items[book.item] = type(count) == "number" and count or 0
    end
    for _, m in ipairs(data.milestones or {}) do ReadQuest(facts, m.quest) end
    return facts
end

local function Refresh()
    local facts = B.Facts()
    states = ns.BooksLogic.States(ns.Data.Books.list, facts)
    dirty = false
    return facts
end

function B.States()
    if dirty or not states then Refresh() end
    return states
end

local function Named()
    if named and not namesStale then return named end
    named, namesStale, renamedPending = {}, false, true
    for i, book in ipairs(ns.Data.Books.list) do
        local copy = {}
        for k, v in pairs(book) do copy[k] = v end
        local name = Plain(C_Item.GetItemNameByID(book.item))
        if type(name) == "string" and name ~= "" then copy.name = name end
        named[i] = copy
    end
    return named
end

function B.NamedBooks()
    return Named()
end

function B.View()
    local view = ns.CharData("books")
    if view.hideDone == nil then view.hideDone = false end
    if type(view.collapsed) ~= "table" then view.collapsed = {} end
    return view
end

local function Shown()
    local window = B.window
    return window ~= nil and window:IsShown()
end

local function SameFlat(a, b)
    for k, v in pairs(a) do
        if type(v) ~= "table" and b[k] ~= v then return false end
    end
    for k, v in pairs(b) do
        if type(v) ~= "table" and a[k] == nil then return false end
    end
    return true
end

local function Unchanged(old, new)
    if not old then return false end
    local of, nf = old.facts, new.facts
    if of.continent ~= nf.continent or of.inInstance ~= nf.inInstance or of.level ~= nf.level then return false end
    return SameFlat(of.completed, nf.completed) and SameFlat(old.states, new.states) and SameFlat(old.progress, new.progress)
        and SameFlat(old.progress.next or {}, new.progress.next or {})
end

local function StoreProgress(new, notify)
    local old = progress
    progress, progressStale = new, false
    if notify and old and not (SameFlat(old, new) and SameFlat(old.next or {}, new.next or {})) then hubDirty = true end
end

local function NotifyHub()
    if not hubDirty then return end
    hubDirty = false
    if ns.Hub then ns.Hub.Refresh() end
end

function B.Progress(notify)
    if progress and not progressStale then return progress end
    local data = ns.Data.Books
    if not (data and ns.BooksLogic) then return end
    local facts = B.Facts()
    StoreProgress(ns.BooksLogic.Progress(Named(), ns.BooksLogic.States(data.list, facts), facts), notify)
    return progress
end

function B.Rebuild(force)
    local facts = Refresh()
    local books = Named()
    local model = { books = books, states = states, facts = facts, progress = ns.BooksLogic.Progress(books, states, facts) }
    local changed = renamedPending or not Unchanged(B.model, model)
    B.model = model
    StoreProgress(model.progress, true)
    if force or changed then
        if Shown() then B.window:Render(model) end
        renamedPending = false
    end
    if changed then
        hubDirty = false
        if ns.Hub then ns.Hub.Refresh() end
    else
        NotifyHub()
    end
    return model
end

local function Flush()
    scheduled = false
    if Shown() then
        if dirty then B.Rebuild(forceRender) end
        forceRender = false
    elseif dirty and B.model and ns.Hub and ns.Hub.IsShown() then
        B.Rebuild()
    end
    if progressStale and ns.Hub and ns.Hub.IsShown() then B.Progress(true) end
    NotifyHub()
end

local function MarkDirty()
    dirty, progressStale = true, true
    if scheduled then return end
    scheduled = true
    C_Timer.After(0, Flush)
end

local function IsBookItem(item)
    if not bookItems then
        bookItems = {}
        for _, book in ipairs(ns.Data.Books.list) do bookItems[book.item] = true end
    end
    return type(Plain(item)) == "number" and bookItems[item] == true
end

local function OnEvent(_, event, arg)
    if event == "GET_ITEM_INFO_RECEIVED" then
        if not IsBookItem(arg) then return end
        namesStale = true
    end
    MarkDirty()
end

local function Redraw()
    if Shown() and B.model then B.window:Render(B.model) end
end

function B.Toggle()
    if ns.Hub then ns.Hub.Toggle("books") end
end

local function GroupOf(quest)
    local groups = ns.BooksLogic.Groups(Named(), B.States(), {})
    for _, g in ipairs(groups) do
        for _, book in ipairs(g.rows) do
            if book.quest == quest then return g.id end
        end
    end
end

function B.ShowPage(target)
    local quest = type(target) == "table" and target.quest
    local group = type(quest) == "number" and GroupOf(quest)
    if group then
        B.View().collapsed[group] = nil
        B.window:Focus(quest)
    end
    B.Rebuild(true)
    if group then B.window.focus = nil end
end

function B.HubCount()
    local p = B.Progress()
    if p and p.total > 0 then
        return p.handedIn .. "/" .. p.total, p.handedIn >= p.total and "done" or nil
    end
end

local function Questie()
    local loader = _G.QuestieLoader
    if not ns.QuestieReady() then return nil end
    if not (loader and loader.ImportModule) then return nil end
    local db, zones, distance = loader:ImportModule("QuestieDB"), loader:ImportModule("ZoneDB"), loader:ImportModule("DistanceUtils")
    if type(db) == "table" and type(db.GetQuest) == "function" and type(zones) == "table"
        and type(zones.GetUiMapIdByAreaId) == "function" and type(distance) == "table"
        and type(distance.GetNearestFinisherOrStarter) == "function" then
        return db, zones, distance
    end
end

function B.HandIn(questId)
    local db, zones, distance = Questie()
    if not ns.QuestieReady() and Shown() then
        ns.OnQuestieReady("Books", function() forceRender = true; MarkDirty() end, Shown)
    end
    local quest = db and questId and db.GetQuest(questId)
    if not (quest and quest.Finisher) then return NO_FINISHER end
    local spawn, areaId, name = distance.GetNearestFinisherOrStarter(quest.Finisher)
    local mapID = spawn and areaId and zones:GetUiMapIdByAreaId(areaId)
    if not mapID then return NO_FINISHER end
    name = name or "?"
    local info = Plain(C_Map.GetMapInfo(mapID))
    local zone = info and Plain(info.name)
    local text = "Hand in to " .. name .. (type(zone) == "string" and (" (" .. zone .. ")") or "")
    return text, { mapID = mapID, x = spawn[1] / 100, y = spawn[2] / 100, title = name }
end

local function HubToday()
    local p = B.Progress()
    if not p then return end
    local parts = {}
    if p.toHandIn > 0 then parts[1] = p.toHandIn .. " ready to hand in" end
    local reward = p.next
    if reward and reward.ready and not reward.level then parts[#parts + 1] = "Reward ready: " .. reward.name end
    if #parts == 0 then return end
    return { {
        text = "Library Books", detail = table.concat(parts, ns.UI.Style.SEP), icon = "hubBooks", section = "books",
        value = p.toHandIn > 0 and tostring(p.toHandIn) or nil,
    } }
end

local function HubState()
    local p = B.Progress()
    if not p then return end
    if p.remaining > 0 then return p.remaining .. " to find" end
    if p.found > 0 then return "Every book is found." end
    return "Every book is handed in."
end

function B.HubCell()
    local p = B.Progress()
    if not (p and p.total > 0) then return end
    local format = ns.UI.FormatNumber
    local reward = p.next
    local detail
    if not reward then detail = "Rewards complete"
    elseif reward.ready then detail = reward.level and "Reward: level " .. reward.level or "Reward ready"
    else detail = format(reward.need) .. " to next reward" end
    local ticks = {}
    local data = ns.Data.Books
    for i, m in ipairs(data and data.milestones or {}) do ticks[i] = m.books / p.total end
    return {
        title = "Books", section = "books", value = format(p.handedIn) .. " / " .. format(p.total), cur = p.handedIn, max = p.total, ticks = ticks,
        detail = detail, detail2 = p.found > 0 and format(p.found) .. " found" or nil, tip = reward and "Next reward: " .. reward.name or nil,
    }
end

ns.RegisterFeature({
    key = "Books",
    title = "Library Books",
    pageOrder = 4, uses = { "Guidance" },
    description = "Lists the 40 library books of WoW Forever with what you have found and handed in, marks the rest on the map and routes to them.",
    help = "Open with /klh books, a key binding or Open on the Helpers page. The pin on a book marks it; the pin above the list marks"
        .. " every book you still need. Route plans the fastest way to them on this continent or on all.",
    launcher = { text = "Library Books", onClick = B.Toggle },
    hub = { section = B.HubSection, today = HubToday, progress = B.HubCell, helper = { state = HubState } },
    optional = { "Questie" },
    optionalReason = { Questie = "routes" },
    alwaysOn = true,
    commands = { "books" },
    enable = function()
        if eventFrame then return end
        ns.RegisterSlashCommand("books", B.Toggle)
        B.RegisterRoutes()
        eventFrame = _G.CreateFrame("Frame")
        for _, event in ipairs(EVENTS) do eventFrame:RegisterEvent(event) end
        eventFrame:SetScript("OnEvent", OnEvent)
        if ns.Waypoints then
            ns.Waypoints.OnChanged(B, Redraw)
            ns.Waypoints.OnProviderChanged(B, Redraw)
        end
    end,
})
