local Build = setfenv(assert(loadfile(".tools/tests/books_window_fixture.lua")), getfenv(1))()

local fx = Build({ atlases = "all" })
local win, env = fx.win, fx.env
local savedClock = rawget(_G, "debugprofilestop")
local clock, step = 0, 1
local add = fx.tomtom.AddWaypoint
fx.tomtom.AddWaypoint = function(...)
    clock = clock + step
    return add(...)
end
local renders, render = 0, win.Render
win.Render = function(...)
    renders = renders + 1
    return render(...)
end
local targets = #fx.ns.BooksLogic.MarkTargets(fx.B.model.books, fx.B.model.states)
ok(targets > 8, "enough book spots to need several frames: " .. targets)

_G.debugprofilestop = function() return clock end
env.Fire(win.header.markAll, "OnClick")
eq(fx.adds[#fx.adds].key, "KLH_BooksMarks", "Mark all adds under its defer key")
local first = #fx.tomtom.added
ok(first > 0 and first < targets, "Mark all adds only the marks that fit in its frame: " .. first)
eq(renders, 1, "and redraws once at once")
env.RunTimers(1)
eq(#fx.tomtom.added, targets, "the rest follow over the next frames")
eq(renders, 2, "and the page redraws once more, when the marks are all there")

step = 4
local books = { fx.Book("Secrets of the Dreamers"), fx.Book("Stonewrought Design") }
for b, book in ipairs(books) do
    for i = 1, 3 do book.spots[#book.spots + 1] = { mapID = 1413, x = b / 10 + i / 100, y = 0.4 } end
end
fx.Refresh()
for i = #fx.tomtom.added, 1, -1 do fx.tomtom.added[i] = nil end
local pinned = {}
for _, book in ipairs(books) do
    env.Fire(fx.Row(book.name).pin, "OnClick")
    pinned[#pinned + 1] = fx.adds[#fx.adds]
end
eq(#pinned, 2, "two books with several spots are pinned back to back")
ok(pinned[1].key ~= pinned[2].key, "each book pins under its own defer key")
env.RunTimers(1)
eq(#fx.tomtom.added, #pinned[1].targets + #pinned[2].targets, "so the second pin does not cut the first book's marks short")

_G.debugprofilestop = savedClock
fx.tomtom.AddWaypoint, win.Render = add, render
fx.Done()
