local core = { Data = {} }
assert(loadfile("Core/Schema.lua"))("KlausisLittleHelpers", core)
assert(loadfile("Core/Core.lua"))("KlausisLittleHelpers", core)
eq(core.FEATURE_CLIENTS.Books, "forever", "Library Books runs on Forever only")

local tocOrder, tocIndex = {}, 0
for line in io.lines("KlausisLittleHelpers.toc") do
    tocIndex = tocIndex + 1
    tocOrder[line:gsub("%s+$", "")] = tocIndex
end
ok(tocOrder["Features\\Books\\Books.lua"], "Books.lua is in the TOC")
ok((tocOrder["Features\\Books\\Books.lua"] or 0) > (tocOrder["Features\\Books\\Route.lua"] or math.huge), "Books.lua loads after Route.lua")
ok((tocOrder["Features\\Books\\Books.lua"] or 0) > (tocOrder["Features\\TurnInRoute\\TurnInRoute.lua"] or math.huge),
    "Books enables after the Turn-in Route, whose restore waits for the books sources")

ns.Data.Books = {
    continents = { [1415] = "Eastern Kingdoms" },
    zones = { [10] = { name = "Westfall", continent = 1415 } },
    milestones = { { books = 1, quest = 900, name = "Friend" } },
    list = {
        { quest = 1, item = 101, name = "Book A", spots = { { mapID = 10, x = 0.1, y = 0.1 } } },
        { quest = 2, item = 102, name = "Book B", spots = { { mapID = 10, x = 0.2, y = 0.2 } } },
        { quest = 3, item = 103, name = "Book C", notLive = true, spots = {} },
    },
}

local completed, logIndex, complete, counts, names = {}, {}, {}, {}, { [101] = "Real Book A" }
local secret = {}
_G.issecretvalue = function(v) return v == secret end
_G.C_QuestLog = {
    IsQuestFlaggedCompleted = function(q) return completed[q] or false end,
    GetLogIndexForQuestID = function(q) return logIndex[q] end,
    IsComplete = function(q) return complete[q] or false end,
}
_G.C_Item = {
    GetItemCount = function(item, bank) eq(bank, true, "counts include the bank"); return counts[item] or 0 end,
    GetItemNameByID = function(item) return names[item] end,
}
local bestMap, inInstance, mapInfo = 1436, false, { [10] = { mapID = 10, name = "Westfall" } }
_G.C_Map = {
    GetBestMapForUnit = function(unit) eq(unit, "player"); return bestMap end,
    GetMapInfo = function(id) return mapInfo[id] end,
}
_G.IsInInstance = function() return inInstance end
local level = 30
_G.UnitLevel = function() return level end
local timers = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function RunTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local frames = {}
_G.CreateFrame = function()
    local f = { events = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(name, fn) self[name] = fn end
    frames[#frames + 1] = f
    return f
end

addon("Features/Books/Logic.lua")
local L = ns.BooksLogic
eq(#L.NewlyFound(nil, { [1] = "inBags" }), 0, "nothing before, nothing newly found")

local specs, commands, printed = {}, {}, {}
ns.RegisterFeature = function(spec) specs[#specs + 1] = spec end
ns.RegisterSlashCommand = function(name, fn) commands[name] = fn end
ns.Print = function(msg) printed[#printed + 1] = msg end
local stopped, active = {}, false
ns.RouteTravel = { PlayerContinent = function()
    if inInstance then return nil, true end
    return bestMap == 1436 and 1415 or nil, false
end }
ns.RouteState = { Meta = function() return { keys = { "books-all" } } end }
local registeredSources = {}
ns.RoutePlanner = {
    RegisterSource = function(key) registeredSources[#registeredSources + 1] = key end,
    Active = function() return active end,
    Ready = function() return true end,
    StopDone = function(quest) stopped[#stopped + 1] = quest end,
}
local onChanged
addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua")
ns.Waypoints.OnChanged = function(owner, fn) onChanged = { owner = owner, fn = fn } end

addon("Features/Books/Route.lua")
addon("Features/Books/Books.lua")
local B = ns.Books
eq(#specs, 1, "one feature")
local spec = specs[1]
eq(spec.key, "Books"); eq(spec.title, "Library Books"); eq(spec.tab, "helpers"); eq(spec.alwaysOn, true)
eq(spec.description, "Lists the 40 library books of WoW Forever with what you have found and handed in, marks the rest on the map and routes to them.")
eq(spec.help, "Open with /klh books, a key binding or Open on the Helpers page. The pin on a book marks it; the pin above the list marks every book you still need. Route plans the fastest way to them on this continent or on all.")
eq(spec.launcher.text, "Library Books"); eq(spec.launcher.onClick, B.Toggle)
eq(spec.optional[1], "TomTom"); eq(spec.optional[2], "Questie")
eq(spec.optionalReason.TomTom, "waypoints"); eq(spec.optionalReason.Questie, "routes")
eq(spec.commands[1], "books"); eq(spec.options, nil, "no options page"); eq(spec.defaults, nil, "no profile settings")

spec.enable()
eq(commands.books, B.Toggle, "/klh books toggles the window")
eq(#registeredSources, 2, "enable registers both book routes")
eq(#frames, 1, "one event frame")
local frame = frames[1]
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "GET_ITEM_INFO_RECEIVED" }) do
    ok(frame.events[e], "listens to " .. e)
end
eq(onChanged and onChanged.owner, B, "waypoint changes redraw the window")
spec.enable()
eq(#frames, 1, "enable twice keeps one frame")

completed[1], counts[102], logIndex[900], complete[900] = true, 1, 4, true
local facts = B.Facts()
eq(facts.completed[1], true); eq(facts.completed[2], nil)
eq(facts.items[102], 1); eq(facts.items[101], 0)
eq(facts.inLog[900], true, "milestone quests are read too"); eq(facts.complete[900], true)
eq(facts.continent, 1415); eq(facts.level, 30); eq(facts.inInstance, false)
inInstance = true
local inside = B.Facts()
eq(inside.continent, nil, "no continent inside an instance"); eq(inside.inInstance, true, "the facts say the player is inside")
inInstance = false
local travel = ns.RouteTravel
ns.RouteTravel = nil
local good, noTravel = pcall(B.Facts)
ok(good, "facts without the planner do not error"); eq(good and noTravel.continent, nil, "no planner, no continent")
eq(noTravel.inInstance, false)
ns.RouteTravel = travel
level = secret
eq(B.Facts().level, 0, "a secret level is dropped")
level = 30
completed[2] = secret
eq(B.Facts().completed[2], nil, "a secret completion is dropped")
completed[2] = nil

eq(B.MapKnown(10), true); eq(B.MapKnown(11), false)

local window = { shown = false, renders = 0 }
function window:Show() self.shown = true end
function window:Hide() self.shown = false end
function window:IsShown() return self.shown end
function window:Render(model) self.renders = self.renders + 1; self.model = model end

local hubRefreshes, otherPage = 0, false
ns.Hub = {
    Toggle = function()
        if window.shown then window:Hide() else window:Show(); B.ShowPage(nil) end
    end,
    IsShown = function() return window.shown or otherPage end,
    Refresh = function() hubRefreshes = hubRefreshes + 1 end,
    Current = function() return window.shown and "books" or nil end,
}
B.window = window

active = true
B.Toggle()
eq(window.shown, true, "toggle opens")
eq(window.renders, 1, "opening rebuilds and renders")
eq(#stopped, 0, "the first rebuild has nothing before it and syncs nothing")
local states = B.States()
eq(states[1], "done"); eq(states[2], "inBags"); eq(states[3], "notLive")
counts[102] = 0
eq(B.States()[2], "inBags", "States returns the cached states")
local model = B.model
ok(model and model.states and model.progress and model.books and model.facts, "the model holds states, progress, books and facts")
eq(model.progress.handedIn, 1)
eq(model.books[1].name, "Real Book A", "names come from the client")
eq(model.books[2].name, "Book B", "else from the data")
eq(ns.Data.Books.list[1].name, "Book A", "the data keeps its own name")
eq(B.NamedBooks()[1].name, "Real Book A", "routes get the client's book names")
eq(B.NamedBooks()[2].name, "Book B")
eq(model.facts.continent, 1415); eq(model.continent, nil, "the continent lives in the facts")

frame.OnEvent(frame, "QUEST_LOG_UPDATE")
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
frame.OnEvent(frame, "QUEST_ACCEPTED", 2)
eq(#timers, 1, "three events schedule one rebuild")
RunTimers()
eq(window.renders, 2, "three events give one rebuild")
eq(B.States()[2], "missing", "the rebuild refreshes the states")
eq(#stopped, 0, "a book lost is not found")
RunTimers()
eq(window.renders, 2, "nothing pending")

onChanged.fn()
eq(window.renders, 3, "a waypoint change redraws the shown window")

B.Toggle()
eq(window.shown, false, "toggle closes")
counts[102] = 1
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
RunTimers()
eq(window.renders, 3, "no render while hidden")
eq(#stopped, 1, "a book found while hidden leaves the books route"); eq(stopped[1], 2)
onChanged.fn()
eq(window.renders, 3, "no redraw while hidden")

active = false
counts[102] = 0
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
RunTimers()
counts[102] = 1
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
RunTimers()
eq(#stopped, 1, "no route, no sync")
B.Toggle()
eq(window.renders, 4, "reopening rebuilds")
eq(B.model.states[2], "inBags")

B.Toggle()
active = false
counts[102] = 0
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
RunTimers()
eq(B.States()[2], "missing", "States refreshes stale states while hidden without a route")
active = true
frame.OnEvent(frame, "QUEST_LOG_UPDATE")
RunTimers()
local stopCount = #stopped
counts[102] = 1
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
eq(B.States()[2], "inBags", "States refreshes before the flush")
eq(#stopped, stopCount, "States never syncs the route")
RunTimers()
eq(#stopped, stopCount + 1, "the next flush still sees the newly found book"); eq(stopped[#stopped], 2)
frame.OnEvent(frame, "QUEST_LOG_UPDATE")
RunTimers()
eq(#stopped, stopCount + 1, "a found book leaves the route once")
active = false

frame.OnEvent(frame, "GET_ITEM_INFO_RECEIVED", 999)
eq(#timers, 0, "a non-book item name changes nothing")
frame.OnEvent(frame, "GET_ITEM_INFO_RECEIVED", secret)
eq(#timers, 0, "a secret item id is ignored")
frame.OnEvent(frame, "GET_ITEM_INFO_RECEIVED", nil)
eq(#timers, 0, "no item id is ignored")
B.Toggle()
names[102] = "Real Book B"
frame.OnEvent(frame, "GET_ITEM_INFO_RECEIVED", 102)
eq(#timers, 1, "a book name arriving schedules a rebuild")
RunTimers()
eq(window.model.books[2].name, "Real Book B", "a late name replaces the data name")
local rendersNow, namesAsked = window.renders, 0
local realName = _G.C_Item.GetItemNameByID
_G.C_Item.GetItemNameByID = function(item) namesAsked = namesAsked + 1; return realName(item) end
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
RunTimers()
eq(window.renders, rendersNow, "an event that changes nothing does not redraw"); eq(namesAsked, 0, "and asks for no names")
level = 31
frame.OnEvent(frame, "PLAYER_ENTERING_WORLD")
RunTimers()
eq(window.renders, rendersNow + 1, "a level change redraws")
level = 30
frame.OnEvent(frame, "GET_ITEM_INFO_RECEIVED", 101)
RunTimers()
eq(window.renders, rendersNow + 2, "a book name arriving redraws"); eq(namesAsked, 3, "and reads the names again")
_G.C_Item.GetItemNameByID = realName
names[101] = "Renamed Book A"
frame.OnEvent(frame, "GET_ITEM_INFO_RECEIVED", 101)
B.NamedBooks()
RunTimers()
local renamedShown
for _, book in ipairs(window.model.books) do if book.item == 101 then renamedShown = book.name end end
eq(renamedShown, "Renamed Book A", "a name read first by a route collect still redraws the window")
eq(window.renders, rendersNow + 3, "and renders once")

window:Hide()
otherPage, active = true, true
counts[102] = 0
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
RunTimers()
eq(B.model.states[2], "missing", "the model follows a lost book while another page shows")
counts[102] = 1
local rendersHidden, refreshesBefore, stoppedBefore = window.renders, hubRefreshes, #stopped
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
RunTimers()
eq(stopped[#stopped], 2, "a found book leaves the route while another page shows"); eq(#stopped, stoppedBefore + 1)
eq(window.renders, rendersHidden, "no render while hidden")
eq(B.model.states[2], "inBags", "the model stays current")
eq(hubRefreshes, refreshesBefore + 1, "the rail redraws once")
frame.OnEvent(frame, "QUEST_LOG_UPDATE")
RunTimers()
eq(hubRefreshes, refreshesBefore + 1, "an unchanged model does not redraw the rail")
completed[2] = true
frame.OnEvent(frame, "QUEST_TURNED_IN")
RunTimers()
eq(B.HubCount(), "2/" .. B.Progress().total, "the count follows a hand-in while another page shows")
completed[2] = nil
otherPage, active = false, false
window:Show()

local function FreshBooks(hub)
    local fresh = { Hub = hub, Data = { Books = ns.Data.Books }, RouteTravel = ns.RouteTravel, RouteState = ns.RouteState,
        RoutePlanner = ns.RoutePlanner, Print = ns.Print, Waypoints = { OnChanged = function() end, OnProviderChanged = function() end, MapKnown = ns.Waypoints.MapKnown }, Plain = ns.Plain, QuestieReady = ns.QuestieReady, OnQuestieReady = ns.OnQuestieReady }
    local freshSpec
    fresh.RegisterFeature = function(s) freshSpec = s end
    fresh.RegisterSlashCommand = function() end
    for _, path in ipairs({ "Features/Books/Logic.lua", "Features/Books/Route.lua", "Features/Books/Books.lua" }) do
        assert(loadfile(path))("KlausisLittleHelpers", fresh)
    end
    freshSpec.enable()
    return fresh.Books, frames[#frames]
end

do
    counts[102] = 0
    local fresh, freshFrame = FreshBooks({ IsShown = function() return true end, Refresh = function() end })
    otherPage = true
    freshFrame.OnEvent(freshFrame, "BAG_UPDATE_DELAYED")
    RunTimers()
    eq(fresh.model, nil, "no model is built before the page opens")
    otherPage = false
end

active, counts[102] = true, 0
local loginBooks, loginFrame = FreshBooks()
local loginWindow = setmetatable({ shown = false, renders = 0 }, { __index = window })
loginBooks.window = loginWindow
loginWindow.shown = true
loginBooks.ShowPage()
local before = #stopped
counts[102] = 1
loginFrame.OnEvent(loginFrame, "BAG_UPDATE_DELAYED")
RunTimers()
eq(#stopped, before + 1, "the first book found after opening at login leaves the route"); eq(stopped[#stopped], 2)

counts[102] = 0
local restoredBooks, restoredFrame = FreshBooks()
eq(restoredBooks.States()[2], "missing", "restore computes the first states")
before = #stopped
counts[102] = 1
restoredFrame.OnEvent(restoredFrame, "BAG_UPDATE_DELAYED")
RunTimers()
eq(#stopped, before + 1, "the first book found after a restore leaves the route"); eq(stopped[#stopped], 2)
active = false

_G.QuestieLoader = nil
local text, point = B.HandIn(1)
eq(text, "Hand in at the librarian in your capital."); eq(point, nil, "no Questie, no point")
local imported = {}
_G.Questie = { started = false }
_G.QuestieLoader = {
    ImportModule = function(self, name)
        imported[#imported + 1] = name
        if name == "QuestieDB" then
            return { GetQuest = function(id) return id == 1 and { Finisher = { NPC = { 500 } } } or nil end }
        elseif name == "ZoneDB" then
            return { GetUiMapIdByAreaId = function(z, area) eq(area, 40); return 10 end }
        elseif name == "DistanceUtils" then
            return { GetNearestFinisherOrStarter = function(finisher) eq(finisher.NPC[1], 500); return { 25, 50 }, 40, "Librarian" end }
        end
    end,
}
text, point = B.HandIn(1)
eq(text, "Hand in at the librarian in your capital.", "Questie still starting gives the fallback"); eq(point, nil)
eq(#imported, 0, "nothing is imported before Questie has started")
_G.Questie.started = true
text, point = B.HandIn(1)
eq(text, "Hand in to Librarian (Westfall)")
ok(point, "Questie gives a point")
eq(point and point.mapID, 10); eq(point and point.x, 0.25); eq(point and point.y, 0.5); eq(point and point.title, "Librarian")
text, point = B.HandIn(99)
eq(text, "Hand in at the librarian in your capital.", "a quest Questie lacks falls back"); eq(point, nil)

RunTimers()
RunTimers()
eq(#timers, 0)
_G.Questie.started = false
local rendersBefore = window.renders
B.HandIn(1)
eq(#timers, 1, "Questie not started while the window shows starts a poll")
B.HandIn(1)
eq(#timers, 1, "one poll at a time")
RunTimers()
eq(#timers, 1, "the poll goes on while Questie is not started"); eq(window.renders, rendersBefore)
_G.Questie.started = true
RunTimers()
RunTimers()
eq(window.renders, rendersBefore + 1, "Questie starting rebuilds the window once")
eq(#timers, 0, "and the poll stops")
_G.Questie.started = false
B.HandIn(1)
B.Toggle()
eq(window.shown, false)
RunTimers()
eq(#timers, 0, "a hidden window stops the poll")
_G.Questie.started = true
