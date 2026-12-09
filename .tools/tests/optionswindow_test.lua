local NAMES = { "CreateFrame", "GameTooltip", "StaticPopupDialogs", "StaticPopup_Show", "UIParent", "LibStub", "C_Timer",
    "UISpecialFrames", "Settings", "SettingsPanel", "HideUIPanel", "InCombatLockdown", "geterrorhandler", "C_AddOns",
    "KLHOptionsWindow", "KLH", "EllesmereUI" }
local saved = {}
for _, k in ipairs(NAMES) do saved[k] = rawget(_G, k) end

local NOOP = function() end
local Methods = {}
local frames = {}
local function Obj(kind, parent)
    local o = { kind = kind, parent = parent, scripts = {}, points = {}, enabled = true, alpha = 1, text = "", shown = true }
    return setmetatable(o, { __index = function(_, k)
        if k == "iconName" then return nil end
        return Methods[k] or NOOP
    end })
end
function Methods:SetScript(name, fn) self.scripts[name] = fn end
function Methods:GetScript(name) return self.scripts[name] end
function Methods:HookScript(name, fn)
    local old = self.scripts[name]
    self.scripts[name] = old and function(...) old(...); fn(...) end or fn
end
function Methods:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Methods:ClearAllPoints() self.points = {} end
function Methods:SetWidth(w) self.width = w end
function Methods:GetWidth() return rawget(self, "width") or 0 end
function Methods:GetUnboundedStringWidth() return 0 end
function Methods:GetFrameLevel() return rawget(self, "level") or 0 end
function Methods:SetFrameLevel(level) self.level = level end
function Methods:SetHeight(h) self.height = h end
function Methods:GetHeight() return rawget(self, "height") or 0 end
function Methods:SetSize(w, h) self.width, self.height = w, h end
function Methods:SetText(s) self.text = s end
function Methods:GetText() return self.text end
function Methods:SetTextColor(r, g, b) self.color = { r, g, b } end
function Methods:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
function Methods:GetStringHeight() return self.text == "" and 0 or 12 * math.ceil(#self.text * 6 / math.max(self.width or 1, 1)) end
function Methods:SetAlpha(alpha) self.alpha = alpha end
function Methods:SetEnabled(on) self.enabled = on and true or false end
function Methods:IsEnabled() return self.enabled end
function Methods:SetChecked(on) self.checked = on end
function Methods:GetChecked() return self.checked end
function Methods:SetCheckedTexture() self.checkedTex = Obj("Texture", self) end
function Methods:GetCheckedTexture() return self.checkedTex end
function Methods:SetThumbTexture() self.thumb = Obj("Texture", self) end
function Methods:GetThumbTexture() return self.thumb end
function Methods:SetMinMaxValues(lo, hi) self.min, self.max = lo, hi end
function Methods:SetValue(v)
    self.value = v
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v, true) end
end
function Methods:GetValue() return self.value end
function Methods:Show() self.shown = true end
function Methods:Hide()
    local was = self.shown
    self.shown = false
    if self.focused then self:ClearFocus() end
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Methods:IsShown() return self.shown end
function Methods:SetShown(on) if on then self:Show() else self:Hide() end end
function Methods:SetFrameStrata(s) self.strata = s end
function Methods:SetVerticalScroll(v) self.scroll = v end
function Methods:GetVerticalScroll() return rawget(self, "scroll") or 0 end
function Methods:GetVerticalScrollRange() return 0 end
function Methods:SetScrollChild(child) self.child = child end
function Methods:GetScrollChild() return self.child end
function Methods:SetFocus() self.focused = true end
function Methods:HasFocus() return self.focused == true end
function Methods:ClearFocus()
    if not self.focused then return end
    self.focused = false
    if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
end
function Methods:CreateTexture() return Obj("Texture", self) end
function Methods:CreateFontString() return Obj("FontString", self) end
function Methods:GetFontString()
    if not rawget(self, "fontString") then self.fontString = self:CreateFontString() end
    return self.fontString
end

local function Fire(frame, script, ...)
    local fn = frame.scripts[script]
    if fn then return fn(frame, ...) end
end

local timers = {}
local function RunTimers()
    while #timers > 0 do
        local batch = timers
        timers = {}
        for _, fn in ipairs(batch) do fn() end
    end
end

local ran, err = pcall(function()
    _G.CreateFrame = function(kind, name, parent, template)
        local o = Obj(kind, parent)
        o.name, o.template = name, template
        frames[#frames + 1] = o
        if name then _G[name] = o end
        return o
    end
    _G.UIParent = Obj("Frame")
    _G.GameTooltip = setmetatable({}, { __index = function() return NOOP end })
    _G.StaticPopupDialogs = {}
    _G.StaticPopup_Show = NOOP
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    _G.UISpecialFrames = {}
    _G.InCombatLockdown = nil
    _G.geterrorhandler = function() return function(e) error(e, 0) end end
    _G.C_AddOns = { IsAddOnLoaded = function() return true end }
    local blizzPanel
    _G.Settings = {
        RegisterCanvasLayoutCategory = function(panel) blizzPanel = panel; return {} end,
        RegisterAddOnCategory = NOOP,
    }
    local fakeDB = { char = {}, global = {}, profile = { features = {} }, callbacks = {} }
    fakeDB.RegisterCallback = function(_, event, fn) fakeDB.callbacks[event] = fn end
    local profilesTable = { type = "group", name = "Profiles", args = {
        current = { type = "description", order = 1, name = function() return "Current: " .. (fakeDB.profileName or "Default") end },
    } }
    _G.LibStub = function(name)
        if name == "AceDB-3.0" then return { New = function() return fakeDB end } end
        if name == "AceDBOptions-3.0" then return { GetOptionsTable = function() return profilesTable end } end
    end

    local registerSkin
    _G.EllesmereUI = { RegisterSkin = function(_, callback) registerSkin = callback end }
    addon("Core/Core.lua")
    addon("Core/UI.lua")
    addon("Core/Skin.lua")
    addon("Core/UI/Palette.lua")
    addon("Core/UI/Button.lua")
    addon("Core/UI/Style.lua")
    addon("Core/UI/Menu.lua")
    addon("Core/UI/ScrollArea.lua")
    addon("Core/Widgets.lua")
    addon("Core/OptionsModel.lua")
    addon("Core/Options.lua")
    addon("Core/UI/WindowButton.lua")
    addon("Core/OptionsWindow.lua")

    local G = ns.OptionsGrid
    ok(type(G) == "function", "ns.OptionsGrid exists")
    local function Cells(spans)
        local out = {}
        for i, c in ipairs(G(spans, 3)) do out[i] = c.row .. ":" .. c.col .. ":" .. c.span end
        return table.concat(out, " ")
    end
    eq(Cells({ 1, 1, 1, 1 }), "1:1:1 1:2:1 1:3:1 2:1:1", "single cells fill three columns, then wrap")
    eq(Cells({ 1, 3, 1 }), "1:1:1 2:1:3 3:1:1", "a full row starts and ends its own row")
    eq(Cells({ 2, 2 }), "1:1:2 2:1:2", "a double that does not fit wraps")
    eq(Cells({ 1, 2, 1 }), "1:1:1 1:2:2 2:1:1", "a double fills the rest of a row")
    eq(Cells({ 3, 3 }), "1:1:3 2:1:3", "headers each take a row")
    eq(Cells({}), "", "no controls, no cells")

    local function S() return ns.GetSettings("WinA") end
    ns.FEATURE_CLIENTS.WinA, ns.FEATURE_CLIENTS.WinB = "all", "all"
    ns.RegisterFeature({
        key = "WinA", title = "Window A", help = "Help for A.", alwaysOn = true, tab = "helpers",
        defaults = { flag = false, size = 1, mode = "x" },
        enable = NOOP,
        options = function()
            return {
                flag = { type = "toggle", order = 1, name = function() return S().flag and "Flag on" or "Flag off" end,
                    get = function() return S().flag end, set = function(_, v) S().flag = v end },
                dep = { type = "toggle", order = 2, name = "Dependent", disabled = function() return not S().flag end,
                    get = function() return false end, set = NOOP },
                size = { type = "range", order = 3, name = "Size", min = 0, max = 10, step = 1,
                    get = function() return S().size end, set = function(_, v) S().size = v end },
                mode = { type = "select", order = 4, name = "Mode", values = { x = "X", y = "Y" },
                    get = function() return S().mode end, set = function(_, v) S().mode = v end },
                extra = { type = "toggle", order = 5, name = "Extra", hidden = function() return not S().flag end,
                    get = function() return false end, set = NOOP },
                newName = { type = "input", order = 6, name = "New name", get = false,
                    set = function(_, v) S().created = v end },
            }
        end,
    })
    ns.RegisterFeature({
        key = "WinB", title = "Window B", alwaysOn = true, tab = "qol", enable = NOOP,
        options = function() return { b = { type = "toggle", order = 1, name = "B", get = NOOP, set = NOOP } } end,
    })
    ns.RegisterOptions()

    local Win = ns.OptionsWindow
    local iconClose
    local resolveClose = true
    ns.UI.Textures = { Resolve = function(name) return resolveClose and name == "close" end,
        Apply = function() return false end, DrawSize = function(_, size) return size end }
    ns.UI.IconButton = function(parent, opts)
        iconClose = CreateFrame("Button", nil, parent)
        iconClose.iconName, iconClose.width, iconClose.height = opts.icon, opts.size, opts.size
        iconClose:SetScript("OnClick", opts.onClick)
        return iconClose
    end
    ns.UI.Palette.bg = { 0.13, 0.24, 0.35 }
    ns.UI.Palette.panel = { 0.21, 0.32, 0.43 }
    ns.UI.Palette.lineSoft = { 0.31, 0.42, 0.53 }
    local solids, realSolid = {}, ns.UI.Solid
    ns.UI.Solid = function(parent, layer, r, g, b, a)
        local tex = realSolid(parent, layer, r, g, b, a)
        solids[#solids + 1] = { parent = parent, layer = layer, tex = tex, r, g, b, a or 1 }
        return tex
    end
    local panelFills, realPanelFill = {}, ns.UI.PanelFill
    ns.UI.PanelFill = function(parent, layer, fallback)
        local tex = realPanelFill(parent, layer, fallback)
        panelFills[#panelFills + 1] = { parent = parent, layer = layer, tex = tex }
        return tex
    end
    local frameBorders, realBorder = {}, ns.UI.Border
    ns.UI.Border = function(parent, ...)
        local border = realBorder(parent, ...)
        local record = { parent = parent, shown = true }
        local hide = border.Hide
        border.Hide = function(...) record.shown = false; return hide(...) end
        frameBorders[#frameBorders + 1] = record
        return border
    end
    local scrolls, realScroll = {}, ns.UI.ScrollArea
    ns.UI.ScrollArea = function(parent, opts)
        local area = realScroll(parent, opts)
        scrolls[#scrolls + 1] = area
        return area
    end
    ns.OpenOptions()
    ns.UI.Solid = realSolid
    ns.UI.PanelFill = realPanelFill
    ns.UI.Border = realBorder
    ns.UI.ScrollArea = realScroll
    eq(#scrolls, 2, "settings sidebar and content use shared scroll areas")
    eq(Win.sidebarArea, scrolls[1], "settings owns its constructed sidebar scroll area")
    eq(Win.contentArea, scrolls[2], "settings owns its constructed content scroll area")
    for _, area in ipairs(scrolls) do
        ok(area.content and area.ScrollToTop and area.SetContentHeight, "settings scroll area provides shared behavior")
    end
    local frame = _G.KLHOptionsWindow
    local bg
    for _, s in ipairs(solids) do if s.parent == frame and s.layer == "BACKGROUND" then bg = s end end
    local P = ns.UI.Palette
    ok(bg and bg[1] == P.bg[1] and bg[2] == P.bg[2] and bg[3] == P.bg[3], "the settings window uses the palette background")
    local header
    for _, f in ipairs(frames) do
        if f.parent == frame and f.height == 30 and f.scripts.OnDragStart then header = f end
    end
    local headerBg, headerDivider, sidebarBg, headerFill
    for _, s in ipairs(solids) do
        if s.parent == header and s.layer == "BORDER" then headerDivider = s end
    end
    for _, s in ipairs(panelFills) do
        if s.parent == header and (s.layer or "BACKGROUND") == "BACKGROUND" then headerFill = s.tex; headerBg = s.tex.color end
        if s.parent == Win.sidebar and s.layer == "BACKGROUND" then sidebarBg = s.tex end
    end
    ok(headerDivider and headerBg, "settings header has panel and divider")
    for i = 1, 3 do
        eq(headerDivider[i], P.lineSoft[i], "settings header divider palette")
        eq(headerBg[i], P.panel[i], "settings header panel palette")
    end
    eq(bg[4], 1, "settings background alpha")
    eq(headerBg[4], 1, "settings header panel alpha")
    ok(sidebarBg and sidebarBg.color[1] == 0 and sidebarBg.color[4] == 0.25, "unskinned sidebar keeps its dark wash")
    local windowBorder
    for _, b in ipairs(frameBorders) do if b.parent == frame then windowBorder = b end end
    ok(windowBorder and windowBorder.shown, "unskinned settings window keeps its border")
    eq(headerDivider[4], 1, "settings header divider alpha")
    ok(iconClose and iconClose.iconName == "close" and iconClose.width == 24, "settings uses the shared close icon when available")
    ok(frame and frame.shown, "OpenOptions shows the window")
    if iconClose then
        Fire(iconClose, "OnClick")
        eq(frame.shown, false, "close hides settings")
        ns.OpenOptions()
    end
    eq(frame.width, 900, "window width"); eq(frame.height, 600, "window height")
    eq(frame.strata, "DIALOG", "window strata")
    local esc = false
    for _, name in ipairs(_G.UISpecialFrames) do if name == "KLHOptionsWindow" then esc = true end end
    ok(esc, "Esc closes the window through UISpecialFrames")

    local labels = {}
    for i, b in ipairs(Win.entries) do labels[i] = b.entry.label end
    eq(table.concat(labels, ","), "General,QoL,Window B,Helpers,Window A,Profiles", "sidebar lists tabs as headings with their features")
    eq(Win.pageId, "general", "first page is General")
    local function Entry(label)
        for _, b in ipairs(Win.entries) do if b.entry.label == label then return b end end
    end
    eq(Entry("Window A").label.color[1], P.text2[1], "inactive sidebar entries use muted palette text")
    eq(Entry("General").bg.color[1], P.raise[1], "selected sidebar entry uses raised palette background")
    local skinAccent, looksChanged = { 0.3, 0.4, 0.5 }, {}
    local skinPanel = { 0.2, 0.3, 0.4, 0.9 }
    registerSkin({ GetAccentColor = function() return skinAccent[1], skinAccent[2], skinAccent[3] end,
        GetPanelColor = function() return skinPanel[1], skinPanel[2], skinPanel[3], skinPanel[4] end,
        Shell = NOOP, OnLooksChanged = function(fn) looksChanged[#looksChanged + 1] = fn end })
    eq(windowBorder.shown, false, "the EUI shell replaces the settings window border")
    eq(bg.tex.shown, false, "and its background")
    for i, value in ipairs(skinPanel) do
        eq(sidebarBg.color[i], value, "skinned sidebar takes the EUI panel colour")
        eq(headerFill.color[i], value, "skinned header takes the EUI panel colour")
    end
    skinPanel = { 0.6, 0.5, 0.4, 0.7 }
    for _, fn in ipairs(looksChanged) do fn() end
    eq(sidebarBg.color[1], 0.6, "sidebar follows a panel colour change"); eq(sidebarBg.color[4], 0.7)
    for i, value in ipairs({ 0.3, 0.4, 0.5 }) do
        eq(Win.title.color[i], value, "late skin repaints page title accent")
        eq(Entry("Helpers").label.color[i], value, "late skin repaints heading accent")
    end
    skinAccent = { 0.8, 0.1, 0.6 }
    for _, fn in ipairs(looksChanged) do fn() end
    for i, value in ipairs({ 0.8, 0.1, 0.6 }) do
        eq(Win.title.color[i], value, "a looks change repaints page title accent")
        eq(Entry("Helpers").label.color[i], value, "a looks change repaints heading accent")
    end
    eq(Entry("Window A").label.color[1], P.text2[1], "a looks change keeps inactive entries muted")
    local reads, liveAccent = 0, ns.UI.Accent
    ns.UI.Accent = function() reads = reads + 1; return liveAccent() end
    local function ReadsPerChange()
        reads = 0
        for _, fn in ipairs(looksChanged) do fn() end
        return reads
    end
    local function Visit()
        Fire(Entry("Window A"), "OnClick"); Fire(Entry("Window B"), "OnClick"); Fire(Entry("General"), "OnClick")
    end
    Visit()
    local before = ReadsPerChange()
    for _ = 1, 3 do Visit() end
    eq(ReadsPerChange(), before, "once the widget pool is filled, re-rendering pages adds no looks listeners")
    ns.UI.Accent = liveAccent
    ok(Entry("Helpers").entry.heading, "a tab is a heading")
    Fire(Entry("Helpers"), "OnClick")
    eq(Win.pageId, "general", "a heading is not a page")

    Fire(Entry("Window A"), "OnClick")
    eq(Win.pageId, "helpers.WinA", "clicking an entry opens its page")
    eq(Win.title.text, "Window A", "page title")
    local function Placed(label)
        for _, p in ipairs(Win.placed) do if p.control.label == label then return p end end
    end
    ok(Placed("Help for A."), "help line renders")
    ok(Placed("Flag off") and Placed("Size") and Placed("Mode") and Placed("Dependent"), "controls render")
    eq(Placed("Extra"), nil, "hidden control left out")
    eq(Placed("Dependent").widget.enabled, false, "dependent starts disabled")
    local size, dep0, mode = Placed("Size"), Placed("Dependent"), Placed("Mode")
    eq(size.cell.row, dep0.cell.row, "single cells share a row")
    eq(size.cell.col, 3, "third column")
    eq(mode.cell.row, size.cell.row + 1, "a fourth cell wraps")
    eq(size.widget.frame.width, mode.widget.frame.width, "cells keep equal widths")
    eq(size.widget.frame.width, dep0.widget.frame.width, "checkbox and slider cells equal")
    ok(Placed("Help for A.").widget.frame.width > size.widget.frame.width * 2, "help line spans the row")
    local function Top(p) return -p.widget.frame.points[1][5] end
    eq(Top(dep0), Top(size), "cells in a row share their top edge")
    eq(dep0.widget:Height(), size.widget:Height(), "a checkbox is as tall as a slider")

    local renders = Win.renders
    local dep = Placed("Dependent")
    Fire(Placed("Flag off").widget.frame, "OnClick")
    eq(S().flag, true, "checkbox sets")
    eq(dep.widget.enabled, true, "dependent enabled in place right after the set")
    eq(Win.renders, renders, "no rebuild in the same frame")
    RunTimers()
    eq(Win.renders, renders + 1, "page rebuilt a frame later")
    ok(Placed("Flag on"), "rebuilt page picks up the new label")
    ok(Placed("Extra"), "rebuilt page shows a control no longer hidden")

    local slider = Placed("Size").widget
    renders = Win.renders
    Fire(slider.slider, "OnMouseDown")
    slider.slider:SetValue(5)
    eq(S().size, 5, "slider sets while dragging")
    slider.slider:SetValue(6)
    RunTimers()
    eq(S().size, 6)
    eq(Win.renders, renders, "no rebuild while the slider is held")
    eq(Placed("Size").widget, slider, "dragged slider stays the same widget")
    Fire(slider.slider, "OnMouseUp")
    RunTimers()
    eq(Win.renders, renders + 1, "rebuild once the drag ends")

    ns.CloseOptions()
    eq(frame.shown, false, "CloseOptions hides the window")
    ns.OpenOptions()
    eq(Win.pageId, "helpers.WinA", "reopening shows the last page")
    ns.OpenOptions("profiles")
    eq(Win.pageId, "profiles", "OpenOptions opens a given page")
    eq(Placed("Current: Default") ~= nil, true, "profiles page renders")
    ns.OpenOptions("helpers.WinA")

    eq(Placed("Flag on").widget.box:GetChecked(), true)
    fakeDB.profile = { features = { WinA = { flag = false } } }
    fakeDB.callbacks.OnProfileChanged()
    eq(Placed("Flag on").widget.box:GetChecked(), false, "profile swap refreshes values in place")
    RunTimers()
    ok(Placed("Flag off") and not Placed("Extra"), "profile swap re-renders the page")

    local input = Placed("New name")
    eq(input.widget.box.text, "", "an input whose get is false shows an empty box")
    input.widget.box:SetFocus()
    input.widget.box:SetText("Typing")
    ns.NotifyOptionsChanged()
    eq(input.widget.box.text, "Typing", "a refresh keeps the text of a focused box")
    eq(S().created, nil)
    renders = Win.renders
    RunTimers()
    eq(Win.renders, renders, "no rebuild while an input has focus")
    input.widget.box:ClearFocus()
    RunTimers()
    eq(Win.renders, renders + 1, "rebuild once the input loses focus")

    local modeButton = Placed("Mode").widget.button
    Fire(modeButton, "OnClick")
    local menu
    for _, f in ipairs(frames) do if f.strata == "FULLSCREEN_DIALOG" then menu = f end end
    ok(menu and menu.shown, "dropdown menu opens")
    Fire(modeButton, "OnClick")
    eq(menu.shown, false, "a second click on the dropdown closes its menu")
    Fire(modeButton, "OnClick")
    ok(menu.shown, "a third click opens it again")
    renders = Win.renders
    ns.NotifyOptionsChanged()
    RunTimers()
    eq(Win.renders, renders, "no rebuild while a menu is open")
    ok(menu.shown, "the open menu survives a deferred change")
    Fire(menu, "OnKeyDown", "ESCAPE")
    eq(menu.shown, false, "escape closes the menu first")
    ok(frame.shown, "and not the window")
    RunTimers()
    eq(Win.renders, renders + 1, "rebuild once the menu closes")

    Fire(Placed("Mode").widget.button, "OnClick")
    ok(menu.shown)
    Fire(Win.scroll, "OnMouseWheel", -1)
    eq(menu.shown, false, "scrolling the page closes the menu")
    Fire(Placed("Mode").widget.button, "OnClick")
    ns.NotifyOptionsChanged()
    renders = Win.renders
    Fire(Win.sidebarScroll, "OnMouseWheel", -1)
    eq(menu.shown, false, "scrolling the sidebar closes the menu")
    eq(Win.renders, renders, "menu dismissal defers the pending rebuild until the wheel completes")
    RunTimers()
    eq(Win.renders, renders + 1, "wheel dismissal resumes the pending rebuild")
    Fire(Placed("Mode").widget.button, "OnClick")
    ok(menu.shown)

    renders = Win.renders
    ns.CloseOptions()
    eq(menu.shown, false, "hiding the window closes the open menu")
    input.widget.box:SetFocus()
    input.widget.box:SetText("Typing")
    input.widget.box:ClearFocus()
    eq(S().created, nil, "hiding the window does not commit a typed input")
    ns.NotifyOptionsChanged()
    RunTimers()
    eq(Win.renders, renders, "a closed window does not render")

    local entryButton
    for _, f in ipairs(frames) do
        if f.template == "UIPanelButtonTemplate" and f.parent == blizzPanel then entryButton = f end
    end
    ok(entryButton, "Blizzard AddOns entry has a button")
    local panelShown = true
    _G.SettingsPanel = { IsShown = function() return panelShown end, Close = function() panelShown = false end }
    Fire(entryButton, "OnClick")
    eq(panelShown, false, "Blizzard settings close first")
    eq(frame.shown, false, "window opens a frame later")
    RunTimers()
    ok(frame.shown, "Blizzard entry opens the window")

    for i = 1, 40 do
        local key = "Many" .. i
        ns.FEATURE_CLIENTS[key] = "all"
        ns.RegisterFeature({ key = key, title = key, alwaysOn = true, enable = NOOP })
    end
    ns.OpenOptions()
    ok(Win.sidebarArea and Win.contentArea, "both panes use shared scroll areas")
    eq(Win.sidebarArea.thumb.alpha, 0, "sidebar thumb cannot overlap entries or the separator")
    local content = Win.sidebarContent
    eq(Win.entries[#Win.entries].parent, content, "entries live in the sidebar scroll child")
    ok(content.height > 600, "the sidebar content grows past the window")
    eq(Win.sidebarScroll.child, content)
    Win.sidebarArea.height = 570
    Fire(Win.sidebarScroll, "OnMouseWheel", -1)
    ok(Win.sidebarScroll.scroll > 0, "the wheel scrolls the sidebar")
    Fire(Win.sidebarScroll, "OnMouseWheel", -1000)
    eq(Win.sidebarScroll.scroll, content.height - 570, "scrolling stops at the last entry")

    local short = false
    local many = {}
    for i = 1, 60 do
        many["t" .. i] = { type = "toggle", order = i, name = "T" .. i, get = NOOP, set = NOOP,
            hidden = function() return short and i > 3 end }
    end
    ns.FEATURE_CLIENTS.WinC = "all"
    ns.RegisterFeature({ key = "WinC", title = "Window C", alwaysOn = true, enable = NOOP,
        options = function() return many end })
    ns.OpenOptions("helpers.WinC")
    eq(Win.pageId, "helpers.WinC")
    ok(Win.content.height > 700, "a long page")
    local lastCol = 0
    for _, p in ipairs(Win.placed) do
        local cell = p.widget.frame
        local x = cell.points[1][4]
        lastCol = math.max(lastCol, p.cell.col)
        ok(x >= 1, "a settings cell starts inside the content clip")
        ok(x + cell.width <= Win.content.width - 1, "a settings cell ends inside the content clip")
    end
    eq(lastCol, 3, "the clip check covers the last column")
    eq(Win.contentArea.points[1][4] + Win.placed[1].widget.frame.points[1][4], 206,
        "the first column keeps its screen position")
    Win.contentArea.height = 500
    Win.contentArea:SetScroll(150)
    local sidebarOffset = Win.sidebarArea:GetScroll()
    Fire(Win.scroll, "OnMouseWheel", -1)
    eq(Win.contentArea:GetScroll(), 190, "page wheel moves only the content")
    eq(Win.sidebarArea:GetScroll(), sidebarOffset, "page wheel preserves sidebar offset")
    ns.NotifyOptionsChanged()
    RunTimers()
    eq(Win.contentArea:GetScroll(), 190, "rebuild preserves content offset")
    eq(Win.sidebarArea:GetScroll(), sidebarOffset, "rebuild preserves sidebar offset")
    Fire(Win.sidebarScroll, "OnMouseWheel", 1)
    eq(Win.contentArea:GetScroll(), 190, "sidebar wheel preserves content offset")
    sidebarOffset = Win.sidebarArea:GetScroll()
    Fire(Entry("Window A"), "OnClick")
    eq(Win.pageId, "helpers.WinA", "sidebar click changes page while scrolled")
    eq(Win.contentArea:GetScroll(), 0, "switching pages resets the content offset")
    eq(Win.sidebarArea:GetScroll(), sidebarOffset, "switching pages preserves the sidebar offset")
    _G.InCombatLockdown = function() return true end
    ns.OpenOptions("helpers.WinC")
    eq(Win.pageId, "helpers.WinC", "options remain accessible in combat")
    Win.contentArea:SetScroll(150)
    _G.InCombatLockdown = nil
    short = true
    ns.NotifyOptionsChanged()
    RunTimers()
    ok(Win.content.height < 200, "the page got shorter")
    eq(Win.scroll.scroll, 0, "the scroll clamps to the shorter page")
    local optionsRoot = ns.OptionsRoot
    ns.OptionsRoot = function()
        local root = optionsRoot()
        root.args.helpers = nil
        return root
    end
    ns.NotifyOptionsChanged()
    RunTimers()
    eq(Win.sidebarArea:GetScroll(), 0, "sidebar offset clamps when entries shrink")
    ns.OptionsRoot = optionsRoot

    resolveClose = false
    addon("Core/OptionsWindow.lua")
    ns.OpenOptions()
    local fallbackFrame, fallback = _G.KLHOptionsWindow
    for _, candidate in ipairs(frames) do
        if candidate.template == "UIPanelCloseButtonNoScripts" and candidate.parent.parent == fallbackFrame then fallback = candidate end
    end
    ok(fallback, "native close is used without a close texture")
    if fallback then
        eq(fallback.width, 24, "native close width matches shared window")
        eq(fallback.points[1][4], -8, "native close is inset from the right edge")
        Fire(fallback, "OnClick")
        eq(fallbackFrame.shown, false, "native close hides settings")
    end
end)

for _, k in ipairs(NAMES) do _G[k] = saved[k] end
ok(ran, tostring(err))
