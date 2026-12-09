addon("Core/Waypoints.lua")
local Wp = ns.Waypoints

local setting = "auto"
ns.GetSettings = function() return { provider = setting } end

local avail = { tomtom = true, shortestpath = true, ellesmereui = true, game = true }
local outdated = {}
local function Noop() end
local function Spec(key, label, order, marks)
    local s = {
        key = key, label = label, order = order,
        caps = { marks = marks, arrow = true, arrival = false },
        available = function()
            if avail[key] then return true end
            if outdated[key] then return false, "Update " .. label .. " to 4.4.0 or newer." end
            return false, "Install " .. label .. ".", true
        end,
        show = Noop, remove = Noop, valid = Noop, clearArrow = Noop, arrowEmpty = Noop, watch = Noop,
    }
    if marks then
        s.mark, s.exists, s.setArrow, s.clearAll = Noop, Noop, Noop, Noop
    end
    return s
end

Wp.Register(Spec("game", "Game waypoint", 4, false))
Wp.Register(Spec("ellesmereui", "EllesmereUI", 3, false))
Wp.Register(Spec("tomtom", "TomTom", 1, true))
Wp.Register(Spec("shortestpath", "Shortest Path", 2, false))

eq(Wp.Provider().key, "tomtom", "auto picks TomTom")
avail.tomtom = false
eq(Wp.Provider().key, "shortestpath", "auto falls to Shortest Path without TomTom")
local key, fellBack = Wp.Chosen()
eq(key, "auto", "chosen key is the setting")
eq(fellBack, false, "auto is not a fallback")

setting = "game"
eq(Wp.Provider().key, "game", "explicit game")
avail.tomtom = true
setting = "tomtom"
eq(Wp.Provider().key, "tomtom")
avail.tomtom = false
eq(Wp.Provider().key, "shortestpath", "unavailable choice falls back")
eq(select(2, Wp.Chosen()), true, "fallback is reported")
avail.tomtom = true

local rows = Wp.Providers()
eq(#rows, 4)
eq(rows[1].key, "tomtom"); eq(rows[2].key, "shortestpath"); eq(rows[3].key, "ellesmereui"); eq(rows[4].key, "game")
avail.shortestpath = false
rows = Wp.Providers()
eq(rows[2].available, false, "unavailable row")
eq(rows[2].reason, "Install Shortest Path.")
eq(rows[1].available, true)
avail.shortestpath = true

setting = "tomtom"
eq(Wp.Can("marks"), true)
eq(Wp.ManyMarksReason(), nil, "no reason while marks work")
setting = "game"
eq(Wp.Can("marks"), false)
eq(Wp.ManyMarksReason(), "Game waypoint shows one waypoint at a time. Choose TomTom in the Waypoints options.")
avail.tomtom = false
eq(Wp.ManyMarksReason(), "Install TomTom to mark many places.")
avail.tomtom, outdated.tomtom = false, true
eq(Wp.ManyMarksReason(), "Update TomTom to 4.4.0 or newer.", "an old TomTom is not a missing one")
eq(Wp.Providers()[1].missing, false, "an old TomTom row is not missing")
avail.tomtom, outdated.tomtom = false, nil
eq(Wp.Providers()[1].missing, true, "an absent TomTom row is missing")
avail.tomtom = true

local bad = Spec("bad2", "Bad2", 9, true)
bad.mark = nil
eq(pcall(Wp.Register, bad), false, "marks provider without mark errors")
local noShow = Spec("bad3", "Bad3", 9, false)
noShow.show = nil
eq(pcall(Wp.Register, noShow), false, "provider without show errors")

eq(Wp.Providers()[5], nil, "failed registrations leave no row")

local tie = Spec("aaa", "Tie", 4, false)
Wp.Register(tie)
eq(Wp.Providers()[4].key, "aaa", "equal order breaks by key")
eq(Wp.Providers()[5].key, "game")

setting = "auto"
local calls, olds, news = 0, nil, nil
local errors, secondRan = {}, 0
_G.geterrorhandler = function() return function(e) errors[#errors + 1] = e end end
Wp.OnProviderChanged("t", function(old, new) calls = calls + 1; olds, news = old, new end)
Wp.ProviderChanged()
eq(calls, 0, "first call only seeds")
Wp.ProviderChanged()
eq(calls, 0, "unchanged resolution does not notify")
Wp.Register(Spec("tomtom", "TomTom", 1, true))
Wp.ProviderChanged()
eq(calls, 0, "re-registering the same key does not notify")
avail.tomtom = false
Wp.ProviderChanged()
eq(calls, 1, "changed resolution notifies once")
eq(olds.key, "tomtom"); eq(news.key, "shortestpath")
Wp.ProviderChanged()
eq(calls, 1, "and not again")

Wp.OnProviderChanged("boom", function() error("boom") end)
Wp.OnProviderChanged("after", function() secondRan = secondRan + 1 end)
avail.shortestpath, avail.ellesmereui, avail.game, avail.aaa = false, false, false, false
Wp.ProviderChanged()
eq(news, nil, "owner gets nil when none is available")
eq(olds.key, "shortestpath")
eq(secondRan, 1, "a later owner still runs after an erroring one")
eq(#errors, 1, "the error goes to the error handler")

eq(Wp.Provider(), nil, "none available")
eq(Wp.Can("marks"), false, "no provider can nothing")
eq(Wp.ManyMarksReason(), "Install TomTom to mark many places.", "no provider")
key, fellBack = Wp.Chosen()
eq(key, "auto"); eq(fellBack, false)

avail.tomtom = true
Wp.ProviderChanged()
eq(olds, nil, "owner gets nil old after none")
eq(news.key, "tomtom")

local okArrow, errArrow = pcall(Wp.Register, { key = "bad", label = "Bad", caps = { arrow = true }, available = Noop, show = Noop })
eq(okArrow, false, "an arrow provider without arrowEmpty and clearArrow is refused")
ok(tostring(errArrow):find("arrowEmpty", 1, true), "naming what is missing")

local shown = 0
Wp.Register({ key = "noarrow", label = "No arrow", order = 0, caps = { marks = false, arrow = false, arrival = false },
    available = function() return true end, show = function() shown = shown + 1 end })
setting = "noarrow"
_G.OpenWorldMap = Noop
ns.UI = { Defer = function(_, fn) fn() end }
Wp.Show({ mapID = 1, x = 0.1, y = 0.1 }, "T", { deferKey = "k" })
eq(shown, 1, "Show works for a provider without an arrow")
