local _, ns = ...

ns.Books = ns.Books or {}
local B = ns.Books

local CANNOT_ROUTE = "Needs the Turn-in Route, which needs Questie."
local SCOPES = {
    { key = "books-here", scope = "here", title = "Books on this continent",
        empty = "No books left to find on this continent. Route all continents for the rest." },
    { key = "books-all", scope = "all", title = "Books on all continents", empty = "Every book is found." },
}
local BOOK_KEYS = { ["books-here"] = true, ["books-all"] = true }
local FOUND = { done = true, inLog = true, inBags = true }

local function Collect(scope)
    local data = ns.Data.Books
    local books = B.NamedBooks and B.NamedBooks() or data.list
    return ns.BooksLogic.RouteStops(books, B.States(), scope, (B.Continent()), data.zones, B.MapKnown)
end

local function Found(quest)
    return FOUND[B.States()[quest]] == true
end

function B.RegisterRoutes()
    local RP = ns.RoutePlanner
    if not RP then return end
    for _, s in ipairs(SCOPES) do
        local scope = s.scope
        RP.RegisterSource(s.key, {
            title = s.title, hidden = true, refresh = true, verb = "Pick up", windowTitle = "Book Route", stopIcon = "loreBook",
            noun = { "book", "books" }, empty = s.empty, questLog = false,
            refreshTip = "Route the books you still need again.", finishedText = "Refresh routes the books you still need.",
            collect = function() return Collect(scope) end,
            done = Found,
        })
    end
end

function B.CanRoute()
    local RP = ns.RoutePlanner
    if not (RP and RP.Ready()) then return false, CANNOT_ROUTE end
    return true
end

function B.Plan(scope)
    ns.UI.Defer("KLH_BooksRoute", function()
        local good, reason = B.CanRoute()
        if not good then ns.Print(reason); return end
        ns.RoutePlanner.PlanSources({ "books-" .. scope }, ns.GetSettings("TurnInRoute"),
            function(message) ns.Print(message) end,
            function() return ns.GetSettings("TurnInRoute") end)
    end)
end

function B.RouteActive()
    local RP = ns.RoutePlanner
    if not (RP and RP.Active() and ns.RouteState) then return false end
    local keys = ns.RouteState.Meta().keys
    return keys ~= nil and #keys == 1 and BOOK_KEYS[keys[1]] == true
end

function B.SyncRoute(newlyFound)
    if not B.RouteActive() then return end
    for _, quest in ipairs(newlyFound or {}) do ns.RoutePlanner.StopDone(quest) end
end
