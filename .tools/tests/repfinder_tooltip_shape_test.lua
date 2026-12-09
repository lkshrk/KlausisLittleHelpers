local Build = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
local W = assert(loadfile(".tools/tests/repfinder_walk.lua"))()

local ROWS = { factionRow = true, questRow = true, stepRow = true, rewardRow = true, zoneHeader = true, bookRow = true }
local PLAIN = W.Allow({
    { "upcomingHit", "overflow: the faction page's cut upcoming text" },
    { "nameHit", "overflow: a cut reputation line faction name" },
    { "titleHit", "overflow: the detail page's cut title, its state and meta in grey" },
    { "nextHit", "overflow: the faction page's cut note" },
    { "countHit", "a single state: N of M quests completed" },
})
local ITEM = W.Allow({
    { "itemEntry", "the game's item tooltip for a required item" },
    { "rewardRow", "the game's item tooltip for a reward" },
    { "priceToken", "the game's item or currency tooltip for a price part" },
})

local TITLE_ONLY = W.Allow({
    { "priceToken", "a money price names only its gold unit; a base price adds the grey base hint as its one line" },
})

local function Recorder(UI)
    local calls = {}
    local saved = { UI.ShowTooltip, UI.ShowLinesTooltip, UI.ShowItemTooltip, UI.ShowCurrencyTooltip }
    UI.ShowTooltip = function(owner, text) calls[#calls + 1] = { kind = "plain", owner = owner, text = text } end
    UI.ShowLinesTooltip = function(owner, lines) calls[#calls + 1] = { kind = "lines", owner = owner, lines = lines } end
    UI.ShowItemTooltip = function(owner) calls[#calls + 1] = { kind = "item", owner = owner } end
    UI.ShowCurrencyTooltip = function(owner) calls[#calls + 1] = { kind = "item", owner = owner } end
    return calls, function()
        UI.ShowTooltip, UI.ShowLinesTooltip, UI.ShowItemTooltip, UI.ShowCurrencyTooltip = saved[1], saved[2], saved[3], saved[4]
    end
end

local function Shape(o, call, plain, item, titleOnly)
    local kind, label = W.Kind(o), W.Label(o)
    local key = kind or label
    local _, owner = W.Owner(o)
    local row = ROWS[kind]
    local control = kind == "iconButton" or o.template == "UIMenuButtonStretchTemplate"
    local action = (o.scripts.OnClick or o.scripts.OnMouseUp) and not row and (control or not ROWS[owner])
    if call.kind == "item" then
        if not item.Match(key) then return "item tooltip on " .. key end
        return nil
    end
    if plain.Match(label) then return nil end
    if call.kind == "plain" then return "plain tooltip on " .. key .. ": " .. tostring(call.text) end
    local lines = call.lines or {}
    if not (lines[1] and lines[1].gold) then return "no gold title on " .. key .. ": " .. tostring(lines[1] and lines[1].left) end
    if action then
        for i = 2, #lines do
            if not lines[i].grey then return "action line " .. i .. " not grey on " .. key .. ": " .. tostring(lines[i].left) end
        end
    elseif not row then
        local white = false
        for i = 2, #lines do white = white or not lines[i].grey end
        if not white and not titleOnly.Match(key) then return "data tooltip has no white line on " .. key end
    end
end

local function Hover(root, fire, UI, plain, item, titleOnly)
    local bad, seen = {}, 0
    local calls, restore = Recorder(UI)
    W.Each(root, function(o, path)
        if not o.scripts or not o.scripts.OnEnter or not W.Visible(o, root) then return end
        local from = #calls
        fire(o, "OnEnter")
        fire(o, "OnLeave")
        for i = from + 1, #calls do
            seen = seen + 1
            local problem = Shape(o, calls[i], plain, item, titleOnly)
            if problem then bad[#bad + 1] = path .. " " .. problem end
        end
    end)
    restore()
    return bad, seen
end

local function Seeded(fx)
    local UI, fire = fx.ns.UI, fx.env.Fire
    local seed = CreateFrame("Frame", nil, UIParent)
    local function Control(name, click, tip)
        local b = CreateFrame("Button", nil, seed)
        seed[name] = b
        if click then b:SetScript("OnClick", function() end) end
        b:SetScript("OnEnter", function(self) tip(self) end)
        b:SetScript("OnLeave", function() end)
    end
    Control("oneLine", true, function(self) UI.ShowTooltip(self, "Mark") end)
    Control("whiteAction", true, function(self) UI.ShowLinesTooltip(self, { { left = "Mark", gold = true }, { left = "NPC" } }) end)
    Control("untitled", false, function(self) UI.ShowLinesTooltip(self, { { left = "Data" } }) end)
    Control("greyData", false, function(self) UI.ShowLinesTooltip(self, { { left = "Subject", gold = true }, { left = "detail", grey = true } }) end)
    Control("goodData", false, function(self) UI.ShowLinesTooltip(self, { { left = "Subject", gold = true }, { left = "data" }, { left = "hint", grey = true } }) end)
    Control("goodAction", true, function(self) UI.ShowLinesTooltip(self, { { left = "Mark", gold = true }, { left = "NPC", grey = true } }) end)
    local row = CreateFrame("Button", nil, seed)
    row.content, row.statusIcon = CreateFrame("Frame", nil, row), row:CreateTexture()
    row.star = UI.IconButton(row, { icon = "gear", size = 16, onClick = function() end,
        tooltip = { { left = "Add to favourites", gold = true }, { left = "Timbermaw Hold" } } })
    row.repBox = CreateFrame("Button", nil, row)
    row.repBox:SetScript("OnClick", function() end)
    row.repBox:SetScript("OnEnter", function(self) UI.ShowLinesTooltip(self, { { left = "+250", gold = true }, { left = "Timbermaw Hold" } }) end)
    local found = table.concat((Hover(seed, fire, UI, W.Allow({}), W.Allow({}), W.Allow({}))), "; ")
    ok(found:find("plain tooltip on oneLine", 1, true), "seeded: a one-line action tooltip is flagged: " .. found)
    ok(found:find("action line 2 not grey on whiteAction", 1, true), "seeded: a white action line is flagged")
    ok(found:find("no gold title on untitled", 1, true), "seeded: a tooltip without a title is flagged")
    ok(found:find("data tooltip has no white line on greyData", 1, true), "seeded: a data tooltip with only grey lines is flagged")
    ok(not found:find("goodData", 1, true), "a data tooltip with a white line and a grey secondary line passes")
    ok(not found:find("goodAction", 1, true), "a gold verb with a grey line passes")
    ok(found:find("action line 2 not grey on iconButton", 1, true), "seeded: a row's clickable icon control follows the action rule")
    ok(not found:find("repBox", 1, true), "a row's hover box that only forwards the click stays a data tooltip")
end

local seeded = false
for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
    local fx = Build(run)
    local UI, fire = fx.ns.UI, fx.env.Fire
    if not seeded then seeded = true; Seeded(fx) end
    local function Pass(what)
        local bad, seen = Hover(fx.win, fire, UI, PLAIN, ITEM, TITLE_ONLY)
        ok(seen > 15, run.name .. ": " .. what .. " tooltips were shown: " .. seen)
        ok(#bad == 0, run.name .. ": " .. what .. " tooltip shapes: " .. table.concat(bad, "; "))
    end
    Pass("quests view")
    local isCut = UI.IsCut
    UI.IsCut = function() return true end
    Pass("cut text")
    UI.IsCut = isCut
    _G.TomTom = nil
    fx.win.page.detail:Update(fx.rec, fx.fm, { selected = { [576] = 100 } })
    Pass("without TomTom")
    fx.win.page:SetView("rewards")
    Pass("rewards view")
    fx.Done()
end

local BOOK_PLAIN, BOOK_ITEM, BOOK_TITLE_ONLY = W.Allow({}), W.Allow({}), W.Allow({})
local BuildBooks = setfenv(assert(loadfile(".tools/tests/books_window_fixture.lua")), getfenv(1))()
for _, run in ipairs({ { name = "books", atlases = "all" }, { name = "books, skinned", atlases = "none", skinned = true },
    { name = "books without the planner", atlases = "all", planner = false } }) do
    local fx = BuildBooks(run)
    local UI, fire = fx.ns.UI, fx.env.Fire
    local function Pass(what, least)
        local bad, seen = Hover(fx.win, fire, UI, BOOK_PLAIN, BOOK_ITEM, BOOK_TITLE_ONLY)
        ok(seen >= least, run.name .. ": " .. what .. " tooltips were shown: " .. seen)
        ok(#bad == 0, run.name .. ": " .. what .. " tooltip shapes: " .. table.concat(bad, "; "))
    end
    fx.Mixed()
    ok(fx.win.hint and fx.win.hint.shown, run.name .. ": a hint block is open")
    Pass("hint open", 15)
    local isCut = UI.IsCut
    UI.IsCut = function() return true end
    Pass("cut text", 30)
    UI.IsCut = isCut
    _G.TomTom = nil
    fx.Refresh()
    Pass("without TomTom", 15)
    fx.AllHidden()
    Pass("empty state", 4)
    fx.Done()
end

ok(#PLAIN.Unused() == 0, "stale plain tooltip allowlist entries: " .. table.concat(PLAIN.Unused(), ", "))
ok(#ITEM.Unused() == 0, "stale item tooltip allowlist entries: " .. table.concat(ITEM.Unused(), ", "))
ok(#TITLE_ONLY.Unused() == 0, "stale title-only tooltip allowlist entries: " .. table.concat(TITLE_ONLY.Unused(), ", "))
ok(#BOOK_PLAIN.Unused() == 0 and #BOOK_ITEM.Unused() == 0 and #BOOK_TITLE_ONLY.Unused() == 0, "stale book window tooltip allowlist entries")
