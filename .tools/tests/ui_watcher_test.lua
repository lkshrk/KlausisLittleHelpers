local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua"); addon("Core/Reputation.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ProgressBar", "WatcherParts", "Watcher" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI
local settings = {}
ns.GetSettings = function(key)
    settings[key] = settings[key] or {}
    return settings[key]
end
settings.FarmTracker = { point = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 40, y = 500 } }

eq(UI.WATCHER_ALPHA, 0.7); eq(UI.EDGE_ALPHA, 0.8)

local W = UI.Watcher
local function Mode(label)
    local m = { label = label, pauseDetail = label .. " pauses.", stopDetail = label .. " stops." }
    function m.title() return label end
    function m.running() return m.on == true end
    function m.paused() return m.isPaused == true end
    function m.pause() m.isPaused = not m.isPaused; W.Refresh() end
    function m.stop() m.stopped = true; W.Refresh() end
    function m.view() return { summary = { { label = "Elapsed:", value = "00:00:01" } }, rows = {} } end
    return m
end
local A, B = Mode("Alpha"), Mode("Beta")
B.legacyPointKey = "FarmTracker"
W.RegisterMode("a", A); W.RegisterMode("b", B)
eq(W.Frame(), nil, "no frame before a mode starts")

W.Started("nope"); eq(W.Shown(), nil, "an unregistered key shows nothing"); eq(W.Frame(), nil, "and builds no frame")
A.on = true; W.Started("a"); eq(W.Shown(), "a"); ok(W.Frame():IsShown())
W.Started("nope"); eq(W.Shown(), "a", "an unregistered key keeps the shown mode"); ok(W.Frame():IsShown(), "and the frame")
local frame = W.Frame()
local stop, pause, switch = frame.stop, frame.pause, frame.switch
ok(stop and pause and switch, "header buttons exist")
eq(stop.points[1][1], "RIGHT"); eq(frame.header.points[1][1], "LEFT"); eq(stop.points[1][2], frame.header.points[1][2], "title text and buttons centre on the same strip")
for _, b in ipairs({ stop, pause, switch }) do
    eq(b.width, 14); eq(b.height, 14)
    local wash
    for _, c in ipairs(b.children) do if c.kind == "Texture" and c.layer == "HIGHLIGHT" then wash = c end end
    ok(wash and wash.colorTexture[4] == UI.HOVER_ALPHA, "header buttons hover with the shared wash")
end
local MEDIA = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\"
eq(stop.icon.file, MEDIA .. "stop.png", "stop draws its icon"); eq(switch.icon.file, MEDIA .. "switch.png", "switch draws its icon")
ok(not stop.glyph:IsShown() and not switch.glyph:IsShown(), "no text glyphs while the icons draw")
eq(pause.icon.file, MEDIA .. "pause.png", "running shows the pause icon"); ok(pause.icon:IsShown()); ok(not pause.glyph:IsShown(), "no text glyph while the icon draws")
eq(pause.icon.width, 10); eq(pause.icon.height, 10, "the icon is 10 px")
eq(pause.icon.points[1][1], "CENTER", "centred in the button")
local wr, wg, wb = UI.Style.Color("white")
eq(pause.icon.vertexColor[1], wr); eq(pause.icon.vertexColor[2], wg); eq(pause.icon.vertexColor[3], wb, "tinted like the text glyph"); eq(pause.icon.alpha, 1)
ok(not switch:IsShown(), "one running mode: no switch")
eq(frame.header.text, "Alpha")
eq(frame.fill.colorTexture[4], UI.WATCHER_ALPHA, "fill at the watcher alpha")
eq(frame.width, 280, "a short line keeps the minimum width")
local label = frame.labels[1]
eq(label.text, "Elapsed:")
local gr, gg, gb = UI.Style.Color("gold")
eq(label.textColor[1], gr); eq(label.textColor[2], gg); eq(label.textColor[3], gb)
eq(frame.values[1].text, "00:00:01"); eq(frame.values[1].textColor[1], 1, "values are white")
local saved = settings.Watcher.point
ok(saved and saved.x == 40 and saved.y == 500, "a mode's legacy point carries over")
eq(settings.FarmTracker.point, nil, "the old Farm Tracker point is cleared after the copy")
eq(frame.points[1][4], 40); eq(frame.points[1][5], 500)

env.Fire(pause, "OnEnter")
local lines = env.tooltip.lines
eq(lines[1].left, "Pause"); eq(lines[1].r, gr); eq(lines[1].g, gg)
eq(lines[2].left, A.pauseDetail)
local yr = UI.Style.Color("grey")
eq(lines[2].r, yr, "the detail is grey")
env.Fire(pause, "OnClick")
eq(A.isPaused, true); eq(frame.header.text, "Alpha (Paused)"); eq(pause.icon.file, MEDIA .. "play.png", "paused shows the play icon")
eq(env.tooltip.lines[1].left, "Resume", "a click under the mouse rebuilds the tooltip")
env.Fire(pause, "OnClick"); eq(env.tooltip.lines[1].left, "Pause"); eq(pause.icon.file, MEDIA .. "pause.png")
local realApply = UI.Textures.Apply
UI.Textures.Apply = function() return false end
W.Refresh()
eq(pause.glyph.text, "||||", "no art: the text glyph"); ok(pause.glyph:IsShown()); ok(not pause.icon:IsShown())
A.isPaused = true; W.Refresh(); eq(pause.glyph.text, ">", "paused without art: the play glyph")
A.isPaused = false; UI.Textures.Apply = realApply; W.Refresh()
ok(pause.icon:IsShown() and not pause.glyph:IsShown(), "art back: the icon again")
env.Fire(pause, "OnLeave")
local before = #env.tooltip.lines
env.Fire(pause, "OnClick"); env.Fire(pause, "OnClick")
eq(env.tooltip.shown, false, "no tooltip after a click without the mouse"); eq(#env.tooltip.lines, before)
env.Fire(stop, "OnEnter"); eq(env.tooltip.lines[1].left, "Stop"); eq(env.tooltip.lines[2].left, A.stopDetail)

B.on = true; W.Refresh(); eq(W.Shown(), "a", "a running mode never switches on refresh")
ok(switch:IsShown())
env.Fire(switch, "OnEnter")
eq(env.tooltip.lines[1].left, "Show Beta"); eq(env.tooltip.lines[2].left, "The Alpha session keeps running.")
env.Fire(switch, "OnClick"); eq(W.Shown(), "b"); eq(frame.header.text, "Beta")
W.Started("a"); eq(W.Shown(), "a", "a start switches")
local popups = 0
local savedShow = _G.StaticPopup_Show
_G.StaticPopup_Show = function() popups = popups + 1 end
env.Fire(stop, "OnClick"); eq(A.stopped, true); eq(B.stopped, nil, "stop acts on the shown mode")
eq(popups, 0, "the watcher's stop is one click, no popup")
_G.StaticPopup_Show = savedShow
A.on = false; W.Refresh(); eq(W.Shown(), "b", "shown mode stopped: the other shows")
ok(not switch:IsShown(), "the switch hides with one running mode")
B.on = false; W.Refresh(); ok(not W.Frame():IsShown(), "none running: hidden")
eq(W.Shown(), nil)

frame.GetLeft = function() return 120 end
frame.GetTop = function() return 700 end
frame.scripts.OnDragStop(frame)
eq(settings.Watcher.point.x, 120); eq(settings.Watcher.point.y, 700)
eq(settings.Watcher.point.relPoint, "BOTTOMLEFT", "a drag saves the watcher point")
settings.Watcher, settings.FarmTracker = {}, {}
W.Place()
eq(frame.points[1][1], "TOPLEFT"); eq(frame.points[1][4], 300); eq(frame.points[1][5], -250, "a profile reset gives the default point")
eq(settings.Watcher.point, nil, "the default is not written to the profile")
local probe = UI.ProgressBar(UIParent, { width = 100, color = { 0.2, 0.4, 0.6 } })
probe:SetValue(30, 100); probe:SetProjected(50)
ok(probe.projected:IsShown(), "a projected value past the fill shows")
eq(probe.projected.width, 20); eq(probe.projected.points[1][4], 30, "it starts at the fill's end")
eq(probe.projected.colorTexture[1], 0.2); eq(probe.projected.colorTexture[4], UI.IDLE_ALPHA)
probe:SetBarWidth(200); eq(probe.projected.width, 40, "a new width keeps the projected value")
probe:SetProjected(30); ok(not probe.projected:IsShown(), "a value at the fill hides it")
probe:SetProjected(10); ok(not probe.projected:IsShown(), "a value below the fill hides it")
probe:SetProjected(500); eq(probe.projected.width, 140, "the projected fill stops at the bar's end")
probe:SetColor(0.9, 0.1, 0.1); eq(probe.projected.colorTexture[1], 0.9, "the projected fill follows the bar colour")
local looksTargets, register = {}, UI.OnLooksChanged
UI.OnLooksChanged = function(t) looksTargets[#looksTargets + 1] = t end
local accentBar = UI.ProgressBar(UIParent, { width = 100 })
UI.OnLooksChanged = register
eq(looksTargets[1], accentBar, "the bar registers for looks changes")
accentBar:SetValue(10, 100); accentBar:SetProjected(40)
local accent = UI.Accent
UI.Accent = function() return 0.3, 0.7, 0.5 end
looksTargets[1]:OnLooksChanged()
UI.Accent = accent
eq(accentBar.projected.colorTexture[1], 0.3, "a looks change repaints the projected fill")
eq(accentBar.projected.colorTexture[2], 0.7); eq(accentBar.projected.colorTexture[4], UI.IDLE_ALPHA)
eq(accentBar.fill.colorTexture[1], 0.3, "and the fill")

local function HasWash(f)
    for _, c in ipairs(f.children) do
        if c.kind == "Texture" and c.layer == "HIGHLIGHT" and c.colorTexture[4] == UI.HOVER_ALPHA
            and c.points[1] and c.points[1][2] == f and c.points[2] and c.points[2][1] == "BOTTOMRIGHT" then return true end
    end
    return false
end
local P = UI.WatcherParts
local redLines = P.TooltipLines({ { "Locked", "red" }, { "Plain" } })
UI.ShowLinesTooltip(UIParent, redLines)
local red = UI.Style.Color("red")
eq(env.tooltip.lines[1].left, "Locked"); eq(env.tooltip.lines[1].r, red, "a red line is red")
eq(env.tooltip.lines[2].r, 1, "a line without a colour is white")
UI.ShowLinesTooltip(UIParent, P.TooltipLines({ { "x", "nope" } }))
eq(env.tooltip.lines[1].r, 1, "an unknown colour falls back to white, as UI.Style.Color does")
UI.ShowItemTooltip(UIParent, 5, { { "Locked", "red" } })
eq(env.tooltip.lines[2].left, "Locked"); eq(env.tooltip.lines[2].r, red, "item tooltip lines use the same colour rule")
UI.ShowItemTooltip(UIParent, 5, { { "x", "nope" } })
eq(env.tooltip.lines[2].r, 1, "and fall back to white the same way")
UI.HideTooltip()

local function FarmView()
    return { summary = { { label = "Elapsed:", value = "00:00:01" } },
        rows = { { name = "Fish", cells = { "3" } } } }
end
local C = Mode("Gamma")
C.view = FarmView
W.RegisterMode("c", C)
C.on = true; W.Started("c")
frame = W.Frame()
eq(#frame.lineFrames, 0, "farm rows create no line frames")
ok(not (frame.bar and frame.bar:IsShown()), "no bar without view.bar")
ok(not (frame.hint and frame.hint:IsShown()), "no hint without view.hint")
eq(frame.labels[1].points[1][5], -25, "the summary starts a gap under the title line")
ok(-frame.labels[1].points[1][5] - 20 >= 1 + 4, "farm summary is at least 4 px below the title line")
eq(frame.height, 25 + 14 + 9 + 14 + 6, "farm layout")
C.on = false

local clicked
local R = Mode("Rep")
R.titleClick = function(owner) clicked = owner end
R.view = function()
    return {
        summary = {
            { label = "Standing:", value = "Honored 3,200/12,000" },
            { label = "Rep/hour:", value = "1,850", tooltip = { { "Reputation per hour", "gold" }, { "Session: 1,850", "white" } } },
        },
        hint = { text = "Bank not seen: open your bank once",
            tooltip = { { "Bank count unknown", "gold" }, { "Held counts show your bags only.", "grey" } } },
        bar = { cur = 3200, max = 12000, projected = 4200, reaction = 6, name = "Timbermaw Hold", standingText = "Honored 3,200/12,000" },
        rows = { { name = "Feather", itemID = 21377, cells = { "(", "12", ") ", "+250" }, colors = { [4] = "green" },
            tooltip = { { "12 looted this session", "white" }, { "No reputation at Exalted.", "grey" } } } },
    }
end
W.RegisterMode("r", R)
R.on = true; W.Started("r")
local bar = frame.bar
ok(bar:IsShown(), "the bar shows"); eq(bar.height, 6)
eq(bar.points[1][4], 6); eq(bar.points[1][5], -25, "4 px under the title line")
eq(bar.width, frame.width - 12, "across the inner width")
ok(bar.fill:IsShown(), "the fill shows")
ok(bar.projected:IsShown(), "the projected fill shows"); eq(bar.projected.colorTexture[4], UI.IDLE_ALPHA)
local rr, rg = ns.Reputation.Color(6)
eq(bar.fill.colorTexture[1], rr); eq(bar.fill.colorTexture[2], rg)
eq(bar.track.colorTexture[1], rr); eq(bar.track.colorTexture[4], UI.TRACK_ALPHA)
env.Fire(bar, "OnEnter")
lines = env.tooltip.lines
eq(lines[1].left, "Timbermaw Hold"); eq(lines[1].r, gr)
eq(lines[2].left, "Honored 3,200/12,000"); eq(lines[2].r, 1)
eq(lines[3].left, "+1,000 from held items"); eq(lines[3].r, 1)

local tips = frame.tipFrames
ok(tips[2] and tips[2]:IsShown() and tips[2].mouse, "a summary line with a tooltip gets a mouse frame")
ok(not (tips[1] and tips[1]:IsShown()), "a line without one gets none")
ok(HasWash(tips[2]), "summary tooltip lines hover with the shared wash")
env.Fire(tips[2], "OnEnter")
eq(env.tooltip.lines[1].left, "Reputation per hour"); eq(env.tooltip.lines[1].r, gr)
eq(env.tooltip.lines[2].left, "Session: 1,850"); eq(env.tooltip.lines[2].r, 1)

local hint = frame.hint
ok(hint:IsShown()); eq(hint.text, "Bank not seen: open your bank once")
ok(frame.hintFrame.mouse, "the hint takes the mouse")
ok(HasWash(frame.hintFrame), "the hint hovers with the shared wash")
env.Fire(frame.hintFrame, "OnEnter")
eq(env.tooltip.lines[1].left, "Bank count unknown"); eq(env.tooltip.lines[1].r, gr)
eq(env.tooltip.lines[2].left, "Held counts show your bags only."); eq(env.tooltip.lines[2].r, yr)

eq(#frame.lineFrames, 1, "an item row gets a line frame")
local row = frame.lineFrames[1]
ok(row:IsShown() and row.mouse, "mouse-enabled")
local rowWash
for _, c in ipairs(row.children) do if c.kind == "Texture" and c.layer == "HIGHLIGHT" then rowWash = c end end
local function WashOk(f, w)
    local c = w.colorTexture
    return c[1] == 1 and c[2] == 1 and c[3] == 1 and c[4] == UI.HOVER_ALPHA and w.layer == "HIGHLIGHT" and not w.locked
        and w.points[1] ~= nil and w.points[1][2] == f and w.points[2] ~= nil and w.points[2][1] == "BOTTOMRIGHT"
end
ok(rowWash and WashOk(row, rowWash), "the row hovers with the shared white wash, full row")
ok(HasWash(row), "at full size")
local savedAlpha, savedPoints = rowWash.colorTexture[4], rowWash.points
rowWash.colorTexture[4] = 0.5
ok(not WashOk(row, rowWash), "seeded: a wash with the wrong alpha is flagged")
rowWash.colorTexture[4] = savedAlpha
rowWash.points = { savedPoints[1] }
ok(not WashOk(row, rowWash), "seeded: a wash anchored to less than the full row is flagged")
rowWash.points = savedPoints
local washes = 0
for _, c in ipairs(row.children) do if c.kind == "Texture" and c.layer == "HIGHLIGHT" then washes = washes + 1 end end
eq(washes, 1, "one wash per row")
env.Fire(row, "OnEnter")
eq(env.tooltip.itemID, 21377)
eq(env.tooltip.lines[1].left, " ")
eq(env.tooltip.lines[2].left, "12 looted this session"); eq(env.tooltip.lines[2].r, 1)
eq(env.tooltip.lines[3].left, "No reputation at Exalted."); eq(env.tooltip.lines[3].r, yr)
env.Fire(row, "OnLeave"); eq(env.tooltip.shown, false)
eq(rowWash.colorTexture[1], 1); eq(rowWash.colorTexture[2], 1); eq(rowWash.colorTexture[3], 1, "the row wash is white")
eq(rowWash.blendMode, "BLEND"); eq(rowWash.points[1][2], row); eq(rowWash.points[2][1], "BOTTOMRIGHT", "over the full row")
ok(rowWash.shown ~= false and not row.highlightLocked, "a HIGHLIGHT wash the game clears on leave, never locked on")

local function TitlesGold(f)
    local bad, checked = {}, 0
    for i, tip in pairs(f.tipFrames) do
        if tip:IsShown() then
            checked = checked + 1
            env.Fire(tip, "OnEnter")
            local first = env.tooltip.lines[1]
            if #env.tooltip.lines > 1 and not (first and first.r == gr and first.g == gg and first.b == gb) then bad[#bad + 1] = i end
            env.Fire(tip, "OnLeave")
        end
    end
    return bad, checked
end
local badTitles, checkedTips = TitlesGold(frame)
eq(#badTitles, 0, "every summary tooltip with a title starts gold"); eq(checkedTips, 1, "the check sees the summary tooltip")
local realView = R.view
R.view = function()
    local v = realView()
    v.summary[2].tooltip = { { "Reputation per hour", "white" }, { "Session: 1,850", "white" } }
    return v
end
W.Refresh()
eq(#TitlesGold(frame), 1, "seeded: a summary tooltip whose title is not gold is flagged")
R.view = realView
W.Refresh()
frame.moving = nil
env.Fire(row, "OnDragStart"); ok(frame.moving, "dragging a row moves the watcher")
for name, f in pairs({ hint = frame.hintFrame, bar = bar, title = frame.titleButton, summary = tips[2] }) do
    frame.moving = nil
    env.Fire(f, "OnDragStart"); ok(frame.moving, "dragging the " .. name .. " moves the watcher")
    frame.GetLeft, frame.GetTop = function() return 50 end, function() return 600 end
    env.Fire(f, "OnDragStop"); eq(settings.Watcher.point.x, 50, "and a drop there saves the point")
    settings.Watcher.point = nil
end
local green = UI.Style.Color("green")
local cell
for _, c in ipairs(frame.children) do if c.kind == "FontString" and c.text == "+250" then cell = c end end
eq(cell.textColor[1], green, "a row cell takes its colour")

ok(frame.titleButton:IsShown() and frame.titleButton.mouse, "a title click mode puts the header on a button")
env.Fire(frame.titleButton, "OnClick")
eq(clicked, frame.titleButton, "clicking the title calls titleClick")
do
    local reg = {}
    for _, c in ipairs(frame.titleButton.clicks or {}) do reg[c] = true end
    ok(reg.LeftButtonUp and reg.RightButtonUp, "title registers both buttons")
    local got, original = nil, R.titleClick
    R.titleClick = function(_, mouseButton) got = mouseButton end
    env.Fire(frame.titleButton, "OnClick", "RightButton")
    eq(got, "RightButton", "the mouse button reaches titleClick")
    R.titleClick = original
    ok(frame.titleButton.scripts.OnDragStart and frame.titleButton.scripts.OnDragStop, "the drag scripts stay")
end
local title = frame.titleButton
ok(HasWash(title), "the title hovers with the shared wash")
eq(title.height, 14, "at the header's full line height")
eq(title.width, #frame.header.text * 5, "as wide as the header text")
env.tooltip.shown = false
env.Fire(title, "OnEnter"); eq(env.tooltip.shown, false, "no tooltip without titleVerb")
R.titleVerb, R.titleDetail = "Choose faction", "Tracks another faction's reputation."
W.Refresh()
env.Fire(title, "OnEnter")
eq(env.tooltip.shown, true)
eq(env.tooltip.lines[1].left, "Choose faction"); eq(env.tooltip.lines[1].r, gr, "a gold verb")
eq(env.tooltip.lines[2].left, R.titleDetail); eq(env.tooltip.lines[2].r, yr, "a grey detail")
env.Fire(title, "OnLeave"); eq(env.tooltip.shown, false, "leaving hides it")
R.titleDetail = { "First detail.", "Second detail." }
env.Fire(title, "OnEnter")
eq(#env.tooltip.lines, 3, "a list detail gives a tooltip of 3 lines")
eq(env.tooltip.lines[2].left, "First detail."); eq(env.tooltip.lines[2].r, yr)
eq(env.tooltip.lines[3].left, "Second detail."); eq(env.tooltip.lines[3].r, yr, "each detail line is grey")
env.Fire(title, "OnLeave")
R.titleDetail = "Tracks another faction's reputation."
local narrow = title.width
R.isPaused = true; W.Refresh()
eq(frame.header.text, "Rep (Paused)")
eq(title.width, #"Rep (Paused)" * 5, "the title button widens with the paused header"); ok(title.width > narrow)
R.isPaused = false; W.Refresh()
R.on = false; C.on = true; W.Started("c")
ok(not frame.titleButton:IsShown(), "no title button without titleClick")
ok(not bar:IsShown(), "the bar hides for a view without one")
ok(not frame.hint:IsShown() and not frame.hintFrame:IsShown(), "the hint hides")
ok(not row:IsShown(), "line frames hide for rows without an item")
ok(not tips[2]:IsShown(), "summary tooltip frames hide")
eq(frame.height, 25 + 14 + 9 + 14 + 6, "and the farm layout comes back")
settings.Watcher.point = nil
settings.LateFarm = { point = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 77, y = 88 } }
W.Place()
eq(frame.points[1][4], 300, "drawn before the legacy mode registers: the default point")
local late = Mode("Late")
late.legacyPointKey = "LateFarm"
W.RegisterMode("late", late)
eq(settings.Watcher.point.x, 77, "a mode registering after the draw still migrates its legacy point")
eq(settings.LateFarm.point, nil, "and clears it")
eq(frame.points[1][4], 77); eq(frame.points[1][5], 88, "the shown watcher moves there")
C.on = false
local G = Mode("Grow")
local long, reserve, header = true, nil, nil
G.view = function()
    return { summary = { { label = "Elapsed:", value = long and string.rep("9", 80) or "1", reserve = reserve } },
        header = header, rows = header and { { name = "Stone", cells = { "1", "+25" } } } or {} }
end
W.RegisterMode("g", G)
G.on = true; W.Started("g")
local wide = frame.width
local value = frame.values[1]
eq(value.points[1][1], "TOPRIGHT"); eq(value.points[1][4], -6, "a value ends one pad from the right edge, like the bar")
eq(wide, 6 + #"Elapsed:" * 5 + 6 + 80 * 5 + 6, "no room for the header buttons in the value column")
eq(frame.bar.width, wide - 12, "the bar ends on the same edge")
long = false; W.Refresh()
eq(frame.width, wide, "the width never shrinks during a session")
G.on = false; W.Refresh(); ok(not frame:IsShown())
G.on = true; W.Started("g")
eq(frame.width, 280, "a new session starts from its own content")
reserve = string.rep("0", 70); W.Refresh()
eq(frame.width, 6 + #"Elapsed:" * 5 + 6 + 70 * 5 + 6, "a reserve template holds the width of a short value")
ok(not frame.measure:IsShown(), "measured on a hidden string")
reserve = nil
header = { "Looted", "Rep" }; W.Refresh()
local heads = frame.columnHeaders
ok(heads[1]:IsShown() and heads[2]:IsShown(), "a header line over the rows")
local yr2, yg2 = UI.Style.Color("grey")
eq(heads[1].textColor[1], yr2); eq(heads[1].textColor[2], yg2, "grey")
eq(heads[2].points[1][4], -6, "the last header ends on the right edge")
local cells = {}
for _, c in ipairs(frame.children) do
    if c.kind == "FontString" and c.shown and (c.text == "1" or c.text == "+25") and c.points[1] and c.points[1][1] == "TOPRIGHT" then cells[c.text] = c end
end
eq(cells["+25"].points[1][4], -6); eq(cells["1"].points[1][4], heads[1].points[1][4], "a header shares its column's right edge")
eq(heads[1].points[1][4], -6 - math.max(#"Rep", #"+25") * 5 - 8, "columns 8 px apart under a header")
eq(cells["1"].points[1][5], heads[1].points[1][5] - 14, "the rows start a line below the header")
header = nil; W.Refresh()
ok(not heads[1]:IsShown() and not heads[2]:IsShown(), "no header: hidden")
long = true; W.Refresh()
ok(frame.width > 280, "rep grows with its content")
local H = Mode("Farm")
W.RegisterMode("h", H)
H.on = true; W.Started("h"); eq(W.Shown(), "h", "farm starts over rep")
eq(frame.width, 280, "farm draws from its own content")
long = false
H.on = false; W.Refresh(); eq(W.Shown(), "g", "stopping farm shows rep again")
eq(frame.width, 280, "rep's width starts again from its own content")
G.on = false; W.Refresh()
local S = Mode("Sub")
S.view = function()
    return { summary = { { label = "To:", value = "1h 00m" },
        { label = "with items wide", value = "50m", color = "green", indent = true, labelColor = "grey" } }, rows = {} }
end
W.RegisterMode("s", S)
S.on = true; W.Started("s")
local parentLabel, subLabel = frame.labels[1], frame.labels[2]
eq(parentLabel.points[1][4], 6); eq(subLabel.points[1][4], 6 + 10, "an indented label sits 10 px in")
local sr, sg = UI.Style.Color("grey")
eq(subLabel.textColor[1], sr); eq(subLabel.textColor[2], sg, "a grey label colour")
eq(parentLabel.textColor[1], gr, "labels default to gold")
local gnr = UI.Style.Color("green")
eq(frame.values[2].textColor[1], gnr); eq(frame.values[2].points[1][4], -6, "a sub-row value on the same right edge")
eq(frame.width, math.max(280, 6 + 10 + #"with items wide" * 5 + 6 + #"1h 00m" * 5 + 6), "the label column includes the indent")
S.view = function() return { summary = { { label = "To:", value = "1" }, { label = "Plain:", value = "2" } }, rows = {} } end
W.Refresh()
eq(frame.labels[2].textColor[1], gr, "a reused label string gets gold back"); eq(frame.labels[2].points[1][4], 6, "and no indent")
S.on = false; W.Refresh()

do
    for _, m in ipairs({ A, B }) do m.on = false end
    W.Refresh()
    local T, U = Mode("Ticked"), Mode("Other")
    local draws, tickDirty, ticks = 0, false, 0
    T.view = function() draws = draws + 1; return { summary = {}, rows = {} } end
    function T.tick() ticks = ticks + 1; return tickDirty end
    W.RegisterMode("t", T); W.RegisterMode("u", U)
    local tickersBefore = #env.tickers
    T.on = true; W.Started("t")
    eq(#env.tickers, tickersBefore + 1, "a running mode starts one shared ticker")
    local ticker = env.tickers[#env.tickers]
    U.on = true; W.Started("t")
    eq(#env.tickers, tickersBefore + 1, "a second running mode shares the ticker")
    draws = 0; ticker.fn()
    eq(ticks, 1, "the ticker runs a running mode's tick"); eq(draws, 1, "and redraws a running shown mode every second")
    T.isPaused = true; draws = 0
    for _ = 1, 4 do ticker.fn() end
    eq(draws, 0, "a paused shown mode skips the per-second redraw")
    ticker.fn()
    eq(draws, 1, "a paused shown mode still redraws every five seconds")
    draws = 0; tickDirty = true; ticker.fn()
    eq(draws, 1, "a paused mode whose tick reports a change redraws at once")
    tickDirty = false; T.on = false; ticks = 0; ticker.fn()
    eq(ticks, 0, "a stopped mode's tick is skipped")
    ok(not ticker.cancelled, "the ticker runs while one mode still runs")
    U.on = false; W.Refresh()
    ok(ticker.cancelled, "the ticker is cancelled once the last mode stops")
    T.isPaused = false
end
env.Restore()
