local SKIP = { ["Core/UI/Style.lua"] = true, ["Core/Skin.lua"] = true }
local ROLE_NAMES = { title = true, heading = true, body = true, small = true, count = true, plain = true }
local COLOR_NAMES = { gold = true, white = true, grey = true, green = true, red = true, accent = true, warn = true }
local FONT_NAME = { "^%a*Font%a*$", "^GameFont%a+$", "^QuestTitleFont$", "^NumberFont%a*$", "^SystemFont%a*$", "^Fancy%a*$", "^QuestFont%a*$" }

local function Read(path)
    local f = io.open(path, "r")
    ok(f, path .. " readable")
    if not f then return "" end
    local text = f:read("*a")
    f:close()
    return text
end

local function InScope(path)
    return path:find("^Features/RepFinder/") or path:find("^Features/Books/") or path:find("^Features/WritCrate/UI/%a+%.lua$") or path:find("^Features/CraftDemand/UI/%a+%.lua$") or path:find("^Core/UI/[^/]+%.lua$") or path:find("^Core/Widgets/[^/]+%.lua$") or path == "Core/Widgets.lua" or path == "Core/OptionsWindow.lua" or path == "Core/OptionsSidebar.lua" or path:find("^Core/Hub/") or path == "Features/TurnInRoute/RoutePage.lua" or path == "Features/TurnInRoute/RouteStopRow.lua" or path == "Features/TurnInRoute/RouteSourcesPanel.lua" or path == "Features/TurnInRoute/RouteStopItems.lua" or path == "Features/TurnInRoute/RouteCurrentStop.lua" or path == "Features/TurnInRoute/RouteStopColumns.lua" or path == "Features/TurnInRoute/RouteStart.lua" or path == "Features/TurnInRoute/RouteStopsPanel.lua"
end
local scanned, all = {}, {}
local toc = assert(loadfile(".tools/tests/toc.lua"))().Open()
ok(toc, "toc readable")
for line in toc:lines() do
    local path = line:match("^(Core\\%S+%.lua)") or line:match("^(Features\\%S+%.lua)")
    if path then
        path = path:gsub("\\", "/")
        all[#all + 1] = path
        if InScope(path) and not SKIP[path] then scanned[#scanned + 1] = { path = path, text = Read(path) } end
    end
end
toc:close()
local menuScanned = false
for _, s in ipairs(scanned) do if s.path == "Core/UI/Menu.lua" then menuScanned = true end end
ok(menuScanned, "the scan covers the menus")
ok(#scanned > 20, "the scan covers the Rep Finder and Core/UI files")
local bookScanned = 0
for _, s in ipairs(scanned) do if s.path:find("^Features/Books/") then bookScanned = bookScanned + 1 end end
eq(bookScanned, 8, "the scan covers the book feature")
local routeScanned = 0
for _, s in ipairs(scanned) do if s.path:find("^Features/TurnInRoute/") then routeScanned = routeScanned + 1 end end
eq(routeScanned, 8, "the scan covers the Route page, its row, the Add panel and the Next stop panel")
local hubScanned = {}
for _, s in ipairs(scanned) do if s.path:find("^Core/Hub/") then hubScanned[#hubScanned + 1] = s.path end end
eq(table.concat(hubScanned, ","), "Core/Hub/Contract.lua,Core/Hub/Hub.lua,Core/Hub/Rail.lua,Core/Hub/Window.lua,Core/Hub/Settings.lua,Core/Hub/Today.lua,Core/Hub/TodayReady.lua,Core/Hub/TodayRunning.lua,Core/Hub/Helpers.lua,Core/Hub/Features.lua,Core/Hub/FeatureHints.lua", "the scan covers the hub files")

local function Args(call)
    local out, depth, start, quote = {}, 0, 2, nil
    for i = 2, #call - 1 do
        local c = call:sub(i, i)
        if quote then
            if c == quote then quote = nil end
        elseif c == "\"" or c == "'" then quote = c
        elseif c == "(" or c == "{" then depth = depth + 1
        elseif c == ")" or c == "}" then depth = depth - 1
        elseif c == "," and depth == 0 then
            out[#out + 1] = call:sub(start, i - 1):match("^%s*(.-)%s*$")
            start = i + 1
        end
    end
    out[#out + 1] = call:sub(start, #call - 1):match("^%s*(.-)%s*$")
    return out
end

local function CheckArg(flag, kind, arg, names)
    if not arg or arg == "" or arg == "nil" then return end
    local literal = arg:match("^[\"']([^\"']*)[\"']$")
    if literal then
        if not names[literal] then flag(kind .. " " .. literal) end
    elseif not arg:find("^[%a_][%w_%.]*$") then
        flag(kind .. " expression " .. arg)
    else
        flag(kind .. " variable " .. arg)
    end
end

local function Scan(text)
    local found = {}
    local function flag(what) found[#found + 1] = what end
    for call in text:gmatch("[:.](Set%a*Font%a*)%(") do flag(call) end
    for call in text:gmatch("([%w_]*%.Font)%(") do flag(call) end
    for name in text:gmatch("[\"']([%w_]+)[\"']") do
        for _, pattern in ipairs(FONT_NAME) do
            if name:find(pattern) then flag("font object " .. name) break end
        end
    end
    for call, rest in text:gmatch("%.(S?e?t?Text)%f[^%w_](.?)") do
        if (call == "Text" or call == "SetText") and rest ~= "(" then flag("aliased " .. call) end
    end
    for call, args in text:gmatch("%.(S?e?t?Text)(%b())") do
        if call == "Text" or call == "SetText" then
            local list = Args(args)
            CheckArg(flag, "role", list[2] or "", ROLE_NAMES)
            CheckArg(flag, "colour", list[3], COLOR_NAMES)
        end
    end
    return found
end

local NEGATIVE = {
    { 'local x = S.Text(row, cond and "body" or "bogus")', "role expression" },
    { 'local Text = S.Text\nlocal x = Text(row, "muted")', "aliased Text" },
    { 'local set = R.UI.Style.SetText\nset(fs, "body")', "aliased SetText" },
    { 'S.Text(row, "muted")', "role muted" },
    { 'S.Text(row, "body", "purple")', "colour purple" },
    { 'S.Text(row, "body", on and "red" or "x")', "colour expression" },
    { 'S.SetText(fs, role)', "role variable" },
    { 'local _ = Style.ROLES\nS.SetText(fs, role)', "role variable" },
    { 'fs:SetFontObject(GameFontNormal)', "SetFontObject" },
    { 'S.Text(row, "body", "grey"); fs:SetText("caption")', nil },
}
for _, case in ipairs(NEGATIVE) do
    local found = table.concat(Scan(case[1]), "; ")
    if case[2] then ok(found:find(case[2], 1, true), "scan flags " .. case[2] .. ": " .. found)
    else eq(found, "", "scan accepts literal roles and colon SetText") end
end

ok(InScope("Core/Hub/Seed.lua"), "seeded: a Core/Hub file is in scope")
ok(InScope("Core/Widgets/Seed.lua") and InScope("Core/Widgets.lua") and InScope("Core/OptionsWindow.lua") and InScope("Core/OptionsSidebar.lua"), "the settings widgets and page are in scope")
ok(InScope("Features/WritCrate/UI/PlanPane.lua") and InScope("Features/WritCrate/UI/AHButton.lua"), "the Writ page files and the AH button are in scope")
ok(#Scan('S.Text(row, "muted")') > 0, "seeded: a Hub file with an unknown role is flagged")

local offenders = {}
for _, file in ipairs(scanned) do
    for _, what in ipairs(Scan(file.text)) do offenders[#offenders + 1] = file.path .. ": " .. what end
end
ok(#offenders == 0, "type scale offenders: " .. table.concat(offenders, ", "))

local removed = {}
for _, path in ipairs(all) do
    local text = Read(path)
    for _, api in ipairs({ "Style%.Font%(", "Style%.SetFont%(", "SetTextStyle" }) do
        if text:find(api) then removed[#removed + 1] = path .. " (" .. api .. ")" end
    end
end
ok(#removed == 0, "removed font APIs still called: " .. table.concat(removed, ", "))

local OBJECTS = { "GameFontNormalHuge", "GameFontNormalLarge", "GameFontHighlight", "GameFontHighlightSmall", "NumberFontNormal" }
local BUTTON_OBJECTS = { "GameFontNormal", "GameFontDisable" }
local roleObject, buttonObject, saved = {}, {}, {}
local function Stub(name, size)
    saved[name] = { rawget(_G, name) }
    local obj = { name = name, GetFont = function() return "Fonts\\FRIZQT__.TTF", size, "" end }
    _G[name] = obj
    return obj
end
local SIZES = { GameFontNormalHuge = 20, GameFontNormalLarge = 16, GameFontHighlight = 12, GameFontHighlightSmall = 10, NumberFontNormal = 14 }
for _, name in ipairs(OBJECTS) do roleObject[Stub(name, SIZES[name])] = name end
for _, name in ipairs(BUTTON_OBJECTS) do buttonObject[Stub(name, 12)] = name end
buttonObject[_G.GameFontHighlight] = "GameFontHighlight"
saved.ChatFontNormal = { rawget(_G, "ChatFontNormal") }
_G.ChatFontNormal = { name = "ChatFontNormal", GetFont = function() return "Fonts\\ARIALN.TTF", 14, "" end }

local fixture = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()()
eq(type(ns.UI.Style.ROLES), "table", "roles are public")
for name in pairs(ROLE_NAMES) do ok(ns.UI.Style.ROLES[name], "role " .. name) end
local count = 0
for _ in pairs(ns.UI.Style.ROLES) do count = count + 1 end
eq(count, 6, "exactly six roles")
eq(ns.UI.Style.Font, nil, "Style.Font is private"); eq(ns.UI.Style.SetFont, nil, "Style.SetFont is private")

local win = fixture.win

local strays, seen = {}, 0
local function Walk(frame, path)
    for i, child in ipairs(frame.children or {}) do
        local where = path .. "/" .. (child.kind or "?") .. i
        if child.kind == "FontString" then
            seen = seen + 1
            local parentButton = frame.kind == "Button" and frame.Text == child
            local obj = parentButton and frame.fontObject or child.fontObject
            local allowed = roleObject[obj] or (parentButton and buttonObject[obj])
            if not allowed or child.font then strays[#strays + 1] = where .. " " .. tostring(child.text) .. " (" .. tostring(obj and obj.name) .. ")" end
        elseif child.kind == "EditBox" then
            if not roleObject[child.fontObject] or child.font then strays[#strays + 1] = where .. " edit box (" .. tostring(child.fontObject and child.fontObject.name) .. ")" end
        elseif child.kind == "Button" and child.fontObject and not buttonObject[child.fontObject] then
            strays[#strays + 1] = where .. " button (" .. tostring(child.fontObject.name) .. ")"
        end
        Walk(child, where)
    end
end
local stray = CreateFrame("Frame", nil, UIParent)
stray:CreateFontString():SetFont("Fonts\\FRIZQT__.TTF", 11, "")
Walk(stray, "seed")
ok(#strays == 1, "seeded: a string with its own font is flagged: " .. table.concat(strays, "; "))
strays, seen = {}, 0
Walk(fixture.hub, "KLHHubWindow")
ok(seen > 40, "the walk reached the window's strings: " .. seen)
ok(#strays == 0, "strings off the type scale: " .. table.concat(strays, "; "))

local function Size(fs) return select(2, fs:GetFont()) end
local row = win.overview.rows[1]
eq(Size(row.name), 12, "row name stays body")
eq(Size(row.standing), 10, "standing stays small")
eq(Size(row.count), 10, "the status count is small"); eq(Size(row.rep), 10, "the rep is small"); eq(Size(row.dash), 12, "the dash glyph is body")
local step = win.page.steps[1]
ok(step, "a chain step is drawn")
for _, k in ipairs({ "num", "title", "rep" }) do eq(Size(step[k]), 10, "step " .. k .. " stays small") end
local detail = win.page.detail
eq(Size(detail.title), 16, "detail title is a heading"); eq(Size(detail.rep), 16, "and its rep shares the heading size")
ok(detail.title.wordWrap == false, "the title still truncates beside the pin, loss icon and rep")
local search = win.overview.search
eq(Size(search.box.Instructions), 12, "placeholder at body size"); eq(Size(search.box), 12, "typed text at body size")

fixture.Done()

local books = setfenv(assert(loadfile(".tools/tests/books_window_fixture.lua")), getfenv(1))()({ atlases = "all" })
books.Mixed()
ok(books.win.hint and books.win.hint.shown, "a hint block is open for the book window walk")
strays, seen = {}, 0
Walk(books.hub, "KLHHubWindow")
ok(seen > 30, "the walk reached the book window's strings: " .. seen)
ok(#strays == 0, "book window strings off the type scale: " .. table.concat(strays, "; "))
local bookRow = books.win.rows[1]
eq(Size(bookRow.title), 12, "book title is body"); eq(Size(bookRow.sub), 10, "book line 2 is small")
eq(Size(books.win.band.summary), 12, "the book count uses the band summary role")
eq(Size(books.win.hint.title), 12, "the hint title is body")
books.AllHidden()
ok(books.win.empty.shown, "the empty state shows")
strays, seen = {}, 0
Walk(books.hub, "KLHHubWindow")
ok(#strays == 0, "book window empty state off the type scale: " .. table.concat(strays, "; "))
eq(Size(books.win.empty.heading), 16, "the empty state heading is a heading")
books.Done()

local route = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()({ atlases = "all", state = "typical" })
strays, seen = {}, 0
Walk(route.hub, "KLHHubWindow")
ok(seen > 30, "the walk reached the Route page's strings: " .. seen)
ok(#strays == 0, "Route page strings off the type scale: " .. table.concat(strays, "; "))
local stopRow = route.page.stopRows[3]
eq(Size(stopRow.title), 12, "stop title is body"); eq(Size(stopRow.detail), 10, "stop line 2 is small"); eq(Size(stopRow.number), 12, "the stop number is body")
eq(Size(route.page.band.title), 20, "the band title is a title"); eq(Size(route.page.band.summary), 12, "the band summary is body")
route.SetState("none")
strays, seen = {}, 0
Walk(route.hub, "KLHHubWindow")
ok(#strays == 0, "Route page strings without a route off the type scale: " .. table.concat(strays, "; "))
route.Done()

local writs = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()({ atlases = "all" })
writs.Search("600"); writs.Complete(); writs.Pick(1)
strays, seen = {}, 0
Walk(writs.hub, "KLHHubWindow")
ok(seen > 40, "the walk reached the Writs page's strings: " .. seen)
ok(#strays == 0, "Writs page strings off the type scale: " .. table.concat(strays, "; "))
eq(Size(writs.win.controls.status), 12, "the standing line is body"); eq(Size(writs.win.controls.box), 12, "the amount is body")
eq(Size(writs.win.options[1].label), 12, "an option label is body")
eq(Size(writs.win.lines[1].text), 12, "a plan line is body")
writs.Done()

local board = setfenv(assert(loadfile(".tools/tests/layout_fixture.lua")), getfenv(1))()({ atlases = "all" })
board.SetState("full")
strays, seen = {}, 0
Walk(board.hub, "KLHHubWindow")
ok(seen > 30, "the walk reached the board page's strings: " .. seen)
ok(#strays == 0, "board page strings off the type scale: " .. table.concat(strays, "; "))
eq(Size(board.page.band.title), 20, "the band title is a title")
eq(Size(board.page.panels[1].title), 12, "a panel title is body")
board.Done()
for name, v in pairs(saved) do _G[name] = v[1] end
