-- Runs in the calling test's environment (setfenv): ok, eq and getfenv are that file's.
return function(c)
local Walk, Report, IdleDisabled, BOOK_LISTS = c.Walk, c.Report, c.IdleDisabled, c.lists
local BuildBooks = setfenv(assert(loadfile(".tools/tests/books_window_fixture.lua")), getfenv(1))()
local BOOK_RUNS = { { name = "books, all atlases", atlases = "all" }, { name = "books, no atlases", atlases = "none" },
    { name = "books, skinned", atlases = "none", skinned = true }, { name = "books without TomTom", atlases = "all", tomtom = false },
    { name = "books without the planner", atlases = "all", planner = false } }
for _, run in ipairs(BOOK_RUNS) do
    local fx = BuildBooks(run)
    local UI = fx.ns.UI
    local function Check(list, what) Report(list, run.name .. ": " .. what) end
    fx.game.completed[fx.ns.Data.Books.milestones[1].quest] = true
    fx.Mixed()
    ok(fx.win.hint and fx.win.hint.shown, run.name .. ": a hint block is open")
    Walk(fx, BOOK_LISTS, run, "hint open: ", UI.Layout, Check)
    local idleBad, idleSeen = IdleDisabled(fx.win, UI)
    Check(idleBad, "idle and disabled rendering")
    ok(idleSeen.icon >= #fx.win.rows - 1, run.name .. ": the walk reached the row pins: " .. idleSeen.icon)
    eq(idleSeen.face, 2, run.name .. ": the mark control and the eye toggle carry a face")
    fx.AllHidden()
    ok(fx.win.empty.shown, run.name .. ": the empty state shows")
    Walk(fx, BOOK_LISTS, run, "empty state: ", UI.Layout, Check)
    fx.env.Fire(fx.win.header.hide, "OnClick")
    ok(fx.win.list.shown ~= false and #fx.win.headers > 0, run.name .. ": every book handed in and shown")
    fx.env.RunTimers(0)
    Walk(fx, BOOK_LISTS, run, "all handed in: ", UI.Layout, Check)
    fx.Done()
end
end
