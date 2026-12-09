local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton", "Menu", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/WritCrate/WritCrateHistory.lua")
for _, f in ipairs({ "Layout", "OptionRow", "LineRow", "Controls", "PlanPane" }) do addon("Features/WritCrate/UI/" .. f .. ".lua") end

local UI, WP, H = ns.UI, ns.WritPage, ns.WritHistory
local Lay = WP.UI.Layout

local function Near(a, b) return math.abs(a - b) < 1e-6 end
local function Tip(frame)
    env.tooltip.lines = {}
    env.Fire(frame, "OnEnter")
    local out = {}
    for _, l in ipairs(env.tooltip.lines or {}) do out[#out + 1] = l end
    env.Fire(frame, "OnLeave")
    return out
end
local function Gold() local r, g, b = UI.Style.Color("gold"); return { r, g, b } end
local function IsGold(line) local g = Gold(); return line.r == g[1] and line.g == g[2] and line.b == g[3] end
local function IsGrey(line) local r, g, b = UI.Style.Color("grey"); return line.r == r and line.g == g and line.b == b end
local function IsWhite(line) local r, g, b = UI.Style.Color("white"); return line.r == r and line.g == g and line.b == b end

eq(Lay.COLUMN_W, 378); eq(Lay.COLUMN_GAP, 16); eq(Lay.LINE_PAD, 2)
eq(Lay.OPTION_H, UI.Layout.HEADER_H); eq(Lay.INDENT, UI.Layout.LABEL_X)
eq(H.TIER_ICON.cheap, "writCheap"); eq(H.TIER_ICON.high, "writHigh"); eq(H.TIER_ICON.dontbuy, "writDontBuy"); eq(H.TIER_ICON.ok, nil)
for _, name in ipairs({ "writCheap", "writHigh", "writDontBuy" }) do
    ok(UI.Textures.NAMES[name] and UI.Textures.NAMES[name].file, name .. " is a named texture with a file")
    eq(UI.Textures.NAMES[name].fileTint, nil, name .. " carries no tint of its own")
end

do
    local clicks = {}
    local row = WP.UI.OptionRow(UIParent, 360, function(data, entry) clicks[#clicks + 1] = { data, entry } end)
    eq(row:GetHeight(), 26, "an option row is one header high"); eq(row:GetWidth(), 360)
    local entry = { text = "Cheapest", right = "12g", extra = "3 zones", tier = "dontbuy", data = 1 }
    row:Set(entry)
    eq(row.label:GetText(), "Cheapest"); eq(row.right:GetText(), "12g"); eq(row.extra:GetText(), "3 zones")
    eq(row.icon.iconName, "writDontBuy", "a dontbuy entry draws the double chevron")
    eq(row.icon.file, UI.Textures.NAMES.writDontBuy.file)
    eq(row.icon.width, UI.Layout.STATUS_ICON); eq(row.icon.height, UI.Layout.STATUS_ICON)
    local c = H.TIER_COLOR.dontbuy
    eq(row.icon.vertexColor[1], c[1]); eq(row.icon.vertexColor[2], c[2]); eq(row.icon.vertexColor[3], c[3])
    eq(row.icon.shown, true)

    row:Set({ text = "Option 2", right = "9g", extra = "+5 Favor", tier = "cheap", data = 2 })
    eq(row.icon.iconName, "writCheap")
    row:Set({ text = "Option 3", right = "9g", extra = "", data = 3 })
    eq(row.icon.shown, false, "no tier, no icon")

    row:Set(entry)
    eq(row.hl.shown, false, "no wash at rest")
    env.Fire(row, "OnEnter")
    eq(row.hl.shown, true, "hover shows the wash")
    eq(row.hl.colorTexture[1], 1); eq(row.hl.colorTexture[2], 1); eq(row.hl.colorTexture[3], 1)
    ok(Near(row.hl.colorTexture[4], UI.HOVER_ALPHA), "the hover wash is white at HOVER_ALPHA")
    eq(env.tooltip.shown, false, "an option row that fits shows no tooltip")
    env.Fire(row, "OnLeave")
    eq(row.hl.shown, false, "the wash clears on leave")

    row:Set({ text = "Cheapest", right = "12g", extra = "+1", selected = true, data = 1 })
    eq(row.hl.shown, true, "a selected row keeps its wash")
    ok(Near(row.hl.colorTexture[4], UI.SELECTED_ALPHA), "the selection is at SELECTED_ALPHA")
    env.Fire(row, "OnEnter"); env.Fire(row, "OnLeave")
    ok(Near(row.hl.colorTexture[4], UI.SELECTED_ALPHA), "hover does not repaint the selection")
    row:Set({ text = "Cheapest", data = 1 })
    eq(row.hl.shown, false, "a row that is no longer selected drops the wash")

    row:Set({ text = ("A very long option label "):rep(8), right = "12g", extra = "3 zones", data = 4 })
    env.Fire(row, "OnEnter")
    eq(env.tooltip.shown, true, "a cut label shows in full")
    eq(env.tooltip.text, ("A very long option label "):rep(8))
    env.Fire(row, "OnLeave")

    env.Fire(row, "OnClick")
    eq(clicks[1][1], 4, "a click passes the entry's data"); eq(clicks[1][2].data, 4)

    row:Set({ text = "Loading", right = "1g" })
    env.Fire(row, "OnClick")
    eq(#clicks, 1, "an entry with no data (still loading) takes no click")

    row:Set({ text = "Cheapest", right = "12g", data = 1, tooltipLines = {
        { left = "Cheapest", gold = true }, { left = "Cost", right = "12g", label = true }, { left = "Zone (2)", right = "5g" } } })
    env.tooltip.lines = {}
    env.Fire(row, "OnEnter")
    eq(#env.tooltip.lines, 3, "an option's breakdown shows on hover")
    eq(env.tooltip.lines[1].left, "Cheapest"); ok(IsGold(env.tooltip.lines[1]), "gold title")
    env.Fire(row, "OnLeave")

    local a = WP.UI.OptionRow(UIParent, 360, nil)
    local b = WP.UI.OptionRow(UIParent, 360, nil)
    local entries = { { text = "A", right = "1g", extra = "1 zone" }, { text = "B", right = "12g", extra = "+1,200 Favor" } }
    local rightW, extraW = WP.UI.Columns(entries)
    eq(rightW, 15, "the widest money text sets the column"); eq(extraW, 60, "and the widest extra")
    a:SetColumns(rightW, extraW); b:SetColumns(rightW, extraW)
    a:Set(entries[1]); b:Set(entries[2])
    local function RightX(r) return r.right.points[1][4] end
    eq(RightX(a), RightX(b), "money lines up across rows with different extra widths")
    eq(a.extra.points[1][4], b.extra.points[1][4], "and so does the extra column")
    eq(a.label:GetWidth(), b.label:GetWidth(), "and the label room")

    local reused = WP.UI.OptionRow(UIParent, 360, nil)
    reused:SetColumns(nil, nil)
    reused:Set({ text = "Plain", right = "12g", extra = "+5" })
    eq(reused.rightW, 0); eq(reused.extraW, 0, "a nil column width is 0, not an error")
    local first = { { text = "A", right = "1g", extra = "1 zone" } }
    reused:SetColumns(WP.UI.Columns(first))
    reused:Set(first[1])
    local before = reused.label:GetWidth()
    local second = { { text = "A", right = "1,234g 56s", extra = "+1,200 Favor" } }
    reused:SetColumns(WP.UI.Columns(second))
    reused:Set(second[1])
    ok(reused.label:GetWidth() < before, "a later SetColumns narrows the label on the next Set")
end

do
    local row = WP.UI.LineRow(UIParent, 360)
    local h = row:Set({ text = "Cheapest", right = "1g", extra = "+5" })
    eq(h, 12 + Lay.LINE_PAD * 2, "a line is its text and the pad above and below")
    eq(row:GetHeight(), h)
    local function X(fs) for _, p in ipairs(fs.points) do if p[1] == "TOPLEFT" then return p[4] end end end
    eq(X(row.text), 0, "a plain line starts at the edge")
    row:Set({ text = "Zone line", indent = true })
    eq(X(row.text), 10, "an indented line starts at x 10")
    eq(row.text.width, 360 - 10, "its text takes the room left of the columns")
    row:Set({ text = "Item", right = "1g", extra = "+5", indent = true })
    ok(row.text.width < 350, "the columns take their room from the text")
    eq(row.right:GetText(), "1g"); eq(row.extra:GetText(), "+5")
    local tall = row:Set({ text = ("word "):rep(120), indent = true })
    ok(tall > h, "long text wraps and grows the row")

    row:Set({ text = "|cffff8800Note|r plain", tooltip = "Fill each with 5 Herbs." })
    local lines = Tip(row)
    eq(#lines, 2, "a tip shows a title and one line")
    eq(lines[1].left, "Note plain", "the title is the line's plain text"); ok(IsGold(lines[1]), "gold title")
    eq(lines[2].left, "Fill each with 5 Herbs."); ok(IsWhite(lines[2]), "white tip")

    row:Set({ text = "Writ", tooltip = "Tip", itemID = 1234 })
    env.Fire(row, "OnEnter")
    eq(env.tooltip.itemID, 1234, "an item shows the game's item tooltip")
    eq(env.tooltip.lines[#env.tooltip.lines].left, "Tip", "with the tip added")
    env.Fire(row, "OnLeave")

    local l1, l2 = WP.UI.LineRow(UIParent, 360), WP.UI.LineRow(UIParent, 360)
    local es = { { text = "A", right = "1g", extra = "+5" }, { text = "B", right = "12g", extra = "+1,200 Favor" } }
    local rw, ew = WP.UI.Columns(es)
    l1:SetColumns(rw, ew); l2:SetColumns(rw, ew)
    l1:Set(es[1]); l2:Set(es[2])
    eq(l1.right.points[1][2] and l1.right.points[1][4], l2.right.points[1][4], "line money lines up across rows")
    eq(l1.text.width, l2.text.width, "and so does the text room")
    local lr = WP.UI.LineRow(UIParent, 360)
    lr:SetColumns(nil)
    lr:Set({ text = "A", right = "1g" })
    eq(lr.rightW, 0); eq(lr.extraW, 0, "a nil line column width is 0, not an error")
    lr:SetColumns(WP.UI.Columns({ { right = "1g", extra = "+5" } }))
    lr:Set({ text = "A", right = "1g", extra = "+5" })
    local narrow = lr.text.width
    lr:SetColumns(WP.UI.Columns({ { right = "1,234g 56s", extra = "+1,200 Favor" } }))
    lr:Set({ text = "A", right = "1,234g 56s", extra = "+1,200 Favor" })
    ok(lr.text.width < narrow, "a later SetColumns narrows the text on the next Set")
    lr:Set({ text = "Plain" })
    eq(lr.inert, true, "a line with no tooltip is inert")
    lr:Set({ text = "Tip", tooltip = "x" })
    eq(lr.inert, false, "a line with a tooltip is not")
    ok(WP.UI.Columns({}) == 0, "no entries, no column")

    row:Set({ text = "Nothing to say" })
    eq(row.mouse, false, "a line with no tooltip takes no mouse")
    env.Fire(row, "OnEnter")
    eq(env.tooltip.shown, false); eq(row.hl.shown, false)
    env.Fire(row, "OnLeave")
    row:Set({ text = "Tip", tooltip = "x" })
    eq(row.mouse, true)
    env.Fire(row, "OnEnter")
    eq(row.hl.shown, true, "a hoverable line shows the wash")
    ok(Near(row.hl.colorTexture[4], UI.HOVER_ALPHA), "at HOVER_ALPHA")
    env.Fire(row, "OnLeave")
    eq(row.hl.shown, false)
end

do
    local calls = {}
    local handlers = {
        onMode = function(m) calls.mode = m end,
        onSearch = function() calls.search = (calls.search or 0) + 1 end,
        onSubmit = function() calls.submit = (calls.submit or 0) + 1 end,
        onSettings = function() calls.settings = (calls.settings or 0) + 1 end,
        clean = function(text) return (text:gsub("%D", "")) end,
        standingItems = function() return { { text = "Honored", onClick = function() end } } end,
    }
    local c = WP.UI.Controls(UIParent, 772, handlers)
    c:Update({ mode = "rep", status = "Friendly 100 / 200  |  Favor 5", searchText = "Search", searchActive = true })
    eq(c.status:GetText(), "Friendly 100 / 200  |  Favor 5")
    eq(c.rep.pressed, true, "Rep is pressed in rep mode"); eq(c.favor.pressed, false)
    eq(c.arrow:IsShown(), true, "the standing arrow shows in rep mode")
    eq(c.box.insets[2], 24, "the text keeps clear of the arrow")
    c.status:SetWidth(40)
    local cut = Tip(c.statusHit)
    eq(#cut, 1, "a cut status line shows in full"); eq(cut[1].left, "Friendly 100 / 200  |  Favor 5")
    c.status:SetWidth(772)
    eq(#Tip(c.statusHit), 0, "a status line that fits shows nothing")
    env.Fire(c.statusHit, "OnClick", "LeftButton")
    eq(calls.status, nil, "without a link a click does nothing")
    do
        local linked = {}
        for k, v in pairs(handlers) do linked[k] = v end
        linked.onStatus = function() calls.status = (calls.status or 0) + 1 end
        local l = WP.UI.Controls(UIParent, 772, linked)
        l:Update({ mode = "rep", status = "Friendly 100 / 200" })
        eq(l.statusWash:IsShown(), false)
        l:SetLink(true, "Alliance Camp")
        local tip = Tip(l.statusHit)
        eq(#tip, 2, "a linked status line shows an action tooltip")
        eq(tip[1].left, "Open in Reputation"); ok(IsGold(tip[1]), "gold verb")
        eq(tip[2].left, "Alliance Camp"); ok(IsGrey(tip[2]), "grey faction name")
        env.Fire(l.statusHit, "OnEnter")
        eq(l.statusWash:IsShown(), true, "the wash shows on hover")
        local wr, wg, wb, wa = l.statusWash.colorTexture[1], l.statusWash.colorTexture[2], l.statusWash.colorTexture[3], l.statusWash.colorTexture[4]
        ok(wr == 1 and wg == 1 and wb == 1 and Near(wa, UI.HOVER_ALPHA), "white at HOVER_ALPHA")
        env.Fire(l.statusHit, "OnLeave")
        eq(l.statusWash:IsShown(), false, "cleared on leave")
        l.status:SetWidth(40)
        tip = Tip(l.statusHit)
        eq(#tip, 3, "cut text adds a line"); eq(tip[3].left, "Friendly 100 / 200"); ok(IsGrey(tip[3]), "in grey")
        env.Fire(l.statusHit, "OnClick", "LeftButton")
        eq(calls.status, 1, "a left click opens the link")
        env.Fire(l.statusHit, "OnClick", "RightButton")
        eq(calls.status, 1, "a right click does not")
        l:SetLink(true, nil)
        eq(#Tip(l.statusHit), 3, "no name: the verb, the fallback line and the cut text")
        l:SetLink(false)
        local plain = Tip(l.statusHit)
        eq(#plain, 1, "no link: only the cut text's plain tooltip"); eq(plain[1].left, "Friendly 100 / 200")
        env.Fire(l.statusHit, "OnEnter")
        eq(l.statusWash:IsShown(), false, "no link: no wash")
        env.Fire(l.statusHit, "OnClick", "LeftButton")
        eq(calls.status, 1, "and no click")
    end
    c:Update({ mode = "favor" })
    eq(c.favor.pressed, true, "Favor is pressed after the mode changes"); eq(c.rep.pressed, false)
    eq(c.arrow:IsShown(), false, "the arrow hides in favor mode")
    eq(c.box.insets[2], 0, "and gives its room back")
    c:Update({ mode = "rep", searchText = "Cancel", searchActive = true, searchTip = "Stops the search." })
    eq(c.search:GetText(), "Cancel", "the search button says Cancel while busy")
    eq(c.search:IsEnabled(), true)
    local tip = Tip(c.search)
    eq(#tip, 2); eq(tip[1].left, "Cancel"); ok(IsGold(tip[1]), "gold verb"); eq(tip[2].left, "Stops the search."); ok(IsGrey(tip[2]), "grey detail")
    c:Update({ mode = "rep", searchText = "Search", searchActive = false })
    eq(c.search:IsEnabled(), false); eq(#Tip(c.search), 0, "no tip, no tooltip")

    for _, b in ipairs({ c.rep, c.favor, c.search }) do
        eq(b:GetHeight(), 22, "a labelled button is 22 px"); eq(b.template, "UIMenuButtonStretchTemplate")
    end
    eq(c.gear:GetWidth(), 20, "the settings gear is 20 px")
    eq(c.target:GetHeight(), 22, "the target host is 22 px"); eq(c.box:GetParent(), c.target)
    eq(c.target.kind, "Button")

    env.Fire(c.rep, "OnClick"); eq(calls.mode, "rep")
    env.Fire(c.favor, "OnClick"); eq(calls.mode, "favor")
    c:Update({ mode = "rep", searchText = "Search", searchActive = true })
    env.Fire(c.search, "OnClick"); eq(calls.search, 1)
    env.Fire(c.gear, "OnClick"); eq(calls.settings, 1)

    c.box:SetText("58a00")
    env.Fire(c.box, "OnTextChanged", false)
    eq(c.box:GetText(), "58a00", "a programmatic change is left alone")
    env.Fire(c.box, "OnTextChanged", true)
    eq(c.box:GetText(), "5800", "typing is cleaned to digits")
    c.box:SetFocus()
    env.Fire(c.box, "OnEnterPressed")
    eq(calls.submit, 1, "Enter searches"); eq(c.box:HasFocus(), false)
    c.box:SetFocus(); env.Fire(c.box, "OnEscapePressed"); eq(c.box:HasFocus(), false)
    env.Fire(c.target, "OnClick"); eq(c.box:HasFocus(), true, "a click on the host focuses the box")

    ok(Near(c.arrow.tex.alpha, UI.IDLE_ALPHA), "the arrow idles at IDLE_ALPHA")
    env.Fire(c.arrow, "OnEnter")
    eq(c.arrow.tex.alpha, 1, "and lights on hover")
    local atip = env.tooltip.lines
    ok(IsGold(atip[1]) and IsGrey(atip[2]), "the arrow's tooltip is a gold verb and a grey line")
    env.Fire(c.arrow, "OnLeave")
    ok(Near(c.arrow.tex.alpha, UI.IDLE_ALPHA))
    env.Fire(c.arrow, "OnClick")
    ok(UI.IsMenuOpen(c.target), "the arrow opens the standing menu on the host")
    UI.CloseMenus()
    local btip = Tip(c.box)
    ok(IsGold(btip[1]) and IsWhite(btip[2]), "the amount box's tooltip is a gold subject and a white data line")
end

do
    local calls = {}
    local p = WP.UI.PlanPane(UIParent, 378, 400, {
        onReset = function() calls.reset = (calls.reset or 0) + 1 end,
        onCreate = function() calls.create = (calls.create or 0) + 1 end,
    })
    eq(p:GetWidth(), 378); eq(p:GetHeight(), 400)
    local lines = {
        { left = "Cheapest", gold = true },
        { left = "Cost", right = "12g", label = true },
        { left = "Gain", right = "+500 rep", label = true },
        { left = "Reaches +100 of +200 today.", warn = true },
        { left = " " },
        { left = "Zone (3)", right = "5g" },
    }
    p:Update({ summary = { text = "|cff00ff00Ready|r" }, createOn = false, createTip = "Pick an option first." }, lines)
    eq(p.summary:GetText(), "|cff00ff00Ready|r", "the summary keeps its colour codes")
    local shown = {}
    for _, l in ipairs(p.area.pools.line.all) do if l.shown ~= false then shown[#shown + 1] = l end end
    eq(#shown, 6, "one line per plan line")
    local function Same(fs, kind) local r, g, b = UI.Style.Color(kind); return fs.textColor and fs.textColor[1] == r and fs.textColor[2] == g and fs.textColor[3] == b end
    ok(Same(shown[1].left, "gold"), "the title is gold")
    ok(Same(shown[2].left, "grey") and Same(shown[2].right, "white"), "a stat is a grey label and a white value")
    eq(shown[2].right:GetText(), "12g")
    local w = UI.Palette.warn
    eq(shown[4].left.textColor[1], w[1], "a warning takes the palette warning colour")
    ok(Same(shown[6].left, "white"), "a plain line is white")

    eq(p.reset:GetHeight(), 22); eq(p.create:GetHeight(), 22)
    eq(p.create:GetText(), "Create Auctionator list")
    eq(p.create:IsEnabled(), false, "Create is inactive when createOn is false")
    local tip = Tip(p.create)
    eq(#tip, 2)
    eq(tip[1].left, "Create Auctionator list"); ok(IsGold(tip[1]), "gold verb")
    eq(tip[2].left, "Pick an option first."); ok(IsGrey(tip[2]), "createTip is the grey line")
    p.create:Click(); eq(calls.create, nil, "an inactive Create does nothing")

    p:Update({ createOn = true, createTip = "x" }, nil)
    eq(p.create:IsEnabled(), true)
    local on = Tip(p.create)
    eq(on[1].left, "Create Auctionator list"); ok(IsGold(on[1]) and IsGrey(on[2]), "an active Create keeps the gold verb and a grey line")
    p.create:Click(); eq(calls.create, 1)
    env.Fire(p.reset, "OnClick"); eq(calls.reset, 1)
    local rt = Tip(p.reset)
    ok(IsGold(rt[1]) and IsGrey(rt[2]), "Reset is a gold verb and a grey line")
    eq(p.summary:GetText(), "", "no summary, no text")
    local n = 0
    for _, l in ipairs(p.area.pools.line.all) do if l.shown ~= false then n = n + 1 end end
    eq(n, 0, "no plan lines hides the spare lines")
    local at = p.reset.points[1]
    eq(at[1], "BOTTOMLEFT"); eq(at[5], UI.Layout.BOTTOM, "the buttons sit BOTTOM above the pane's bottom edge")
end

env.Restore()
