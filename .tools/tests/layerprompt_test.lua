local names = { "CreateFrame", "UIParent", "GetBuildInfo", "C_AddOns", "geterrorhandler", "LibStub", "KLH",
    "ShardTransferImminentFrame", "ShardTransferImminentMinimizeButton", "IsShiftKeyDown" }
local saved = {}
for _, k in ipairs(names) do saved[k] = rawget(_G, k) end

local frames = {}
local function NewObject()
    local o = { events = {}, scripts = {}, hooks = {}, shown = true, points = {} }
    return setmetatable(o, { __index = function(_, k)
        local fn = ({
            RegisterEvent = function(self, e) self.events[e] = true end,
            UnregisterEvent = function(self, e) self.events[e] = nil end,
            SetScript = function(self, name, f) self.scripts[name] = f end,
            HookScript = function(self, name, f) self.hooks[name] = f end,
            Show = function(self) self.shown = true end,
            Hide = function(self) self.shown = false end,
            SetShown = function(self, v) self.shown = v and true or false end,
            IsShown = function(self) return self.shown end,
            ClearAllPoints = function(self) self.points = {} end,
            SetPoint = function(self, p, rel, rp, x, y) self.points[#self.points + 1] = { p, rel, rp, x, y } end,
            GetPoint = function(self) local p = self.points[1]; if p then return p[1], p[2], p[3], p[4], p[5] end end,
            SetFrameStrata = function(self, s) self.strata = s end,
            StopMovingOrSizing = function(self) self.points = { { "CENTER", _G.UIParent, "CENTER", 40, 60 } } end,
            CreateTexture = function() return NewObject() end,
        })[k]
        return fn or function() end
    end })
end
_G.UIParent = NewObject()
_G.CreateFrame = function()
    local f = NewObject()
    frames[#frames + 1] = f
    return f
end
_G.GetBuildInfo = function() return "1.60.1", "71037", "", 16001 end
_G.C_AddOns = { IsAddOnLoaded = function() return false end }
_G.geterrorhandler = function() return function(e) error(e, 0) end end
local fakeDB = { char = {}, profile = { features = {} } }
_G.LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return fakeDB end } end end
_G.ShardTransferImminentFrame = nil

local good, problem = pcall(function()
    addon("Core/Core.lua")
    local accent, borders, looksFns, replaced, panels = { 0, 1, 0 }, {}, {}, {}, {}
    local fills = {}
    ns.UI = {
        Accent = function() return accent[1], accent[2], accent[3] end,
        Font = function() return NewObject() end,
        Solid = function() local t = NewObject(); fills[#fills + 1] = t; return t end,
        SkinReplaces = function(frame, ...) replaced[frame] = { ... } end,
        SkinPanel = function(frame) panels[#panels + 1] = frame end,
        Border = function(_, r, g, b)
            local border = { color = { r, g, b } }
            function border.SetColor(self, cr, cg, cb) self.color = { cr, cg, cb } end
            borders[#borders + 1] = border
            return border
        end,
        OnLooksChanged = function(fn) looksFns[#looksFns + 1] = fn end,
        Defer = function(_, fn) fn() end,
    }
    addon("Features/LayerPrompt/LayerPrompt.lua")
    local spec = ns.features.LayerPrompt
    ok(spec ~= nil, "registers on Forever")
    eq(spec.tab, "qol"); eq(spec.section, "Interface"); ok(spec.alwaysOn, "always on")

    local loader = frames[1]
    loader.scripts.OnEvent(loader, "PLAYER_LOGIN")
    local watcher = frames[#frames]
    ok(watcher.events.ADDON_LOADED, "waits for the toast addon when its frame is missing")

    local toast, minimize = NewObject(), NewObject()
    toast.shown, minimize.shown = false, false
    _G.ShardTransferImminentFrame, _G.ShardTransferImminentMinimizeButton = toast, minimize
    watcher.scripts.OnEvent(watcher, "ADDON_LOADED", "SomeOtherAddon")
    eq(toast.hooks.OnShow, nil, "ignores other addons")
    watcher.scripts.OnEvent(watcher, "ADDON_LOADED", "Blizzard_SocialToast")
    ok(toast.hooks.OnShow ~= nil, "hooks the toast once its addon loads")
    eq(watcher.events.ADDON_LOADED, nil, "stops watching")

    local holder = toast.points[1][2]
    eq(#toast.points, 1); eq(toast.points[1][1], "TOP"); ok(holder ~= _G.UIParent, "anchored to its holder")
    eq(toast.strata, "DIALOG"); eq(minimize.strata, "DIALOG")
    eq(holder.points[1][1], "TOP"); eq(holder.points[1][5], -320, "default top centre, below the StaticPopup")
    eq(holder.shown, false, "holder hidden while locked")
    eq(#borders, 1, "the holder draws one accent border"); eq(borders[1].color[2], 1)
    eq(panels[1], holder, "the holder takes the EUI panel skin")
    local parts = replaced[holder] or {}
    eq(parts[1], fills[1], "the EUI panel replaces the holder fill"); eq(parts[2], borders[1], "and its border")
    accent = { 0.4, 0.3, 0.2 }
    for _, fn in ipairs(looksFns) do fn() end
    eq(borders[1].color[1], 0.4, "a looks change repaints the holder border"); eq(borders[1].color[2], 0.3)

    toast.points = { { "BOTTOMLEFT", "ChatAlertFrame", "TOPLEFT", 30, 55 } }
    toast.hooks.OnShow(toast)
    eq(toast.points[1][2], holder, "re-anchors every time it shows")

    local args = spec.options(ns.GetSettings("LayerPrompt"))
    eq(args.move.name(), "Move prompt")
    args.move.func()
    eq(holder.shown, true, "unlock shows the drag box")
    eq(args.move.name(), "Lock position")
    holder.scripts.OnDragStop(holder)
    local pos = ns.GetSettings("LayerPrompt").pos
    eq(pos.point, "CENTER"); eq(pos.x, 40); eq(pos.y, 60)
    args.move.func()
    eq(holder.shown, false, "lock hides it")
    eq(holder.points[1][1], "CENTER"); eq(holder.points[1][5], 60, "keeps the dragged spot")

    args.move.func()
    holder.scripts.OnMouseUp(holder, "LeftButton")
    eq(holder.shown, true, "left click keeps it unlocked")
    holder.scripts.OnMouseUp(holder, "RightButton")
    eq(holder.shown, false, "right-click locks")
    args.move.func()
    spec.onReset()
    eq(holder.shown, false, "a profile swap locks it")
    eq(args.move.name(), "Move prompt")

    args.reset.func()
    eq(ns.GetSettings("LayerPrompt").pos, nil)
    eq(holder.points[1][5], -320, "reset returns to top centre")

    local shift = false
    _G.IsShiftKeyDown = function() return shift end
    toast.GetScript = function(self, name) return self.scripts[name] end
    toast.StartMoving = function(self) self.moving = true end
    local fresh = NewObject()
    fresh.shown = false
    fresh.GetCenter = function() return 500, 300 end
    fresh.GetTop = function() return 320 end
    fresh.GetEffectiveScale = function() return 2 end
    _G.UIParent.GetEffectiveScale = function() return 1 end
    fresh.StartMoving = toast.StartMoving
    _G.ShardTransferImminentFrame = fresh
    local register2, spec2 = ns.RegisterFeature, nil
    ns.RegisterFeature = function(s) spec2 = s end
    addon("Features/LayerPrompt/LayerPrompt.lua")
    ns.RegisterFeature = register2
    spec2.enable()
    local lp = ns.LayerPrompt
    local box = fresh.points[1][2]
    local opts = spec2.options(ns.GetSettings("LayerPrompt"))
    ok(fresh.hooks.OnDragStart and fresh.hooks.OnDragStop and fresh.hooks.OnHide, "hooks the real prompt")

    fresh.hooks.OnDragStart(fresh)
    eq(rawget(fresh, "moving"), nil, "plain drag does not move the prompt")
    shift = true
    fresh.hooks.OnDragStart(fresh)
    eq(fresh.moving, true, "shift-drag moves the prompt")
    fresh.hooks.OnDragStop(fresh)
    local moved = ns.GetSettings("LayerPrompt").pos
    eq(moved.point, "TOP"); eq(moved.relPoint, "BOTTOMLEFT")
    eq(moved.x, 1000, "top centre in UIParent units, scale applied"); eq(moved.y, 640)
    eq(box.points[1][1], "TOP", "holder follows the saved spot")
    eq(box.points[1][3], "BOTTOMLEFT"); eq(box.points[1][4], 1000); eq(box.points[1][5], 640)
    ns.GetSettings("LayerPrompt").pos = nil
    shift = false
    fresh.hooks.OnDragStop(fresh)
    eq(ns.GetSettings("LayerPrompt").pos, nil, "a drag stop without a shift-drag saves nothing")
    eq(rawget(fresh.scripts, "OnClick"), nil, "Blizzard's OnClick is left alone")

    ns.GetSettings("LayerPrompt").pos = nil
    opts.move.func()
    eq(box.shown, true, "placeholder shows while the prompt is hidden")
    eq(opts.move.disabled(), false)
    fresh.shown = true
    fresh.hooks.OnShow(fresh)
    eq(box.shown, false, "placeholder hides while the real prompt shows")
    eq(opts.move.disabled(), true, "move option disabled while the prompt shows")
    ok(opts.move.desc:find("Shift", 1, true), "desc hints at shift-drag")
    fresh.shown = false
    fresh.hooks.OnHide(fresh)
    eq(box.shown, true, "placeholder returns when the prompt hides")
    eq(opts.move.disabled(), false)
    lp.SetUnlocked(false)
    fresh.shown = true
    lp.SetUnlocked(true)
    eq(box.shown, false, "unlocking while the prompt shows keeps the placeholder hidden")
    fresh.shown = false
    fresh.hooks.OnHide(fresh)
    eq(box.shown, true)
    lp.SetUnlocked(false)
    _G.ShardTransferImminentFrame = toast

    local early, hooks = NewObject(), 0
    early.HookScript = function(self, name, f)
        if name == "OnShow" then hooks = hooks + 1 end
        self.hooks[name] = f
    end
    _G.ShardTransferImminentFrame = early
    local register, again = ns.RegisterFeature, nil
    ns.RegisterFeature = function(s) again = s end
    addon("Features/LayerPrompt/LayerPrompt.lua")
    ns.RegisterFeature = register
    local created = #frames
    again.enable()
    eq(hooks, 1, "a toast frame present at login is hooked right away, once")
    eq(#frames, created + 1, "no addon watcher, only the holder")
    local earlyHolder = early.points[1] and early.points[1][2]
    ok(earlyHolder ~= nil and earlyHolder ~= _G.UIParent, "anchored to the holder at once")
    eq(early.points[1][1], "TOP"); eq(early.strata, "DIALOG")
    eq(earlyHolder.points[1][5], -320)
    again.enable()
    eq(hooks, 1, "enabling again does not hook twice")
end)

for _, k in ipairs(names) do _G[k] = saved[k] end
if not good then error(problem, 0) end
