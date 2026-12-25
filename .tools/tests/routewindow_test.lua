local F = assert(loadfile('.tools/tests/frames.lua'))()
local env = F.Install()
local savedErrorHandler = _G.geterrorhandler
_G.geterrorhandler = function() return function(err) error(err) end end
addon('Core/UI.lua'); addon('Core/Theme.lua')
for _, f in ipairs({ 'Palette', 'Textures', 'Style', 'IconButton', 'ScrollArea', 'Window' }) do addon('Core/UI/' .. f .. '.lua') end
addon('Features/TurnInRoute/RouteSources.lua'); addon('Features/TurnInRoute/RouteRows.lua')
addon('Features/TurnInRoute/RouteLeg.lua'); addon('Features/TurnInRoute/RouteWindow.lua')
local settings = { windowPoint = { 'CENTER', 'CENTER', 35, -45 } }
ns.GetSettings = function() return settings end
local calls = {}
local roles = {}
local originalText = ns.UI.Style.Text
ns.UI.Style.Text = function(parent, role, color, layer) local fs = originalText(parent, role, color, layer); roles[fs] = color and (role .. " " .. color) or role; return fs end
local scrolls, realScroll = {}, ns.UI.ScrollArea
ns.UI.ScrollArea = function(...) local area = realScroll(...); scrolls[area] = true; return area end
local win = ns.RouteWindow.Create({ onArrow = function(l) calls.arrow = l end, onSkip = function(l) calls.skip = l end,
    onRefresh = function() calls.refresh = true end, onStop = function() calls.stop = true end,
    onSettings = function() calls.settings = true end })
ns.UI.ScrollArea = realScroll
ok(scrolls[win.scroll], 'route owns the shared scroll area it constructed')
local function leg(n, name, zone)
    return { number = n, stop = { name = name or 'NPC', zone = zone or 'Zone', quests = { 'Quest' }, questIds = { n } }, steps = {} }
end
eq(win.Attach, nil, "the route window attaches to no other window"); eq(win.Detach, nil); eq(win.PlacementIntent, nil)
local point, relative, _, x, y = win.frame:GetPoint(1)
eq(point, 'CENTER'); eq(relative, UIParent); eq(x, 35); eq(y, -45, 'the route window opens at its saved position')
local a, b = leg(1), leg(2)
win:Render(ns.RouteRows.View({ a, b }, {}), {})
eq(win.frame.title.text, 'Quest Route'); eq(win.frame.width, 270); eq(win.frame.titleBar.height, 26)
eq(win.frame:GetScript('OnKeyDown'), nil); eq(win.count.text, '2 stops left')
eq(roles[win.count], 'small grey', 'route footer is small grey')
eq(roles[win.message.title], 'body', 'route message uses body role')
eq(roles[win.blocks[1].npc], 'body', 'route NPC uses body role')
eq(roles[win.blocks[1].zone], 'small grey', 'route zone is small grey')
eq(roles[win.blocks[1].hint], 'small', 'route hint uses the small role')
eq(win.blocks[1].hl.colorTexture[4], ns.UI.SELECTED_ALPHA, "the current leg is filled like any selected row"); eq(win.blocks[2].hl.shown, false)
eq(win.blocks[1].mark.text, '>'); eq(win.refresh.width, 72); eq(win.stop.width, 56)
win:Show(); win.frame.close:GetScript('OnClick')(win.frame.close); eq(win:IsShown(), false)
win.blocks[2]:GetScript('OnClick')(win.blocks[2], 'LeftButton'); eq(calls.arrow, b)
win.blocks[2]:GetScript('OnClick')(win.blocks[2], 'RightButton'); eq(calls.skip, b)
win:Render(ns.RouteRows.View({}, { finished = true }), {})
eq(win.stop.shown, false); eq(win.refresh.shown, true); eq(win.count.shown, false); eq(win.message.title.text, 'Route complete.')
win:Render(ns.RouteRows.View({ a }, { paused = true }), {})
eq(win.banner.shown, true); eq(win.banner.text.text, 'Paused until you leave the instance')
eq(win.banner.icon.atlas, nil); eq(win.banner.icon.file, 'Interface\\LFGFrame\\LFGIcon-Dungeon', 'without the atlas the banner shows the LFG dungeon icon, never nothing')
a.stop.hint = 'Use the side entrance'
win:Render(ns.RouteRows.View({ a }, {}), {})
eq(win.banner.shown, false, 'resume hides the pause banner')
eq(win.blocks[1].hint.shown, true, 'resume displays the stop hint')
eq(win.blocks[1].hint.text, 'Use the side entrance', 'resume retains the hint text')
a.stop.hint = nil
local long = leg(3, 'Archmage Vargoth the Unbelievably Long', 'Crystalsong Forest')
win:Render(ns.RouteRows.View({ long, a }, {}), {})
eq(win.blocks[1].zone.points[1][1], 'TOPLEFT'); eq(win.blocks[1].npc.wordWrap, false)
eq(win.blocks[2].zone.points[1][1], 'RIGHT')
local many = {}
for i = 1, 12 do many[i] = leg(i) end
UIParent:SetHeight(400)
win:Render(ns.RouteRows.View(many, { arrowLeg = many[12] }), {})
eq(win.frame.height, 240); ok(win.scroll:GetScroll() > 0, 'current last block scrolls into view')
eq(win:IsShown(), false, 'render never shows the window')
win:Show(); win:Render(ns.RouteRows.View({}, {}), {}); eq(win:IsShown(), true, 'render never hides the window')

local block = win.blocks[1]
eq(win.scroll:GetScroll(), 0, 'shrinking content clamps scroll')
win:Render(ns.RouteRows.View({ long }, {}), {})
ok(block.npc.width and block.npc.width <= 232, 'long NPC is bounded by the right edge')
local destination = { name = 'Home' }
local travel = leg(4)
travel.steps = { { kind = 'hearth', to = destination } }
_G.C_Item = { GetItemIconByID = function() return nil end }
_G.C_Spell = { GetSpellTexture = function(id) assert(id, 'spell API called without spell ID'); return 456 end }
win:Render(ns.RouteRows.View({ travel }, {}), {})
eq(block.steps[1].icon.shown, false, 'missing hearth icon is hidden')
local stepText = block.steps[1].text
local bodyStyle = ns.UI.Style.Text(UIParent, 'body')
local captionStyle = ns.UI.Style.Text(UIParent, 'small')
local function sameStyle(actual, expected, label)
    for i = 1, 3 do eq(actual.font[i], expected.font[i], label .. ' font') end
    for i = 1, 4 do eq(actual.textColor[i], expected.textColor[i], label .. ' color') end
end
sameStyle(block.npc, bodyStyle, 'rendered route NPC')
sameStyle(stepText, bodyStyle, 'current step')
win:Render(ns.RouteRows.View({ travel, a }, { arrowLeg = a }), {})
eq(block.steps[1].text, stepText, 'noncurrent redraw reuses the step font string')
sameStyle(stepText, captionStyle, 'noncurrent step')
win:Render(ns.RouteRows.View({ travel }, {}), {})
eq(block.steps[1].text, stepText, 'current redraw reuses the step font string')
sameStyle(stepText, bodyStyle, 'reused current step')
sameStyle(block.npc, bodyStyle, 'reused route NPC')
_G.C_Item.GetItemIconByID = function() return 123 end
win:Render(ns.RouteRows.View({ travel }, {}), {})
eq(block.steps[1].icon.file, 123); eq(block.steps[1].icon.shown, true)
travel.steps = { { kind = 'flight', from = destination, to = destination } }
win:Render(ns.RouteRows.View({ travel }, {}), {})
eq(block.steps[1].icon.shown, false, 'missing atlas hides a pooled item icon')
env.atlases.flightmaster = true
win:Render(ns.RouteRows.View({ travel }, {}), {})
eq(block.steps[1].icon.atlas, 'flightmaster'); eq(block.steps[1].icon.shown, true)
travel.steps[1].passed = true
win:Render(ns.RouteRows.View({ travel }, {}), {})
eq(block.steps[1].icon.shown, false); eq(block.steps[1].done.shown, true)
eq(block.steps[1].done.width, 11, 'missing stepDone atlas falls back to met')
env.atlases['achievementcompare-GreenCheckmark'] = true
win:Render(ns.RouteRows.View({ travel }, {}), {})
eq(block.steps[1].done.width, 9); eq(block.steps[1].done.atlas, 'achievementcompare-GreenCheckmark')
travel.steps = { { kind = 'teleport', spellID = 77, to = destination } }
travel.stop.hint = 'Need a key'; travel.stop.quests = { 'First', 'Second' }; travel.stop.questIds = { 4, 5 }
win:Render(ns.RouteRows.View({ travel, a }, { guidance = { label = 'TomTom', arrow = true, arrowName = 'TomTom' } }))
eq(block.steps[1].icon.file, 456); eq(block.steps[1].done.shown, false)
eq(block.quests[2].shown, true); eq(block.hint.shown, true)
env.Fire(win.blocks[2], 'OnEnter'); eq(win.blocks[2].hl.colorTexture[4], ns.UI.HOVER_ALPHA); eq(win.blocks[2].hl.shown, true); eq(env.tooltip.shown, true)
eq(env.tooltip.lines[1].left, '1. NPC')
eq(env.tooltip.lines[#env.tooltip.lines - 1].left, 'Click: point the TomTom arrow here.', 'the leg tooltip names the guidance')
env.Fire(win.blocks[2], 'OnLeave')
eq(win.blocks[2].hl.shown, false); eq(env.tooltip.shown, false)
travel.stop.hint = nil; travel.stop.quests = { 'First' }; travel.stop.questIds = { 4 }; travel.steps = {}
win:Render(ns.RouteRows.View({ travel }, {}), {})
eq(block.quests[2].shown, false); eq(block.hint.shown, false); eq(block.steps[1].icon.shown, false)
env.Fire(win.refresh, 'OnClick'); env.Fire(win.stop, 'OnClick'); env.Fire(win.frame.settings, 'OnClick')
eq(calls.refresh, true); eq(calls.stop, true); eq(calls.settings, true)
local noop = function() end
local oldHook, oldWipe = _G.hooksecurefunc, _G.wipe
_G.hooksecurefunc = noop
_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
local meta = { keys = { 'quests' } }
ns.RouteState = { legs = {}, Meta = function() return meta end, SetMeta = function(keys) meta = { keys = keys } end,
    Start = noop, SetStart = noop, Waypoints = noop, SetWaypoints = noop, Save = noop }
ns.RouteSources = { Get = function() end, Words = ns.RouteSources.Words, WaypointSteps = function() return {} end, Planning = function() return false end }
ns.RouteMix = { LeftOut = function() return 0 end, Add = noop, SetLeftOut = noop, SetMessage = noop, QuestLogDriven = function() return true end }
ns.RouteView = { Attach = noop, Init = noop, Draw = noop, QueueDraw = noop, PreparePaths = noop }
ns.RouteWaypoints = { Attach = noop, Init = noop, MarkLegs = function() return 0 end, Guided = function() return false end, Marks = function() return false end,
    Guidance = noop, NewRoute = noop, RemoveRoute = noop, ArrowLeg = noop,
    FollowArrow = noop, Navigable = function() return false end }
ns.RoutePause = { Attach = noop, IsPaused = function() return false end, Clear = noop, Update = noop, PassEntrances = noop }
ns.RouteTravel = { Init = noop }
ns.Waypoints = { OnProviderChanged = noop }
local actualCreate, plannerWin = ns.RouteWindow.Create, nil
ns.RouteWindow.Create = function(opts) plannerWin = actualCreate(opts); return plannerWin end
addon('Features/TurnInRoute/RoutePlanner.lua')
local planner = ns.RoutePlanner
planner.Init({ hbd = {} })
local plan = { start = {}, route = { { stop = { name = 'NPC', quests = { 'Q' }, questIds = { 1 } }, steps = {} } } }
planner.Start(plan, {})
env.Fire(plannerWin.frame.titleBar, 'OnDragStart')
planner.Start(plan, {})
local dragPoint, dragRelative = plannerWin.frame:GetPoint(1)
eq(dragRelative, UIParent, 'planner completion during drag keeps the moving frame')
env.Fire(plannerWin.frame.titleBar, 'OnDragStop')
eq(settings.windowPoint[1], dragPoint, 'drag stop saves the actual dragged anchor')
settings.windowPoint = { 'TOP', 'TOP', 12, -34 }
planner.RestorePosition()
local rp, rrel, rrp, rx, ry = plannerWin.frame:GetPoint(1)
eq(rp, 'TOP'); eq(rrel, UIParent); eq(rrp, 'TOP'); eq(rx, 12); eq(ry, -34, "the route window moves to the profile's saved point")
ns.RouteWindow.Create = actualCreate
_G.hooksecurefunc, _G.wipe = oldHook, oldWipe
_G.geterrorhandler = savedErrorHandler

local wordsView = ns.RouteRows.View({ leg(1) }, { words = { verb = 'Pick up' } })
win:Render(wordsView, {}); eq(win.blocks[1].opts.words.verb, 'Pick up', 'view.words reaches the leg update')
win:SetTitle('Book Route'); eq(win.frame.title.text, 'Book Route', 'the title follows SetTitle')
win:SetTitle('Quest Route'); eq(win.frame.title.text, 'Quest Route')

local short, wrapped = leg(1), leg(1)
short.steps = { { kind = 'flight', from = { name = 'A' }, to = { name = 'B' } } }
wrapped.steps = { { kind = 'flight', from = { name = 'Gadgetzan, Tanaris' }, to = { name = "Marshal's Refuge, Un'Goro Crater and well beyond the edge" } } }
win:Render(ns.RouteRows.View({ short }, {}), {}); local oneLine = win.blocks[1].height
win:Render(ns.RouteRows.View({ wrapped }, {}), {})
local stepRow = win.blocks[1].steps[1].text
eq(stepRow.wordWrap, true, 'a long travel step wraps instead of cutting')
ok(win.blocks[1].height > oneLine, 'a wrapped travel step makes its leg taller')
ok(stepRow.height >= stepRow:GetStringHeight(), 'the step line is as tall as its wrapped text')
eq(stepRow.height, 30, 'a two-line travel step is measured before its height is fixed')
local threeLines = leg(1)
threeLines.steps = { { kind = 'flight', from = { name = string.rep('Gadgetzan ', 12) }, to = { name = string.rep('Refuge ', 12) } } }
win:Render(ns.RouteRows.View({ threeLines }, {}), {})
eq(win.blocks[1].steps[1].text.height, 42, 'a travel step wraps to at most three lines')
local function Probe(name)
    local t = win.frame:CreateTexture(nil, 'ARTWORK'); ns.UI.Textures.Apply(t, name)
    return t.atlas or t.file
end
win:Render(ns.RouteRows.View({ leg(1) }, {}), {})
local stopIcon = win.blocks[1].stopIcon
eq(stopIcon.atlas or stopIcon.file, Probe('questActive'), 'a quest route stop shows the quest icon')
eq(stopIcon.width, ns.UI.Textures.DrawSize('questActive', 16))
win:Render(ns.RouteRows.View({ leg(1) }, { words = { stopIcon = 'loreBook' } }), {})
eq(stopIcon.atlas or stopIcon.file, Probe('loreBook'), 'a book route stop shows the book icon')
local bw, bh = ns.UI.Textures.DrawDims('loreBook', 16)
eq(stopIcon.width, bw); eq(stopIcon.height, bh, 'the book icon keeps its own proportions')
win:Render(ns.RouteRows.View({ leg(1) }, {}), {})
eq(stopIcon.atlas or stopIcon.file, Probe('questActive'), 'a later quest route shows the quest icon again')

do
    local opened = {}
    local title = win.titleButton
    ok(title, 'the title is a button')
    eq(title.shown ~= false, true)
    ns.Hub = { Open = function(id) opened[#opened + 1] = id end }
    env.Fire(title, 'OnClick'); eq(#opened, 1); eq(opened[1], 'route', 'the title opens the Route page')
    env.Fire(title, 'OnEnter')
    eq(env.tooltip.lines[1].left, 'Open the route')
    eq(env.tooltip.lines[2].left, 'Shows every stop and what you can add.')
    env.Fire(title, 'OnLeave'); eq(env.tooltip.shown, false)
    ns.Hub = nil
    local okClick = pcall(env.Fire, title, 'OnClick'); ok(okClick, 'no hub: the title click does nothing')
    eq(#opened, 1)
    eq(title:GetScript('OnDragStart') ~= nil, true, 'the title button keeps the window draggable')
end

do
    local l1, l2, l3 = leg(1), leg(2), leg(3)
    win:Render(ns.RouteRows.View({ l1, l2, l3 }, { arrowLeg = l2, strip = true, leftOut = 1 }), {})
    eq(win.blocks[1]:IsShown(), true); eq(win.blocks[2]:IsShown(), true, 'the strip draws the current stop and the next')
    eq(win.blocks[3] == nil or not win.blocks[3]:IsShown(), true, 'and nothing before the current one while none is finished')
    l1.done = true
    win:Render(ns.RouteRows.View({ l1, l2, l3 }, { strip = true, stripStops = 4 }), {})
    eq(win.blocks[1].done, true, 'the last finished stop leads'); eq(win.blocks[1]:GetAlpha(), ns.UI.IDLE_ALPHA, 'greyed out')
    eq(win.blocks[2].current, true); eq(win.blocks[2]:GetAlpha(), 1); eq(win.blocks[3]:IsShown(), true)
    l1.done = nil
    win:Render(ns.RouteRows.View({ l1, l2, l3 }, { arrowLeg = l2, strip = true, leftOut = 1 }), {})
    eq(win.count.text, '3 left - 1 left out', 'a cut count shortens before it drops the stop count')
end

do
    local C = ns.UI.Style.Color
    local title, opened = win.titleButton, 0
    ns.Hub = { Open = function() opened = opened + 1 end }
    env.Fire(title, 'OnEnter')
    local gr, gg, gb = C('gold'); local yr, yg, yb = C('grey')
    local l1, l2 = env.tooltip.lines[1], env.tooltip.lines[2]
    eq(l1.r, gr); eq(l1.g, gg); eq(l1.b, gb, 'the tooltip title is gold')
    eq(l2.r, yr); eq(l2.g, yg); eq(l2.b, yb, 'the detail line is grey')
    env.Fire(title, 'OnLeave')
    settings.windowPoint = nil
    env.Fire(title, 'OnDragStart'); eq(win.frame.moving, true, 'a drag on the title moves the window')
    env.Fire(title, 'OnDragStop'); eq(win.frame.moving, false); ok(settings.windowPoint, 'the drag saves the position')
    eq(opened, 0, 'a drag does not click')
    env.Fire(title, 'OnClick'); eq(opened, 1); eq(win.frame.moving, false, 'a click starts no drag')
    ns.Hub = nil
end

do
    local wide = ns.RouteRows.View({ leg(1), leg(2) }, { strip = true, leftOut = 12 })
    wide.count, wide.shortCount, wide.leftOutText = '25 stops left - 12 left out', '25 left - 12 left out', '12 left out'
    win:Render(wide, {})
    eq(win.count.text, '25 left - 12 left out')
    wide.shortCount = string.rep('x', 40)
    win:Render(wide, {})
    local room = win.count.width or 0
    ok(room > 0 and room <= 270 - 8 - win.refresh.width - win.stop.width - 8, 'the count has a width that ends before Refresh')
    eq(win.count.text, '12 left out', 'a cut count keeps the left-out part')
    win:Render(ns.RouteRows.View({ leg(1), leg(2) }, { strip = true, leftOut = 1 }), {})
    eq(win.count.text, '2 left - 1 left out')
    win:Render(ns.RouteRows.View({ leg(1), leg(2) }, { strip = true }), {})
    eq(win.count.text, '2 stops left', 'a count that fits shows in full')
    for i = 1, 12 do many[i].done = nil end
    win:Render(ns.RouteRows.View(many, { arrowLeg = many[12], strip = true }), {})
    local realContent = win.scroll.SetContentHeight
    win.scroll.SetContentHeight = function() end
    win.scroll.offset = 77
    win:Render(ns.RouteRows.View({}, { finished = true }), {})
    eq(win.scroll.offset, 0, 'a message state resets the scroll')
    win.scroll.SetContentHeight = realContent
end
