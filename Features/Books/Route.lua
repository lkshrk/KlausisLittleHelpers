local _, ns = ...

ns.Books = ns.Books or {}
local B = ns.Books

local CANNOT_ROUTE = "Needs the Turn-in Route, which needs Questie."
B.OFF = "Books are switched off on the Route page."
local SCOPES = {
    { key = "books-here", scope = "here", title = "Books on this continent",
        empty = "No books left to find on this continent. Route all continents for the rest." },
    { key = "books-all", scope = "all", title = "Books on all continents", empty = "Every book is found." },
}
local FOUND = { done = true, inLog = true, inBags = true }

local function Collect(scope)
    local data = ns.Data.Books
    local books = B.NamedBooks and B.NamedBooks() or data.list
    return ns.BooksLogic.RouteStops(books, B.States(), scope, (B.Continent()), data.zones, B.MapKnown)
end

local function Count(scope)
    if not (ns.Data.Books and ns.BooksLogic and B.States) then return nil end
    local stops = Collect(scope)
    return ns.RouteMix and ns.RouteMix.NewStops("books-" .. scope, stops) or #stops
end

local function Preview(scope, limit)
    if not (ns.Data.Books and ns.BooksLogic and B.States) then return nil end
    return ns.RouteSources.NewRows("books-" .. scope, (Collect(scope)), limit, function(stop) return stop.zone or "Unknown zone" end)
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
            title = s.title, hidden = true, refresh = true, dedup = "books", verb = "Pick up", windowTitle = "Book Route", stopIcon = "loreBook",
            noun = { "book", "books" }, empty = s.empty,
            refreshTip = "Route the books you still need again.", finishedText = "Refresh routes the books you still need.",
            collect = function() return Collect(scope) end, count = function() return Count(scope) end,
            preview = function(limit) return Preview(scope, limit) end,
            done = Found,
        })
    end
end

function B.CanRoute()
    local RP = ns.RoutePlanner
    if not (RP and RP.Ready()) then return false, CANNOT_ROUTE end
    return true
end

function B.ScopeOff(scope)
    return ns.RouteMix ~= nil and not ns.RouteMix.Enabled("books-" .. scope)
end

function B.Plan(scope)
    ns.UI.Defer("KLH_BooksRoute", function()
        local good, reason = B.CanRoute()
        if not good then ns.Print(reason); return end
        if B.ScopeOff(scope) then ns.Print(B.OFF); return end
        ns.RoutePlanner.AddSources({ "books-" .. scope }, function(message, _, quiet) if not quiet then ns.Print(message) end end)
    end)
end
