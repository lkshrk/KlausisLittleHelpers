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
        if k == "iconName" or k == "ring" then return nil end
        return Methods[k] or NOOP
    end })
end
function Methods:EnableMouseWheel(on) self.mouseWheel = on and true or false end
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
function Methods:GetUnboundedStringWidth() return 5 * #tostring(rawget(self, "text") or "") end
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
function Methods:IsVisible()
    local f = self
    while f do
        if not rawget(f, "shown") then return false end
        f = rawget(f, "parent")
    end
    return true
end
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
    for _, f in ipairs({ "UI/Textures", "UI/IconButton", "UI/Confirm", "Widgets", "Widgets/Checkbox", "Widgets/Dropdown", "Widgets/Slider", "Widgets/Action", "Widgets/Input" }) do addon("Core/" .. f .. ".lua") end
    addon("Core/OptionsModel.lua")
    addon("Core/Options.lua")
    addon("Core/UI/WindowButton.lua")
    addon("Core/OptionsSidebar.lua")
    addon("Core/OptionsWindow.lua")

    ok(type(ns.OptionsGrid) == "function", "ns.OptionsGrid exists")
    local L = ns.UI.Layout

    local function S() return ns.GetSettings("WinA") end
    ns.FEATURE_CLIENTS.WinA, ns.FEATURE_CLIENTS.WinB = "all", "all"
    ns.RegisterFeature({
        key = "WinA", title = "Window A", description = "A useful feature.", help = "Help for A.", alwaysOn = true,
        defaults = { flag = false, size = 1, mode = "x" },
        enable = NOOP,
        options = function()
            return {
                action = { type = "execute", order = 20, name = "Feature action", func = NOOP },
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
                note = { type = "input", order = 7, name = "Note", get = function() return S().note end,
                    set = function(_, v) S().note = v end },
            }
        end,
    })
    ns.RegisterFeature({
        key = "WinB", title = "Window B", alwaysOn = true, enable = NOOP,
        options = function() return { b = { type = "toggle", order = 1, name = "B", get = NOOP, set = NOOP } } end,
    })
    local reveal = false
    ns.FEATURE_CLIENTS.InfoOnly, ns.FEATURE_CLIENTS.HiddenOnly = "all", "all"
    ns.RegisterFeature({ key = "InfoOnly", title = "Info only", alwaysOn = true, enable = NOOP,
        options = function() return { action = { type = "execute", name = "Action", func = NOOP } } end })
    ns.RegisterFeature({ key = "HiddenOnly", title = "Hidden only", alwaysOn = true, enable = NOOP,
        options = function() return { flag = { type = "toggle", name = "Flag", get = NOOP, set = NOOP,
            hidden = function() return not reveal end } } end })
    ns.RegisterOptions()

    local Win = ns.OptionsWindow
    local host = CreateFrame("Frame", nil, UIParent)
    local frame = Win.Build(host, 800, 470)
    ns.Hub = {
        Open = function(id, target)
            eq(id, "settings", "options opens settings in the hub")
            frame:Show()
            Win.Show(frame, target)
        end,
        RestorePosition = NOOP, AddFeature = NOOP, Refresh = NOOP,
        Current = function() return "settings" end,
        Toggle = function() frame:Hide() end,
    }
    ns.OpenOptions()
    eq(frame.parent, host, "settings page is embedded in the hub")
    eq(frame.width, 800, "settings page width")
    eq(frame.height, 470, "settings page height")
    ok(Win.sidebarArea and Win.contentArea, "settings uses two scroll areas")
    local labels = {}
    for i, b in ipairs(Win.entries) do labels[i] = b.entry.label end
    eq(table.concat(labels, ","), "General,Window A,Window B,Info only,Hidden only,Profiles,About", "one flat sidebar list: General, every feature page, Profiles, About")
    eq(Win.pageId, "general", "General is the first page")
    eq(Win.title.text, "General")
    eq(Win.contentArea:GetScroll(), 0, "General opens at the top"); eq(Win.scroll.scroll or 0, 0, "the scroll frame is at 0")
    eq(Win.title.points[1][3], "TOPLEFT"); eq(Win.title.points[1][5], 0, "the title sits at the top of the content")
    eq(Win.entries[2].entry.description, "A useful feature.", "an entry carries its description")
    local function Entry(label)
        for _, b in ipairs(Win.entries) do if b.entry.label == label then return b end end
    end
    ok(Entry("Info only"), "execute-only configuration page is included")
    ok(Entry("Hidden only"), "a page whose settings are all hidden still has its tab")
    ns.OpenOptions("InfoOnly")
    eq(Win.pageId, "InfoOnly", "configuration action deep link works")
    ns.OpenOptions("HiddenOnly")
    eq(Win.pageId, "HiddenOnly"); eq(#Win.placed, 0, "its hidden control is not drawn")
    reveal = true
    ns.NotifyOptionsChanged(); RunTimers()
    eq(#Win.placed, 1, "refresh draws a newly visible setting")
    reveal = false
    ns.NotifyOptionsChanged(); RunTimers()
    eq(#Win.placed, 0, "refresh removes a newly hidden setting")
    ns.OpenOptions("WinB")
    eq(Entry("Window A").label.color[1], 0.5, "idle sidebar entries are grey"); eq(Entry("Window B").label.color[1], 1, "the current one is white")
    eq(Entry("Window A").label.alpha, 1, "a page that is not gated keeps its full alpha")
    ok(Entry("Window B").bar.shown ~= false and not Entry("Window A").bar.shown, "only the current page shows the accent bar")
    eq(Entry("Window B").bar.width, 2, "the bar is 2 px wide")
    eq(Entry("Window B").height, ns.UI.Layout.HEADER_H, "sidebar lines are HEADER_H high")
    eq(Entry("Window B").points[1][5], -(2 * ns.UI.Layout.HEADER_H + 9), "lines stack with no gap after the divider's 9 px under General")
    eq(#Win.dividers, 2, "two sidebar dividers")
    eq(Win.dividers[1].height, 1); eq(Win.dividers[1].points[1][5], -(ns.UI.Layout.HEADER_H + 4), "the first sits under General")
    eq(Win.dividers[2].points[1][5], Entry("Profiles").points[1][5] + 5, "the second sits above Profiles")
    eq(Entry("About").points[1][5], Entry("Profiles").points[1][5] - ns.UI.Layout.HEADER_H, "About follows Profiles with no rule")
    eq(Entry("Window B").width, 154, "a line spans the sidebar")
    local skinAccent, looksChanged = { 0.3, 0.4, 0.5 }, {}
    local skinPanel = { 0.2, 0.3, 0.4, 0.9 }
    registerSkin({ GetAccentColor = function() return skinAccent[1], skinAccent[2], skinAccent[3] end,
        GetPanelColor = function() return skinPanel[1], skinPanel[2], skinPanel[3], skinPanel[4] end,
        Shell = NOOP, OnLooksChanged = function(fn) looksChanged[#looksChanged + 1] = fn end })
    for i, value in ipairs({ 0.3, 0.4, 0.5 }) do
        eq(Entry("Window B").bar.color[i], value, "late skin repaints tab accent")
    end
    skinAccent = { 0.8, 0.1, 0.6 }
    for _, fn in ipairs(looksChanged) do fn() end
    for i, value in ipairs({ 0.8, 0.1, 0.6 }) do
        eq(Entry("Window B").bar.color[i], value, "a looks change repaints tab accent")
    end
    eq(Entry("Window A").label.color[1], 0.5, "a looks change keeps idle entries grey")
    eq(Win.title.color[1], 1); eq(Win.title.color[2], 0.82, "the page title is a gold heading, not the accent")
    local reads, liveAccent = 0, ns.UI.Accent
    ns.UI.Accent = function() reads = reads + 1; return liveAccent() end
    local function ReadsPerChange()
        reads = 0
        for _, fn in ipairs(looksChanged) do fn() end
        return reads
    end
    local function Visit()
        Fire(Entry("Window A"), "OnClick"); Fire(Entry("Window B"), "OnClick"); Fire(Entry("Profiles"), "OnClick")
    end
    Visit()
    local before = ReadsPerChange()
    for _ = 1, 3 do Visit() end
    eq(ReadsPerChange(), before, "once the widget pool is filled, re-rendering pages adds no looks listeners")
    ns.UI.Accent = liveAccent
    eq(Entry("Helpers"), nil, "no category level"); eq(Entry("QoL"), nil, "no QoL page without a QoL feature")
    eq(Entry("Window A").points[1][4], 0, "every line starts at the sidebar's left edge")
    eq(Entry("Window A").points[1][5], -(ns.UI.Layout.HEADER_H + 9), "the second line sits under the first and its divider")
    eq(Win.sidebar.width, 160)
    eq(Win.divider.width, 1, "a 1 px rule separates sidebar and page")
    eq(Win.contentArea.points[1][4], 176, "the page starts one pad right of the sidebar")

    Fire(Entry("Window A"), "OnClick")
    eq(Win.pageId, "WinA", "clicking an entry opens its page")
    eq(Win.title.text, "Window A", "page title")
    ns.OpenOptions()
    eq(Win.pageId, "WinA", "opening with no page shows the last page viewed")
    ns.OpenOptions("general")
    eq(Win.pageId, "general", "the General deep link opens General")
    ns.OpenOptions("nope.page")
    eq(Win.pageId, "general", "an unknown page falls back to the first")
    Fire(Entry("Window A"), "OnClick")
    local function Placed(label)
        for _, p in ipairs(Win.placed) do if p.control.label == label then return p end end
    end
    ok(Placed("Feature action"), "configuration actions belong in settings")
    ok(Placed("Help for A."), "help line renders")
    ok(Placed("Flag off") and Placed("Size") and Placed("Mode") and Placed("Dependent"), "controls render")
    eq(Placed("Extra"), nil, "hidden control left out")
    eq(Placed("Dependent").widget.enabled, false, "dependent starts disabled")
    local size, dep0, mode, flag0 = Placed("Size"), Placed("Dependent"), Placed("Mode"), Placed("Flag off")
    eq(flag0.cell.row, dep0.cell.row, "two checkboxes share a row"); eq(dep0.cell.col, 2)
    eq(size.cell.row, dep0.cell.row + 1, "a slider after checkboxes starts a new row")
    eq(mode.cell.row, size.cell.row + 1, "a dropdown takes a row of its own")
    local K = ns.Widgets.Kit
    local function RowGap(prev, kind) return ns.OptionsModel.RowGap(prev, kind or "control") end
    local PITCH = K.ROW_H + L.ROW_GAP
    local function Top(p) return -p.widget.frame.points[1][5] end
    local function X(p) return p.widget.frame.points[1][4] - 2 end
    local help, input0, action = Placed("Help for A."), Placed("New name"), Placed("Feature action")
    eq(Top(help), Win.PAGE_TITLE_H, "the first row follows the page title with no gap")
    eq(X(help), L.LABEL_X, "help text starts at LABEL_X")
    eq(Top(flag0), Top(help) + help.widget:Height() + RowGap("text", "control"), "text to the first row")
    eq(Top(size), Top(dep0) + PITCH, "rows keep one pitch"); eq(Top(mode), Top(size) + PITCH); eq(Top(input0), Top(mode) + PITCH)
    eq(Top(Placed("Note")), Top(input0) + PITCH)
    eq(Top(action), Top(Placed("Note")) + PITCH, "the button strip follows on the same pitch")
    eq(Win.content.height, Top(action) + K.ROW_H + L.BOTTOM, "the last row ends above the content bottom")
    eq(action.widget.button.width, action.widget.frame.width, "an action fills its cell")

    local Checks = assert(loadfile(".tools/tests/options_layout_checks.lua"))()
    local function LayoutProblems() return Checks.Problems(Win, ns) end
    eq(table.concat(LayoutProblems(), "; "), "", "Window A lines up")
    local seeded = size.widget.frame.points[1]
    seeded[4] = seeded[4] + 10
    ok(table.concat(LayoutProblems(), "; "):find("row-x: size", 1, true), "seeded: a slider moved 10 px is reported")
    seeded[4] = seeded[4] - 10
    local boxPoint = dep0.widget.frame.points[1]
    boxPoint[4] = boxPoint[4] + 10
    ok(table.concat(LayoutProblems(), "; "):find("cell-x: dep", 1, true), "seeded: a checkbox moved 10 px is reported")
    boxPoint[4] = boxPoint[4] - 10

    local renders = Win.renders
    local dep = Placed("Dependent")
    Fire(Placed("Flag off").widget.hit, "OnClick")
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
    eq(Win.pageId, "WinA", "reopening shows the last page")
    ns.OpenOptions("profiles")
    eq(Win.pageId, "profiles", "OpenOptions opens a given page")
    eq(Placed("Current: Default") ~= nil, true, "profiles page renders")
    ns.OpenOptions("WinA")

    eq(Placed("Flag on").widget.checked, true)
    fakeDB.profile = { features = { WinA = { flag = false } } }
    fakeDB.callbacks.OnProfileChanged()
    eq(Placed("Flag on").widget.checked, false, "profile swap refreshes values in place")
    RunTimers()
    ok(Placed("Flag off") and not Placed("Extra"), "profile swap re-renders the page")
    fakeDB.profile = { features = { WinA = { flag = false, size = 7, mode = "y" } } }
    fakeDB.callbacks.OnProfileChanged()
    RunTimers()
    eq(Placed("Size").widget.slider.value, 7, "a profile swap redraws the slider with the new value")
    eq(Placed("Mode").widget.text.text, "Y", "and the dropdown")
    eq(Placed("Flag off").widget.checked, false, "and the checkbox")
    eq(Placed("Note").widget.box.text, "", "an input with no value in the profile is empty")
    fakeDB.profile = { features = { WinA = { flag = true, size = 3, mode = "x", note = "Reset note" } } }
    ok(fakeDB.callbacks.OnProfileReset ~= nil, "the window hears profile resets")
    fakeDB.callbacks.OnProfileReset()
    RunTimers()
    eq(Placed("Size").widget.slider.value, 3, "a profile reset redraws the slider")
    eq(Placed("Mode").widget.text.text, "X", "the dropdown")
    eq(Placed("Flag on").widget.checked, true, "the checkbox")
    eq(Placed("Note").widget.box.text, "Reset note", "and the input box")
    fakeDB.profile = { features = { WinA = { flag = false, size = 7, mode = "y" } } }
    fakeDB.callbacks.OnProfileChanged()
    RunTimers()
    eq(Placed("Note").widget.box.text, "", "a profile swap clears the input box too")
    for _, focused in ipairs({ true, false }) do
        local how = focused and "focused" or "pending"
        fakeDB.profile = { features = { WinA = { note = "Start note" } } }
        fakeDB.callbacks.OnProfileChanged()
        RunTimers()
        local note = Placed("Note").widget
        note.box:SetFocus(); note.box:SetText("Old typing"); Fire(note.box, "OnTextChanged")
        if not focused then note.box:ClearFocus(); RunTimers() end
        fakeDB.profile = { features = { WinA = { note = "Fresh note" } } }
        fakeDB.callbacks.OnProfileChanged()
        RunTimers()
        local after = Placed("Note").widget
        eq(after.box.text, "Fresh note", how .. " typed text: a profile switch shows the new profile's value")
        Fire(after.okButton, "OnClick"); Fire(after.box, "OnEnterPressed")
        eq(S().note, "Fresh note", how .. " typed text: OK and Enter save nothing typed into the new profile")
    end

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
    eq(S().created, nil, "losing focus does not commit")
    RunTimers()
    eq(Win.renders, renders + 1, "rebuild once the input loses focus")
    eq(Placed("New name").widget.box.text, "Typing", "the rebuild keeps the typed text pending")
    Fire(Placed("New name").widget.box, "OnEscapePressed")
    eq(Placed("New name").widget.box.text, "", "escape drops the pending text")
    input = Placed("New name")
    input.widget.box:SetFocus()
    input.widget.box:SetText("Pressed")
    Fire(input.widget.box, "OnTextChanged")
    ns.NotifyOptionsChanged()
    renders = Win.renders
    local okButton = input.widget.okButton
    input.widget.box:ClearFocus()
    RunTimers()
    eq(Win.renders, renders + 1, "the mouse-down on OK blurs the box and the queued rebuild runs")
    eq(S().created, nil, "losing focus to OK does not commit by itself")
    eq(Placed("New name").widget.okButton, okButton, "the rebuild keeps the same OK under the cursor")
    eq(Placed("New name").widget.box.text, "Pressed", "and the typed text")
    Fire(okButton, "OnClick")
    eq(S().created, "Pressed", "OK after a queued rebuild still saves the typed text")
    S().created = nil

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
        ns.RegisterFeature({ key = key, title = key, alwaysOn = true, enable = NOOP,
            options = function() return { flag = { type = "toggle", name = "Flag", get = NOOP, set = NOOP } } end })
    end
    ns.OpenOptions()
    ok(Win.sidebarArea and Win.contentArea, "both panes use shared scroll areas")
    eq(Win.sidebarArea.thumb.alpha, 1, "sidebar scrollbar remains visible")
    local content = Win.sidebarContent
    eq(Win.entries[#Win.entries].parent, content, "entries live in the sidebar scroll child")
    ok(content.height > 74, "the sidebar content grows past the window")
    eq(Win.sidebarScroll.child, content)
    Win.sidebarArea.height = 74
    Fire(Win.sidebarScroll, "OnMouseWheel", -1)
    ok(Win.sidebarScroll.scroll > 0, "the wheel scrolls the sidebar")
    Fire(Win.sidebarScroll, "OnMouseWheel", -1000)
    eq(Win.sidebarScroll.scroll, content.height - 74, "scrolling stops at the last entry")

    local short = false
    local many = {}
    for i = 1, 90 do
        many["t" .. i] = { type = "toggle", order = i, name = "T" .. i, get = NOOP, set = NOOP,
            hidden = function() return short and i > 3 end }
    end
    ns.FEATURE_CLIENTS.WinC = "all"
    ns.RegisterFeature({ key = "WinC", title = "Window C", alwaysOn = true, enable = NOOP,
        options = function() return many end })
    ns.OpenOptions("WinC")
    eq(Win.pageId, "WinC")
    ok(Win.content.height > 700, "a long page")
    local lastCol = 0
    for _, p in ipairs(Win.placed) do
        local cell = p.widget.frame
        local x = cell.points[1][4]
        lastCol = math.max(lastCol, p.cell.col)
        ok(x >= 1, "a settings cell starts inside the content clip")
        ok(x + cell.width <= Win.content.width - 1, "a settings cell ends inside the content clip")
    end
    eq(lastCol, 3, "all three columns fit")
    eq(Win.contentArea.points[1][4] + Win.placed[1].widget.frame.points[1][4], 178 + ns.UI.Layout.LABEL_X,
        "the first column starts at LABEL_X inside the content inset")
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
    Fire(Entry("Window A"), "OnClick")
    eq(Win.pageId, "WinA", "sidebar click changes page while scrolled")
    eq(Win.contentArea:GetScroll(), 0, "switching pages resets the content offset")
    local function WheelOver(over, delta)
        local target = over
        while target and not rawget(target, "mouseWheel") do target = rawget(target, "parent") end
        eq(target, Win.scroll, "the wheel over " .. tostring(over.kind) .. " reaches the page's scroll frame")
        if target then Fire(target, "OnMouseWheel", delta) end
    end
    local tall = Win.contentArea.height
    Win.contentArea.height = 20
    local sized = Placed("Size").widget
    Win.contentArea:SetScroll(100)
    for _, state in ipairs({ "enabled", "disabled", "dimmed" }) do
        if state == "disabled" then sized:SetEnabled(false) elseif state == "dimmed" then sized:SetEnabled(true); sized:SetDim(true) end
        local was, top = S().size, Win.contentArea:GetScroll()
        WheelOver(sized.slider, 1)
        eq(S().size, was, state .. " slider: the wheel never changes the value")
        eq(Win.contentArea:GetScroll(), top - 40, state .. " slider: the wheel scrolls the page")
        Win.contentArea:SetScroll(100)
    end
    sized:SetDim(false)
    Win.contentArea.height = tall
    Win.contentArea:SetScroll(0)
    ok(Win.sidebarArea:GetScroll() <= Entry("Window A").points[1][5] * -1, "switching tabs reveals the selected tab")
    _G.InCombatLockdown = function() return true end
    ns.OpenOptions("WinC")
    eq(Win.pageId, "WinC", "options remain accessible in combat")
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
        for key in pairs(root.args) do
            if key ~= "general" and key ~= "profiles" then root.args[key] = nil end
        end
        return root
    end
    ns.NotifyOptionsChanged()
    RunTimers()
    eq(Win.sidebarArea:GetScroll(), 0, "sidebar offset clamps when entries shrink")
    ns.OptionsRoot = optionsRoot

    local LONG = "A setting whose label is far too long for one column"
    ns.FEATURE_CLIENTS.WinG, ns.FEATURE_CLIENTS.WinQ, ns.FEATURE_CLIENTS.WinR = "all", "all", "all"
    ns.RegisterFeature({ key = "WinG", title = "Shared G", alwaysOn = true, enable = NOOP, page = "general", pageOrder = 1,
        options = function() return { g = { type = "toggle", order = 1, name = "G", get = NOOP, set = NOOP } } end })
    local function Filler(prefix)
        local t = {}
        for i = 1, 30 do t[prefix .. i] = { type = "toggle", order = i, name = prefix .. i, get = NOOP, set = NOOP } end
        return t
    end
    ns.RegisterFeature({ key = "WinQ", title = "Small Q", alwaysOn = true, enable = NOOP, page = "qol", pageOrder = 1,
        options = function()
            local t = Filler("q")
            t.long = { type = "toggle", order = 40, name = LONG, get = NOOP, set = NOOP }
            return t
        end })
    ns.RegisterFeature({ key = "WinR", title = "A helper with a very long name", alwaysOn = true, enable = NOOP,
        page = "qol", pageOrder = 2, options = function() return Filler("r") end })
    local tip
    local showTip, hideTip = ns.UI.ShowTooltip, ns.UI.HideTooltip
    ns.UI.ShowTooltip = function(_, text) tip = text end
    ns.UI.HideTooltip = function() tip = nil end
    local function ByKey(key)
        for _, p in ipairs(Win.placed) do if p.control.key == key then return p end end
    end
    Win.contentArea.height = 300
    ns.OpenFeatureOptions("WinR")
    eq(Win.pageId, "qol", "a QoL feature opens the QoL page")
    local head = ByKey("WinR_header")
    ok(head and head.cell.row > 10, "its block is far down the page")
    eq(Win.contentArea:GetScroll(), -head.widget.frame.points[1][5], "the page scrolls its header to the top")
    ok(Win.mark.shown == true, "the header is marked")
    eq(Win.mark.color[4], ns.UI.SELECTED_ALPHA, "the mark is the selection tint")
    local long = ByKey("WinQ_long")
    eq(long.cell.columns, 2, "a label too long for a third puts its run in 2 columns")
    eq(ByKey("WinQ_q1").cell.columns, 2, "the whole run")
    eq(long.widget.frame.width, ns.Widgets.Kit.CellWidth(Win.contentWidth, 2), "at the 2-column cell width")
    eq(ByKey("WinR_r1").cell.columns, 3, "the next block's run keeps 3")
    RunTimers()
    ok(not Win.mark.shown, "the mark goes after a moment")
    ns.OpenFeatureOptions("WinG")
    eq(Win.pageId, "general", "a general feature opens General")
    ok(Win.mark.shown ~= false and ByKey("WinG") ~= nil, "its group header is marked")
    Fire(Entry("Window A"), "OnClick")
    ok(not Win.mark.shown, "another page drops the mark")
    ns.OpenFeatureOptions("WinA")
    ok(not Win.mark.shown, "a page of its own has nothing to mark")
    local q = Entry("QoL")
    Fire(q, "OnEnter")
    eq(tip, nil, "a line that fits shows no tooltip")
    Fire(q, "OnLeave")
    q.entry.label = "A page name that cannot fit the sidebar at all"
    q.label:SetText(q.entry.label)
    Fire(q, "OnEnter")
    eq(tip, q.entry.label, "a cut line shows its name in full")
    Fire(q, "OnLeave")
    ns.UI.ShowTooltip, ns.UI.HideTooltip = showTip, hideTip

    Win.Show(nil, { page = "qol", feature = "WinR" })
    eq(ByKey("WinR_header").top, -ByKey("WinR_header").widget.frame.points[1][5])
    ok(ByKey("WinR_header").top >= Win.contentArea:GetScroll(), "after Win.Show with a focus the header's top is not above the viewport")
    eq(Win.contentArea:GetScroll(), ByKey("WinR_header").top, "it sits at viewport y 0")
    Win.Show(nil, { page = "qol", feature = "WinQ" })
    eq(ByKey("WinQ_header").cell.row, 1); eq(Win.contentArea:GetScroll(), 0, "a focus on the page's first row keeps the title in view")
    Win.Show(nil, { page = "qol", feature = "WinR" })
    ok(Win.contentArea:GetScroll() > 0 and Win.focus == "WinR", "deep link: scrolled with a focus")
    Win.frame:Hide()
    Win.Show(nil, nil)
    eq(Win.pageId, "qol"); eq(Win.contentArea:GetScroll(), 0, "a plain reopen after hiding starts at the top")
    eq(Win.focus, nil, "and drops the stale focus"); ok(not Win.mark.shown, "no mark redraws")
    Win.contentArea:SetScroll(90)
    Win.Show(nil, nil)
    eq(Win.contentArea:GetScroll(), 90, "a plain show while open keeps the view")
    local after = _G.C_Timer
    _G.C_Timer = nil
    Win.Show(nil, { page = "qol", feature = "WinR" })
    eq(Win.focus, nil, "without a timer the focus ends after the first draw")
    _G.C_Timer = after
    Win.contentArea.height = 2000
    Win.Show(nil, { page = "qol", feature = "WinR" })
    eq(Win.contentArea:GetScroll(), 0, "the focus scroll is clamped to the page")
    Win.contentArea.height = 300
    Win.contentArea:SetScroll(120)
    Fire(Entry("QoL"), "OnClick")
    Fire(Entry("Window A"), "OnClick"); Fire(Entry("QoL"), "OnClick")
    eq(Win.contentArea:GetScroll(), 0, "a page opened from the sidebar starts at the top")

    local ran2 = 0
    local swSettings = {}
    local getSettings = ns.GetSettings
    ns.GetSettings = function(key) if key == "WinS" then return swSettings end return getSettings(key) end
    ns.FEATURE_CLIENTS.WinS = "all"
    ns.RegisterFeature({ key = "WinS", title = "Switchable S", description = "Switches.", enable = NOOP, disable = NOOP,
        page = "qol", pageOrder = 0, options = function()
            return {
                go = { type = "execute", order = 1, name = "Go", func = function() ran2 = ran2 + 1 end },
                s1 = { type = "toggle", order = 2, name = "S1", get = NOOP, set = function() ran2 = ran2 + 10 end },
                pick = { type = "select", order = 2.5, name = "Pick", values = { a = "A" }, get = function() return "a" end, set = NOOP },
                again = { type = "execute", order = 3, name = "Again", func = NOOP },
            }
        end })
    ns.OpenFeatureOptions("WinS")
    local DIM = ns.UI.DISABLED_ALPHA
    local function Block()
        return ByKey("WinS_header"), ByKey("WinS_enabled"), ByKey("WinS_s1"), ByKey("WinS_pick"), ByKey("WinS_go"), ByKey("WinS_again")
    end
    local sHead, on, s1, pick, go, again = Block()
    eq(sHead.widget.switch, nil, "the header has no switch")
    eq(on.control.label, "Enabled", "the block's switch is an Enabled checkbox")
    eq(on.cell.row, sHead.cell.row + 1, "in the block's first grid row"); eq(on.cell.col, 1)
    eq(s1.cell.row, on.cell.row + 1, "alone in that row")
    eq(on.widget.checked, false, "a switchable feature starts off"); eq(on.widget.frame.alpha, 1, "the Enabled row itself is not dimmed")
    eq(s1.widget.frame.alpha, DIM, "its checkboxes are dimmed"); eq(pick.widget.row.face.alpha, DIM, "its value rows too")
    eq(go.widget.frame.alpha, DIM, "and its actions")
    eq(s1.widget.dimReason, "Switch on " .. sHead.control.label .. " first.", "a dimmed control names the switch to turn on")
    eq(pick.widget.row.reason(), "Switch on " .. sHead.control.label .. " first.", "a dimmed value row too")
    eq(ByKey("WinQ_q1").widget.frame.alpha, 1, "the next block is not dimmed")
    eq(go.cell.row, again.cell.row, "both actions share the block's last row"); ok(go.cell.row > pick.cell.row)
    local cell3 = ns.Widgets.Kit.CellWidth(Win.contentWidth, 3)
    eq(again.widget.frame.points[1][4] - go.widget.frame.points[1][4], cell3 + ns.UI.Layout.GROUP_GAP, "buttons sit one grid column apart")
    eq(go.widget.frame.width, cell3, "a button is one cell wide")
    eq(-go.widget.frame.points[1][5], -pick.widget.frame.points[1][5] + PITCH, "the strip keeps the pitch")
    eq(-ByKey("WinQ_header").widget.frame.points[1][5], -go.widget.frame.points[1][5] + K.ROW_H + RowGap("control", "header"), "a section gap to the next header")
    eq(-on.widget.frame.points[1][5], -sHead.widget.frame.points[1][5] + K.ROW_H + RowGap("header", "control"), "a header gap under the header rule")
    local ranBefore = ran2
    Fire(s1.widget.hit, "OnClick"); Fire(go.widget.button, "OnClick")
    eq(ran2, ranBefore, "a dimmed checkbox and button do nothing while the block is off")
    eq(on.widget.hit.enabled, true, "the Enabled checkbox itself stays live")
    Fire(on.widget.hit, "OnClick")
    eq(swSettings.enabled, true, "the Enabled checkbox sets the feature's Enable")
    eq(s1.widget.frame.alpha, 1, "switched on, the block lights up in place")
    RunTimers()
    on, s1, pick, go = select(2, Block())
    eq(on.widget.checked, true); eq(s1.widget.frame.alpha, 1, "and stays lit after the rebuild")
    eq(pick.widget.row.face.alpha, 1); eq(go.widget.frame.alpha, 1)
    swSettings = {}
    fakeDB.callbacks.OnProfileChanged()
    RunTimers()
    on, s1, pick, go = select(2, Block())
    eq(on.widget.checked, false, "a profile with the block off shows it off")
    eq(s1.widget.frame.alpha, DIM, "and dims the block again"); eq(go.widget.frame.alpha, DIM); eq(pick.widget.row.face.alpha, DIM)
    swSettings = { enabled = true }
    fakeDB.callbacks.OnProfileChanged()
    RunTimers()
    on, s1 = select(2, Block())
    eq(on.widget.checked, true); eq(s1.widget.frame.alpha, 1, "a profile with it on restores the block")
    eq(table.concat(LayoutProblems(), "; "), "", "QoL lines up: the 2-column run, the Enabled row and the strip")

    local ownSettings = {}
    ns.GetSettings = function(key)
        if key == "WinS" then return swSettings end
        if key == "WinP" then return ownSettings end
        return getSettings(key)
    end
    ns.FEATURE_CLIENTS.WinP = "all"
    ns.RegisterFeature({ key = "WinP", title = "Own P", help = "Helps P.", enable = NOOP, disable = NOOP, options = function()
        return {
            flag = { type = "toggle", order = 1, name = "P flag", get = NOOP, set = NOOP },
            more = { type = "group", inline = true, order = 2, name = "More", args = {
                deep = { type = "toggle", order = 1, name = "Deep", get = NOOP, set = NOOP },
                pick = { type = "select", order = 2, name = "Deep pick", values = { a = "A" }, get = function() return "a" end, set = NOOP },
            } },
        }
    end })
    ns.OpenOptions("WinP")
    local pOn, pFlag, pDeep, pPick = ByKey("enabled"), ByKey("flag"), ByKey("deep"), ByKey("pick")
    eq(pOn.control.label, "Enabled", "a page of its own has its Enabled checkbox")
    eq(pOn.cell.row, ByKey("help").cell.row + 1, "right under its help")
    eq(pFlag.widget.frame.alpha, DIM, "off: the page's settings are dimmed")
    eq(pDeep.widget.frame.alpha, DIM, "past a sub-group header too"); eq(pPick.widget.row.face.alpha, DIM)
    eq(pFlag.widget.dimReason, "Switch on Own P first.", "an own-page block names its switch"); eq(pPick.widget.dimReason, "Switch on Own P first.")
    Fire(pOn.widget.hit, "OnClick")
    RunTimers()
    eq(ownSettings.enabled, true)
    eq(ByKey("deep").widget.frame.alpha, 1, "on: the whole page lights up")
    eq(table.concat(LayoutProblems(), "; "), "", "a page of its own lines up")
    ns.GetSettings = getSettings

end)

for _, k in ipairs(NAMES) do _G[k] = saved[k] end
ok(ran, tostring(err))
