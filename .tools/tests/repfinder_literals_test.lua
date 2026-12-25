local W = assert(loadfile(".tools/tests/repfinder_walk.lua"))()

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

local function Literal(arg)
    return arg and arg:match("^%-?%d*%.?%d+$") and tonumber(arg) or nil
end

local COLOUR_CALLS = { { "SetColorTexture", 4 }, { "SetVertexColor", 4 }, { "SetStatusBarColor", 4 }, { "SetColor", 4 }, { "UI%.Solid", 6 }, { "UI%.Border", 5 }, { "UI%.PanelFill", 4 } }

local function Scan(text)
    local found = {}
    local function Flag(what) found[#found + 1] = what end
    for call in text:gmatch("SetAlpha(%b())") do
        local a = Literal(Args(call)[1])
        if a and a ~= 0 and a ~= 1 then Flag("SetAlpha " .. a) end
    end
    for _, spec in ipairs(COLOUR_CALLS) do
        for call in text:gmatch(spec[1] .. "(%b())") do
            local a = Literal(Args(call)[spec[2]])
            if a and a ~= 0 and a ~= 1 then Flag(spec[1]:gsub("%%", "") .. " alpha " .. a) end
        end
    end
    for call in text:gmatch("UI%.PanelFill(%b())") do
        local fallback = Args(call)[3] or ""
        if fallback:find("^{") then
            local a = Literal(Args("(" .. fallback:sub(2, -2) .. ")")[4])
            if a and a ~= 0 and a ~= 1 then Flag("UI.PanelFill fallback alpha " .. a) end
        end
    end
    for names, values in ("\n" .. text):gmatch("\n%s*local ([%w_, ]+) = ([^\n]+)") do
        local list, i = Args("(" .. values:gsub("%s*%-%-.*$", "") .. ")"), 0
        for name in names:gmatch("[%w_]+") do
            i = i + 1
            if (name:find("ALPHA$") or name:find("WASH$")) and Literal(list[i]) then Flag("local " .. name .. " = " .. list[i]) end
        end
    end
    for call in text:gmatch("SetTextColor(%b())") do
        if Literal(Args(call)[1]) then Flag("SetTextColor " .. Args(call)[1]) end
    end
    return found
end

local ALLOW = W.Allow({
    { "Core/UI/Button.lua: SetColorTexture alpha 0.16", "the primary button variant's fill, not used by the Rep Finder" },
    { "Core/UI/Button.lua: SetColor alpha 0.6", "the primary button variant's border, not used by the Rep Finder" },
    { "Core/UI/ListRow.lua: local SEL_BORDER_ALPHA = 0.6", "the list window's selected border, outside the Rep Finder" },
    { "Core/UI/GroupHeader.lua: SetColor alpha 0.6", "the list window's group header border, outside the Rep Finder" },
    { "Core/UI/GroupHeader.lua: UI.Border alpha 0.6", "the list window's group header border, outside the Rep Finder" },
    { "Core/UI/Window.lua: UI.Border alpha 0.15", "the shared window's faint frame border" },
    { "Core/UI/Menu.lua: UI.Border alpha 0.25", "the unskinned menu's fallback border" },
})

local seeded = table.concat(Scan(table.concat({
    "t:SetAlpha(0.4)", "t:SetAlpha(1)", "t:SetAlpha(UI.IDLE_ALPHA)",
    "t:SetColorTexture(1, 1, 1, 0.12)", "t:SetColorTexture(1, 1, 1, UI.HOVER_ALPHA)",
    "local FILL_ALPHA = 0.6", "local GAP, SEL_WASH = 4, 0.15", "local X_ALPHA = UI.TILE_ALPHA",
    "UI.PanelFill(f, \"BACKGROUND\", { 0.1, 0.1, 0.1, 0.8 })", "UI.PanelFill(f, \"BACKGROUND\", P.raise, 0.5)",
    "UI.PanelFill(f, \"BACKGROUND\", P.raise, UI.TILE_ALPHA)", "fs:SetTextColor(1, 0.82, 0)", "fs:SetTextColor(S.Color(\"gold\"))", "local inset = ICON_INSET * 0.08",
}, "\n")), "; ")
eq(seeded, "SetAlpha 0.4; SetColorTexture alpha 0.12; UI.PanelFill alpha 0.5; UI.PanelFill fallback alpha 0.8; local FILL_ALPHA = 0.6; local SEL_WASH = 0.15; SetTextColor 1",
    "seeded: literal alphas, alpha and wash constants and literal text colours are flagged; named values and arithmetic pass")

local function WritPage(line)
    return line:match("^(Features\\WritCrate\\UI\\%a+%.lua)")
end
eq(WritPage("Features\\WritCrate\\UI\\AHButton.lua"), "Features\\WritCrate\\UI\\AHButton.lua", "the AH button is in the scan")
eq(WritPage("Features\\WritCrate\\UI\\Page.lua"), "Features\\WritCrate\\UI\\Page.lua", "a new Writ UI file is scanned without a list entry")
local function TocPath(line)
    return line:match("^(Core\\UI\\[^\\]+%.lua)") or line:match("^(Core\\Widgets%.lua)") or line:match("^(Core\\Widgets\\[^\\]+%.lua)") or line:match("^(Core\\OptionsWindow%.lua)") or line:match("^(Core\\OptionsSidebar%.lua)") or line:match("^(Features\\RepFinder\\UI\\[^\\]+%.lua)")
        or line:match("^(Features\\Books\\UI\\[^\\]+%.lua)") or WritPage(line) or line:match("^(Core\\Hub\\[^\\]+%.lua)") or line:match("^(Features\\RepTracker\\[^\\]+%.lua)") or line:match("^(Features\\CraftDemand\\UI\\[^\\]+%.lua)")
        or line:match("^(Features\\TurnInRoute\\RoutePage%.lua)") or line:match("^(Features\\TurnInRoute\\RouteStopRow%.lua)") or line:match("^(Features\\TurnInRoute\\RouteSourcesPanel%.lua)") or line:match("^(Features\\TurnInRoute\\RouteStopItems%.lua)") or line:match("^(Features\\TurnInRoute\\RouteCurrentStop%.lua)") or line:match("^(Features\\TurnInRoute\\RouteStopColumns%.lua)") or line:match("^(Features\\TurnInRoute\\RouteStart%.lua)") or line:match("^(Features\\TurnInRoute\\RouteStopsPanel%.lua)")
end
local seededPage = table.concat(Scan("row.icon:SetAlpha(0.7)"), "; ")
eq(seededPage, "SetAlpha 0.7", "seeded: a Writ page file with a literal alpha is flagged")
eq(TocPath("Features\\WritCrate\\UI\\Controls.lua"), "Features\\WritCrate\\UI\\Controls.lua", "a Writ page file is in scope")
eq(TocPath("Core\\Hub\\Seed.lua"), "Core\\Hub\\Seed.lua", "seeded: a Core/Hub file is in scope")
eq(TocPath("Core\\Widgets\\Seed.lua"), "Core\\Widgets\\Seed.lua", "seeded: a settings widget file is in scope")
ok(TocPath("Core\\Widgets.lua") and TocPath("Core\\OptionsWindow.lua") and TocPath("Core\\OptionsSidebar.lua"), "the widget kit and the settings page are in scope")
eq(table.concat(Scan("rail:SetAlpha(0.4)"), "; "), "SetAlpha 0.4", "seeded: a Hub file with a literal alpha is flagged")
eq(ALLOW.Match("Core/Hub/Seed.lua: SetAlpha 0.4"), false, "and no allowlist entry covers it")
local paths = { "Core/UI.lua" }
local toc = assert(assert(loadfile(".tools/tests/toc.lua"))().Open())
for line in toc:lines() do
    local path = TocPath(line)
    if path then paths[#paths + 1] = (path:gsub("\\", "/")) end
end
toc:close()
ok(#paths > 30, "the scan covers Core/UI and the Rep Finder UI: " .. #paths)
local bookPaths = 0
for _, path in ipairs(paths) do if path:find("^Features/Books/UI/") then bookPaths = bookPaths + 1 end end
eq(bookPaths, 4, "the scan covers the book window UI")
local hubPaths = {}
for _, path in ipairs(paths) do if path:find("^Core/Hub/") then hubPaths[#hubPaths + 1] = path end end
eq(table.concat(hubPaths, ","), "Core/Hub/Contract.lua,Core/Hub/Hub.lua,Core/Hub/Rail.lua,Core/Hub/Window.lua,Core/Hub/Settings.lua,Core/Hub/Today.lua,Core/Hub/TodayReady.lua,Core/Hub/TodayRunning.lua,Core/Hub/Helpers.lua,Core/Hub/Features.lua,Core/Hub/FeatureHints.lua", "the scan covers the hub files")
local routePaths = 0
for _, path in ipairs(paths) do if path:find("^Features/TurnInRoute/") then routePaths = routePaths + 1 end end
eq(routePaths, 8, "the scan covers the Route page, its row, the Add panel and the Next stop panel")
local repTrackerPaths = 0
for _, path in ipairs(paths) do if path:find("^Features/RepTracker/") then repTrackerPaths = repTrackerPaths + 1 end end
ok(repTrackerPaths >= 7, "the scan covers the Rep Tracker: " .. repTrackerPaths)

local inPaths = {}
for _, path in ipairs(paths) do inPaths[path] = true end
for _, name in ipairs({ "Grid", "TitleBand", "Panel", "ColumnHeader", "TwoLineRow", "TableRow", "FilterButton", "StatCell", "FactLine" }) do
    ok(inPaths["Core/UI/" .. name .. ".lua"], "the scan covers Core/UI/" .. name .. ".lua")
end

local offenders = {}
for _, path in ipairs(paths) do
    local f = assert(io.open(path, "r"))
    local text = f:read("*a")
    f:close()
    for _, what in ipairs(Scan(text)) do
        local key = path .. ": " .. what
        if not ALLOW.Match(key) then offenders[#offenders + 1] = key end
    end
end
ok(#offenders == 0, "literal alphas and colours outside the design constants: " .. table.concat(offenders, "; "))
ok(#ALLOW.Unused() == 0, "stale literal allowlist entries: " .. table.concat(ALLOW.Unused(), "; "))
