local F = assert(loadfile('.tools/tests/frames.lua'))()
local env = F.Install()
local savedErrorHandler = _G.geterrorhandler
_G.geterrorhandler = function() return function(err) error(err) end end
addon('Core/UI.lua'); addon('Core/Skin.lua')
for _, f in ipairs({ 'Palette', 'Textures', 'Style', 'IconButton', 'ScrollArea', 'Window' }) do addon('Core/UI/' .. f .. '.lua') end
addon('Features/TurnInRoute/RouteRows.lua')
addon('Features/TurnInRoute/RouteLeg.lua'); addon('Features/TurnInRoute/RouteWindow.lua')
local settings = { windowPoint = { 'CENTER', 'CENTER', 35, -45 } }
ns.GetSettings = function() return settings end
local calls = {}
local canReattach = true
local roles = {}
local originalText = ns.UI.Style.Text
ns.UI.Style.Text = function(parent, role, layer) local fs = originalText(parent, role, layer); roles[fs] = role; return fs end
local scrolls, realScroll = {}, ns.UI.ScrollArea
ns.UI.ScrollArea = function(...) local area = realScroll(...); scrolls[area] = true; return area end
local win = ns.RouteWindow.Create({ canReattach = function() return canReattach end, onArrow = function(l) calls.arrow = l end, onSkip = function(l) calls.skip = l end,
    onRefresh = function() calls.refresh = true end, onStop = function() calls.stop = true end,
    onSettings = function() calls.settings = true end })
ns.UI.ScrollArea = realScroll
ok(scrolls[win.scroll], 'route owns the shared scroll area it constructed')
local function leg(n, name, zone)
    return { number = n, stop = { name = name or 'NPC', zone = zone or 'Zone', quests = { 'Quest' }, questIds = { n } }, steps = {} }
end
local parent = CreateFrame('Frame', nil, UIParent)
parent:SetSize(800, 496); parent.GetLeft = function() return 100 end; parent.GetRight = function() return 900 end
UIParent:SetWidth(1400)
win:Attach(parent)
local point, relative, relativePoint = win.frame:GetPoint(1)
eq(point, 'TOPLEFT', 'route attaches to the right when it fits')
eq(relative, parent); eq(relativePoint, 'TOPRIGHT')
parent.GetLeft = function() return 500 end; parent.GetRight = function() return 1300 end
env.Fire(win.frame, 'OnUpdate')
point, relative, relativePoint = win.frame:GetPoint(1)
eq(point, 'TOPRIGHT', 'route moves left when the right side does not fit'); eq(relative, parent); eq(relativePoint, 'TOPLEFT')
win.frame.GetLeft = function(self)
    local p, rel, _, x = self:GetPoint(1)
    if rel == parent then return (parent:GetLeft() * 1.5 - self:GetWidth() * 0.75) / 0.75 end
    if p == 'TOPLEFT' then return x end
    return 0
end
win.frame.GetTop = function(self)
    local _, rel, _, _, y = self:GetPoint(1)
    if rel == parent then return 720 / 0.75 end
    return y
end
parent.GetEffectiveScale = function() return 1.5 end
win.frame.GetEffectiveScale = function() return 0.75 end
rawset(UIParent, 'GetEffectiveScale', function() return 1 end)
local beforeX, beforeY = win.frame:GetLeft() * 0.75, win.frame:GetTop() * 0.75
win:Show(); parent:Hide()
point, relative = win.frame:GetPoint(1)
eq(point, 'TOPLEFT'); eq(relative, UIParent, 'closing Rep Finder detaches from its frame'); eq(win:IsShown(), true)
local _, _, _, x, y = win.frame:GetPoint(1)
eq(x * 0.75, beforeX, 'detach preserves physical left coordinate')
eq(y * 0.75, beforeY, 'detach preserves physical top coordinate')
eq(settings.windowPoint[3], 35); eq(settings.windowPoint[4], -45)
win:Detach()
point, relative, _, x, y = win.frame:GetPoint(1)
eq(point, 'CENTER'); eq(relative, UIParent); eq(x, 35); eq(y, -45, 'independent route restores saved standalone position')
parent:Show(); win:Attach(parent); parent:Hide()
parent:Show(); point, relative = win.frame:GetPoint(1)
eq(point, 'TOPRIGHT'); eq(relative, parent, 'reopening Rep Finder reattaches the visible route')
parent:Hide(); canReattach = false; parent:Show()
_, relative = win.frame:GetPoint(1)
eq(relative, UIParent, 'unrelated or inactive routes remain detached')
canReattach = true
parent:Hide(); parent:Show()
_, relative = win.frame:GetPoint(1)
eq(relative, UIParent, 'rejected reattachment does not survive later reopenings')
win:Attach(parent); env.combat = true; parent:Hide(); parent:Show()
_, relative = win.frame:GetPoint(1)
eq(relative, parent, 'combat defers position changes')
env.combat = false; env.FireEvent('PLAYER_REGEN_ENABLED')
_, relative = win.frame:GetPoint(1)
eq(relative, parent, 'reopening in combat attaches after combat')
parent:Hide(); win:Hide(); parent:Show(); win:Show()
_, relative = win.frame:GetPoint(1)
eq(relative, parent, 'hidden route reattaches when shown after Rep Finder reopens')
env.combat = true; parent:Hide()
beforeX, beforeY = win.frame:GetLeft() * 0.75, win.frame:GetTop() * 0.75
parent.GetLeft = function() return 600 end
parent.GetRight = function() return 1400 end
parent:Show(); parent:Hide()
env.combat = false; env.FireEvent('PLAYER_REGEN_ENABLED')
_, relative, _, x, y = win.frame:GetPoint(1)
eq(relative, UIParent, 'repeated close detaches after combat')
eq(x * 0.75, beforeX, 'repeated close preserves original left')
eq(y * 0.75, beforeY, 'repeated close preserves original top')
parent:Show(); win:Attach(parent); env.combat = true; parent:Hide()
beforeX, beforeY = win.frame:GetLeft() * 0.75, win.frame:GetTop() * 0.75
parent.GetLeft = function() return 700 end
parent.GetRight = function() return 1500 end
parent:Show(); canReattach = false
env.combat = false; env.FireEvent('PLAYER_REGEN_ENABLED')
_, relative, _, x, y = win.frame:GetPoint(1)
eq(relative, UIParent, 'combat placement rechecks route eligibility after combat')
eq(x * 0.75, beforeX, 'ineligible deferred reattachment preserves left')
eq(y * 0.75, beforeY, 'ineligible deferred reattachment preserves top')
canReattach = true
win:Attach(parent); env.combat = true; parent:Hide(); parent:Show(); win:Hide()
beforeX, beforeY = win.frame:GetLeft() * 0.75, win.frame:GetTop() * 0.75
env.combat = false; env.FireEvent('PLAYER_REGEN_ENABLED')
_, relative, _, x, y = win.frame:GetPoint(1)
eq(relative, UIParent, 'hidden deferred route remains detached')
eq(x * 0.75, beforeX, 'hidden deferred reattachment preserves left')
eq(y * 0.75, beforeY, 'hidden deferred reattachment preserves top')
win:Hide()
parent:Show(); win:Attach(parent); win:Show()
env.Fire(win.frame.titleBar, 'OnDragStart')
point, relative = win.frame:GetPoint(1)
eq(relative, parent, 'drag starts without jumping to standalone position'); eq(point, 'TOPRIGHT')
win:Detach()
_, relative = win.frame:GetPoint(1)
eq(relative, parent, 'replacement during drag does not restore old position')
env.Fire(win.frame.titleBar, 'OnDragStop')
parent:Hide(); point, relative = win.frame:GetPoint(1)
eq(relative, parent, 'closing after drag does not restore an old position'); eq(point, 'TOPRIGHT')
parent:Show(); env.Fire(win.frame, 'OnUpdate')
point, relative = win.frame:GetPoint(1)
eq(relative, parent); eq(point, 'TOPRIGHT', 'manual drag does not reattach on reopen')
win:Hide()
local a, b = leg(1), leg(2)
win:Render(ns.RouteRows.View({ a, b }, {}), {})
eq(win.frame.title.text, 'Quest Route'); eq(win.frame.width, 270); eq(win.frame.titleBar.height, 26)
eq(win.frame:GetScript('OnKeyDown'), nil); eq(win.count.text, '2 stops left')
eq(roles[win.count], 'muted', 'route footer uses muted role')
eq(roles[win.message.title], 'body', 'route message uses body role')
eq(roles[win.blocks[1].npc], 'body', 'route NPC uses body role')
eq(roles[win.blocks[1].zone], 'muted', 'route zone uses muted role')
eq(roles[win.blocks[1].hint], 'caption', 'route hint uses caption role')
eq(win.blocks[1].hl.alpha, 0.8); eq(win.blocks[2].hl.shown, false)
eq(win.blocks[1].mark.text, '>'); eq(win.refresh.width, 72); eq(win.stop.width, 56)
win:Show(); win.frame.close:GetScript('OnClick')(win.frame.close); eq(win:IsShown(), false)
_G.IsControlKeyDown = function() return false end
win.blocks[2]:GetScript('OnClick')(win.blocks[2]); eq(calls.arrow, b)
_G.IsControlKeyDown = function() return true end
win.blocks[2]:GetScript('OnClick')(win.blocks[2]); eq(calls.skip, b)
win:Render(ns.RouteRows.View({}, { finished = true }), {})
eq(win.stop.shown, false); eq(win.refresh.shown, true); eq(win.count.shown, false); eq(win.message.title.text, 'Route complete.')
win:Render(ns.RouteRows.View({ a }, { paused = true }), {})
eq(win.banner.shown, true); eq(win.banner.text.text, 'Paused until you leave the instance')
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
local captionStyle = ns.UI.Style.Text(UIParent, 'caption')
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
win:Render(ns.RouteRows.View({ travel, a }, {}), { tomtom = true })
eq(block.steps[1].icon.file, 456); eq(block.steps[1].done.shown, false)
eq(block.quests[2].shown, true); eq(block.hint.shown, true)
env.Fire(win.blocks[2], 'OnEnter'); eq(win.blocks[2].hl.alpha, 0.4); eq(env.tooltip.shown, true)
eq(env.tooltip.lines[1].left, '1. NPC'); env.Fire(win.blocks[2], 'OnLeave')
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
local meta = { kind = 'pickup', keys = { 'repfinder' } }
ns.RouteState = { legs = {}, Meta = function() return meta end, SetMeta = function(keys, kind) meta = { keys = keys, kind = kind } end,
    Start = noop, SetStart = noop, Waypoints = noop, SetWaypoints = noop, Save = noop }
ns.RouteSources = { Intent = function() return 0 end, WaypointSteps = function() return {} end, FilterPickup = function() return true end }
ns.RouteShortestPath = { Attach = noop, Using = function() return false end }
ns.RouteView = { Attach = noop, Init = noop, Draw = noop }
ns.RouteWaypoints = { Attach = noop, Init = noop, Has = function() return false end, ArrowLeg = noop,
    FollowArrow = noop, Navigable = function() return false end }
ns.RoutePause = { Attach = noop, IsPaused = function() return false end, Clear = noop, Update = noop, PassEntrances = noop }
ns.RouteTravel = { Init = noop }
local actualCreate, plannerWin = ns.RouteWindow.Create, nil
ns.RouteWindow.Create = function(opts) plannerWin = actualCreate(opts); return plannerWin end
addon('Features/TurnInRoute/RoutePlanner.lua')
local planner = ns.RoutePlanner
planner.Init({ hbd = {} })
local plan = { start = {}, route = { { stop = { name = 'NPC', quests = { 'Q' }, questIds = { 1 } }, steps = {} } } }
planner.Start(plan, {})
planner.AttachRepFinder(parent)
env.Fire(plannerWin.frame.titleBar, 'OnDragStart')
local function planningCallback() planner.Start(plan, {}) end
planningCallback()
local dragPoint, dragRelative = plannerWin.frame:GetPoint(1)
eq(dragRelative, parent, 'planner completion during drag preserves the moving frame')
env.Fire(plannerWin.frame.titleBar, 'OnDragStop')
eq(settings.windowPoint[1], dragPoint, 'drag stop saves the actual dragged anchor')
planner.AttachRepFinder(parent)
parent:Hide(); plannerWin:Hide(); parent:Show()
ns.RouteSources.Get = function(key)
    if key == 'repfinder' then return { refresh = function() planner.Start(plan, { preservePlacement = true }) end } end
end
planner.RefreshRoute()
_, dragRelative = plannerWin.frame:GetPoint(1)
eq(dragRelative, parent, 'refresh reopens a hidden route with its attachment')
parent:Hide(); parent:Show()
_, dragRelative = plannerWin.frame:GetPoint(1)
eq(dragRelative, parent, 'refresh retains attachment across later reopenings')
env.combat = true
parent:Hide(); parent:Show()
planner.Start(plan, {})
env.combat = false; env.FireEvent('PLAYER_REGEN_ENABLED')
_, dragRelative = plannerWin.frame:GetPoint(1)
eq(dragRelative, UIParent, 'actual route replacement in combat cancels deferred attachment')
ns.RouteWindow.Create = actualCreate
_G.hooksecurefunc, _G.wipe = oldHook, oldWipe
_G.geterrorhandler = savedErrorHandler
