local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()

local fullUniques = 0
local S = {
    Query = function(text) return (text or ""):lower() end,
    Names = function() return {} end,
    TipLines = function(icon) return { { left = "icon " .. tostring(icon) } } end,
    Unique = function(provider)
        if provider:GetNumIcons() == 5 then fullUniques = fullUniques + 1 end
        local icons = {}
        for i = 1, provider:GetNumIcons() do icons[#icons + 1] = provider:GetIconByIndex(i) end
        return { icons = icons }
    end,
}
local filters, failNext = 0, false
S.Filter = function(provider, query, _, unique)
    filters = filters + 1
    if failNext then
        failNext = false
        error("boom")
    end
    local out = {}
    for _, icon in ipairs((unique or S.Unique(provider)).icons) do
        if tostring(icon):find(query, 1, true) then out[#out + 1] = icon end
    end
    return out
end
S.Results = function() error("the EllesmereUI search must not drop the first icon") end
ns.IconSearch = S
local shownTips, hidTips = {}, 0
ns.UI = {
    SEARCH_DELAY = 0.15,
    DISABLED_ALPHA = 0.35,
    SearchBox = function(parent)
        local host = CreateFrame("Button", nil, parent)
        host.box = CreateFrame("EditBox", nil, host, "SearchBoxTemplate")
        return host
    end,
    ShowLinesTooltip = function(owner, lines) shownTips[#shownTips + 1] = { owner = owner, lines = lines } end,
    HideTooltip = function() hidTips = hidTips + 1 end,
}

local GAME = { 1001, 1002, 2001, 2002, 3001 }
local hooks = {}
_G.hooksecurefunc = function(name, fn) hooks[name] = fn end
_G.GetLooseMacroIcons = function(t)
    for _, icon in ipairs(GAME) do t[#t + 1] = icon end
    if hooks.GetLooseMacroIcons then hooks.GetLooseMacroIcons(t) end
end

local function FakeEUI()
    local picker, gameIcons
    local E = {}
    function E.ShowIconPicker(opts)
        if not picker then
            local dimmer = CreateFrame("Frame", "EUIIconPickerDimmer", UIParent)
            local popup = CreateFrame("Frame", "EUIIconPickerPopup", dimmer)
            picker = { dimmer = dimmer, popup = popup, cells = {} }
            for i = 1, 6 do
                local b = CreateFrame("Button", nil, popup)
                b.icon, b.brd = b:CreateTexture(nil, "ARTWORK"), {}
                b:SetScript("OnEnter", function() end)
                b.GetTop = function() return i <= 3 and 100 or 60 end
                picker.cells[i] = b
            end
            picker.cancel = CreateFrame("Button", nil, popup)
            picker.cancel._lbl = {}
            picker.row = CreateFrame("Frame", nil, popup)
            picker.custom = CreateFrame("EditBox", nil, picker.row)
            picker.cancel:SetPoint("BOTTOM", popup, "BOTTOM", 0, 18)
        end
        if not gameIcons then
            gameIcons = {}
            _G.GetLooseMacroIcons(gameIcons)
        end
        picker.handle = {}
        picker.custom:SetText("")
        picker.row:SetShown(opts.customID == true)
        picker.opts = opts
        picker.lead = opts.lead or {}
        picker.shown = {}
        for _, icon in ipairs(picker.lead) do picker.shown[#picker.shown + 1] = icon end
        for _, icon in ipairs(gameIcons) do picker.shown[#picker.shown + 1] = icon end
        for i, b in ipairs(picker.cells) do b.value = picker.shown[i] end
        picker.dimmer:Show()
        return picker.handle
    end
    function E.CloseIconPicker(handle)
        if handle ~= nil and picker and picker.handle == handle then picker.dimmer:Hide() end
    end
    function E.IconPickerShown(handle)
        return handle ~= nil and picker ~= nil and picker.handle == handle and picker.dimmer:IsShown()
    end
    E.state = function() return picker, gameIcons end
    return E
end

local eui = FakeEUI()
_G.EllesmereUI = eui
addon("Core/Async.lua")
addon("Features/IconSearch/PickerHooks.lua")
addon("Features/IconSearch/EUIPicker.lua")
local E = ns.IconSuitePicker
ok(type(E) == "table" and type(E.Enable) == "function", "module loads")

E.Enable()
ok(eui.ShowIconPicker ~= nil and hooks.GetLooseMacroIcons ~= nil, "wraps the picker and hooks the icon list")
local wrapped = eui.ShowIconPicker
E.Enable()
eq(eui.ShowIconPicker, wrapped, "a second Enable wraps nothing again")

local picked = {}
local first = eui.ShowIconPicker({ title = "Pick", lead = { "lead-2", "lead-9", "?" }, onPick = function(i) picked[#picked + 1] = i end })
local picker, game = eui.state()
local box
for _, child in ipairs({ _G.EUIIconPickerPopup:GetChildren() }) do
    if child.box then box = child.box end
end
ok(box ~= nil, "a search box sits in the picker")
local boxHost = box:GetParent()
local p1, rel1, relPoint1, x1, y1 = boxHost:GetPoint(1)
eq(p1, "BOTTOMLEFT", "the box sits above the grid")
eq(rel1, picker.cells[1], "starting at the first cell")
eq(relPoint1, "TOPLEFT", "on its top edge")
eq(x1, 0, "flush with the grid's left edge")
eq(y1, 8, "8 px above the grid")
local p2, rel2, relPoint2 = boxHost:GetPoint(2)
eq(p2, "BOTTOMRIGHT", "and spans the grid")
eq(rel2, picker.cells[3], "to the last cell of the first row")
eq(relPoint2, "TOPRIGHT", "on its top edge")
eq(picker.opts.subtitle, " \n ", "the picker gets room above the grid")
eq(picker.opts.title, "Pick", "the caller's title is kept")
eq(#picker.shown, 8, "the first open lists the lead and every game icon")
ok(eui.IconPickerShown(first), "the caller's handle reads as shown")

local function Type(text)
    box:SetText(text)
    env.Fire(box, "OnTextChanged", true)
    env.RunTimers(1)
end

Type("2")
eq(#game, 3, "the game list holds only the matches")
eq(game[1], 1002, "matches keep their order")
eq(game[3], 2002, "the last match is kept")
eq(#picker.lead, 1, "the caller's own icons are filtered too")
eq(picker.lead[1], "lead-2", "the matching lead icon stays")
eq(picker.opts.title, "Pick", "the redraw keeps the caller's options")
ok(picker.handle ~= first, "the redraw opened with a new handle")
ok(eui.IconPickerShown(first), "the caller's first handle still reads as shown")

Type("?")
eq(picker.lead[1], "?", "the caller's question mark can be searched")
eq(#game, 0, "and no game icon matches it")

Type("2")
_G.UIParent:Hide()
_G.UIParent:Show()
eq(#game, 3, "hiding the whole UI keeps the search")
ok(eui.IconPickerShown(first), "and the caller's handle still reads as shown")

Type("zzz")
eq(#game, 0, "no match empties the game list")
eq(fullUniques, 1, "the full list is de-duplicated once, not per search")
eq(#picker.lead, 0, "and the lead")

Type("")
eq(#game, 5, "clearing the box restores every game icon")
eq(#picker.lead, 3, "and the caller's own icons")

failNext = true
Type("2")
eq(#game, 5, "a failed search leaves the full list")
Type("2")
eq(#game, 3, "typing the same text again retries it")

env.combat = true
local before = filters
box:SetText("1002")
env.Fire(box, "OnTextChanged", true)
env.RunTimers(1)
ok(filters > before, "in combat the search still runs")
eq(#game, 1, "and filters at once")
env.combat = false
Type("")

Type("3")
eq(#game, 1, "a new search filters again")
eui.CloseIconPicker(first)
ok(not picker.dimmer:IsShown(), "the caller's first handle closes the redrawn picker")
eq(#game, 5, "closing restores the full list")
eq(box:GetText(), "", "closing clears the box")

local otherOpts = { title = "Other", subtitle = "Pick one" }
local second = eui.ShowIconPicker(otherOpts)
eq(picker.opts.subtitle, "Pick one\n \n ", "a caller's subtitle keeps its text and gets room under it")
eq(otherOpts.subtitle, "Pick one", "the caller's options are not changed")
Type("100")
eq(#game, 2, "a second caller can search")
local third = eui.ShowIconPicker({ title = "Third" })
eq(#game, 5, "a new open restores the full list first")
eq(box:GetText(), "", "a new open clears the box")
ok(not eui.IconPickerShown(second), "an older caller's handle no longer reads as shown")
ok(eui.IconPickerShown(third), "the newest caller's handle reads as shown")

local function Point(frame, i) return frame:GetPoint(i) end
local function CancelStays(why)
    local cp, _, _, cx, cy = Point(picker.cancel, 1)
    eq(cp .. " " .. cx .. " " .. cy, "BOTTOM 0 18", why)
    eq(picker.cancel:GetNumPoints(), 1, why .. ", where EllesmereUI put it")
end
local function Buttons()
    local n = 0
    for _, child in ipairs({ _G.EUIIconPickerPopup:GetChildren() }) do
        if child._lbl then n = n + 1 end
    end
    return n
end
CancelStays("Cancel stays centred where EllesmereUI put it")
eq(Buttons(), 1, "KLH adds no button of its own")
eq(box.Instructions:GetText(), "Search icons", "the box only searches")

_G.GetFileIDFromPath = function(path) return path == "Interface\\Icons\\inv_misc_apple" and 133975 or nil end
local customOpts = { title = "Custom", customID = true, customName = true, onPick = function(i) picked[#picked + 1] = i end }
local custom = eui.ShowIconPicker(customOpts)
ok(not picker.row:IsShown(), "EllesmereUI's own Custom Icon ID row is not shown")
eq(picker.opts.customID, nil, "EllesmereUI opens without it")
eq(customOpts.customID, true, "the caller's options keep it")
eq(box.Instructions:GetText(), "Search, icon ID or name", "the box says it also takes an icon ID or name")
CancelStays("with Custom Icon ID Cancel still stays centred alone")
eq(Buttons(), 1, "and no Apply joins it")
eq(select(3, boxHost:GetPoint(2)), "TOPRIGHT", "the search box spans the grid")

Type("x")
eq(#game, 0, "a word still searches")
eq(#picker.lead, 0, "a word that is no icon name adds no cell")
CancelStays("a search redraw leaves Cancel alone")

Type("1002")
eq(picker.lead[1], 1002, "a typed icon ID becomes the first cell, picked by a click like any other")
eq(picker.cells[1].value, 1002, "drawn first in the grid")
eq(#game, 0, "and is not listed twice")
Type("237521")
eq(picker.lead[1], 237521, "an icon ID the list lacks shows too")
env.Fire(box, "OnEnterPressed")
eq(picked[#picked], 237521, "Enter picks the typed icon ID as a number")
ok(not eui.IconPickerShown(custom), "and closes the picker")
eq(#game, 5, "closing after the pick restores the list")

eui.ShowIconPicker(customOpts)
Type("inv_misc_apple")
eq(picker.lead[1], 133975, "an icon name shows its icon where the caller takes names")
env.Fire(box, "OnEnterPressed")
eq(picked[#picked], 133975, "Enter picks the file ID the name stands for")

eui.ShowIconPicker({ title = "IDs only", customID = true, onPick = function(i) picked[#picked + 1] = i end })
eq(box.Instructions:GetText(), "Search or icon ID", "an ID-only caller's box says so")
Type("inv_misc_apple")
eq(#picker.lead, 0, "a name does not count as an icon ID there")
Type("123456789")
eq(picker.lead[1], 123456789, "nine digits count as an icon ID, as in EllesmereUI's own box")
Type("1234567890")
eq(#picker.lead, 0, "ten digits do not")
_G.GetFileIDFromPath = nil

local plain = eui.ShowIconPicker({ title = "Plain again" })
Type("1002")
eq(#picker.lead, 0, "without Custom Icon ID digits only search")
eq(#game, 1, "and find the matching icon in the list")
Type("")

box:SetText("2")
env.Fire(box, "OnTextChanged", true)
eui.CloseIconPicker(plain)
env.Fire(box, "OnTextChanged", true)
plain = eui.ShowIconPicker({ title = "Plain again" })
env.RunTimers(1)
eq(#game, 5, "a search typed just before closing does not filter the next open")

Type("2")
_G.UIParent:Hide()
eui.CloseIconPicker(plain)
_G.UIParent:Show()
ok(not picker.dimmer:IsShown(), "a caller can close the picker while the UI is hidden")
eq(#game, 5, "and that close restores the full list")
eq(box:GetText(), "", "and clears the box")
eui.ShowIconPicker({ title = "Plain again" })

local cell = picker.cells[1]
env.Fire(cell, "OnEnter")
eq(#shownTips, 1, "hovering a cell shows a tooltip")
eq(shownTips[1].lines[1].left, "icon " .. tostring(cell.value), "the tooltip is the icon's lines")
local tp, trel, trelPoint, tx = unpack(env.tooltip.points[1])
eq(tp, "TOPLEFT", "the tooltip sits beside the picker")
eq(trel, _G.EUIIconPickerPopup, "anchored to the picker, not the cell")
eq(trelPoint, "TOPRIGHT", "at its top right")
eq(tx, 8, "8 px out, so it never covers the grid or the search box")
env.Fire(cell, "OnLeave")
eq(hidTips, 1, "leaving a cell hides the tooltip")

local seeded = FakeEUI()
seeded.IconPickerShown = nil
_G.EllesmereUI = seeded
local show = seeded.ShowIconPicker
addon("Features/IconSearch/PickerHooks.lua")
addon("Features/IconSearch/EUIPicker.lua")
ns.IconSuitePicker.Enable()
eq(seeded.ShowIconPicker, show, "an EllesmereUI without IconPickerShown is left alone")

_G.EllesmereUI = nil
addon("Features/IconSearch/PickerHooks.lua")
addon("Features/IconSearch/EUIPicker.lua")
ns.IconSuitePicker.Enable()
ok(true, "no EllesmereUI is a no-op")

env.Restore()
