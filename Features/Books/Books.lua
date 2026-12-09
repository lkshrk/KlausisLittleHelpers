local _, ns = ...

ns.Books = ns.Books or {}
local B = ns.Books

local NO_FINISHER = "Hand in at the librarian in your capital."
local NOT_AVAILABLE = "Library Books window is not available."
local EVENTS = {
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "GET_ITEM_INFO_RECEIVED",
}

local states, synced, dirty, scheduled, window, eventFrame, bookItems, named, forceRender
local namesStale, renamedPending = true, false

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
    local first = states == nil
    states = ns.BooksLogic.States(ns.Data.Books.list, facts)
    if first then synced = states end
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

local function Shown()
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
    return SameFlat(old.states, new.states) and SameFlat(old.progress, new.progress)
        and SameFlat(old.progress.next or {}, new.progress.next or {})
end

function B.Rebuild(force)
    local facts = Refresh()
    local books = Named()
    local model = { books = books, states = states, facts = facts, progress = ns.BooksLogic.Progress(books, states, facts) }
    local same = not (force or renamedPending) and Unchanged(B.model, model)
    B.model = model
    if Shown() and not same then window:Render(model); renamedPending = false end
    return model
end

local function Flush()
    scheduled = false
    if Shown() then
        if dirty then B.Rebuild(forceRender) end
        forceRender = false
    elseif dirty and B.RouteActive() then
        Refresh()
    end
    if not states then return end
    B.SyncRoute(ns.BooksLogic.NewlyFound(synced, states))
    synced = states
end

local function MarkDirty()
    dirty = true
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
    if Shown() and B.model then window:Render(B.model) end
end

function B.Toggle()
    if not window then
        if not B.CreateWindow then
            ns.Print(NOT_AVAILABLE)
            return
        end
        window = B.CreateWindow()
    end
    if window:IsShown() then
        window:Hide()
        return
    end
    window:Show()
    B.Rebuild(true)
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

ns.RegisterFeature({
    key = "Books",
    title = "Library Books",
    tab = "helpers",
    description = "Lists the 40 library books of WoW Forever with what you have found and handed in, marks the rest on the map and routes to them.",
    help = "Open with /klh books, a key binding or the helpers menu. The pin on a book marks it; the pin above the list marks"
        .. " every book you still need. Route plans the fastest way to them on this continent or on all.",
    launcher = { text = "Library Books", onClick = B.Toggle },
    optional = { "TomTom", "Questie" },
    optionalReason = { TomTom = "waypoints", Questie = "routes" },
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
