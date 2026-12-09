local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

do
    local fx = Build({ atlases = "all", ahOpen = false })
    local text = fx.win.side.summary:GetText()
    ok(text:find("Search at the auction house", 1, true), "offline idle summary: " .. text)
    fx.P.OnAHOpened()
    text = fx.win.side.summary:GetText()
    ok(not text:find("Search at the auction house", 1, true), "opening the AH refreshes the idle summary: " .. text)
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local text = fx.win.side.summary:GetText()
    ok(not text:find("Search at the auction house", 1, true), "idle at the AH: " .. text)
    fx.P.OnAHClosed()
    text = fx.win.side.summary:GetText()
    ok(text:find("Search at the auction house", 1, true), "closing the AH refreshes the idle summary: " .. text)
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    fx.Search("600"); fx.Complete(); fx.Pick(1)
    _G.C_Reputation = { GetFactionDataByID = function()
        return { name = "Alliance Camp", reaction = 5, currentStanding = 5000, currentReactionThreshold = 3000, nextReactionThreshold = 9000 }
    end }
    fx.P.Show(fx.P.LastResult())
    local lines = fx.win.side.create.tipLines
    eq(lines[2].left, "Progress or daily reset changed - search again.", "a stale picked result says why Create is inactive")
    fx.Done()
end
