local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua"); addon("Core/UI/Palette.lua"); addon("Core/UI/Style.lua")
addon("Core/UI/ScrollArea.lua"); addon("Core/UI/TextArea.lua")

local forced, create = 0, _G.CreateFrame
_G.CreateFrame = function(kind, ...)
    local o = create(kind, ...)
    if kind == "EditBox" then
        o.SetHeight = function() forced = forced + 1 end
    end
    return o
end

local changes = {}
local area = ns.UI.TextArea(UIParent, 300, 100, { placeholder = "Write here", onChange = function(text) changes[#changes + 1] = text end })
local box, scroll = area.box, area.area

local footed = ns.UI.TextArea(UIParent, 300, 100, { foot = 28 })
eq(footed:GetHeight(), 100); eq(scroll:GetHeight() - footed.area:GetHeight(), 28, "a foot keeps the text off the bottom")
footed:SetText("one two"); footed.box:SetCursorPosition(3); footed:InsertWord("x"); eq(footed:GetText(), "one x two", "one space on each side")

area:SetText("a\nb"); eq(#changes, 0); eq(area:GetText(), "a\nb"); eq(box:IsMultiLine(), true)
eq(box.autoFocus, false); eq(box.maxLetters, 4000, "default letter limit")
local ref = ns.UI.Style.Text(UIParent, "body")
eq(select(2, box:GetFont()), select(2, ref:GetFont()), "body font")
eq(ns.UI.TextArea(UIParent, 300, 100, { maxLetters = 12 }).box.maxLetters, 12)

box:SetText("program"); env.Fire(box, "OnTextChanged", false); eq(#changes, 0, "only the user's edits count")
box:SetText("typed"); env.Fire(box, "OnTextChanged", true); eq(changes[1], "typed")

box:SetFocus(); env.Fire(box, "OnEscapePressed"); eq(box:HasFocus(), false)
env.Fire(area, "OnClick"); eq(box:HasFocus(), true, "a click beside the text focuses the box")
area:Hide(); eq(box:HasFocus(), false, "hiding clears the focus")
area:Show()

eq(scroll:GetHeight(), 84, "inset by 8 on every side")
eq(scroll.scroll.mouse, nil, "clicks pass the scroll frame"); eq(scroll.content.mouse, nil); eq(scroll.mouse, nil)
box:ClearFocus(); env.Fire(area, "OnClick"); eq(box:HasFocus(), true)
eq(box:GetWidth(), scroll:ContentWidth())

box.height = 500; env.Fire(box, "OnSizeChanged")
env.Fire(box, "OnCursorChanged", 0, -480, 1, 14); eq(scroll:GetScroll(), 410, "cursor line at the bottom edge")
env.Fire(box, "OnCursorChanged", 0, -450, 1, 14); eq(scroll:GetScroll(), 410, "a visible line does not scroll")
env.Fire(box, "OnCursorChanged", 0, 0, 1, 14); eq(scroll:GetScroll(), 0)

env.Fire(box, "OnCursorChanged", 0, -500, 1, 14); eq(scroll:GetScroll(), 430, "a new line before the box has grown")

area:SetText("short"); eq(scroll:GetScroll(), 0, "new text starts at the top"); eq(box.cursor, 0)

box.height = 14; env.Fire(box, "OnSizeChanged")

area:SetRowWidth(400)
eq(area:GetWidth(), 400); eq(scroll:GetWidth(), 384); eq(box:GetWidth(), scroll:ContentWidth()); eq(scroll.content:GetWidth(), scroll:ContentWidth())
area:SetHeight(200); env.Fire(area, "OnSizeChanged"); eq(scroll:GetHeight(), 184)
area:SetHeight(100); env.Fire(area, "OnSizeChanged"); eq(scroll:GetHeight(), 84)
eq(area.hint:IsShown(), false)
area:SetText(""); eq(area.hint:IsShown(), true, "an empty box shows the placeholder"); eq(area.hint:GetText(), "Write here"); eq(area:GetText(), "")
eq(area.hint:GetWidth(), scroll:ContentWidth())
box:SetText("a"); env.Fire(box, "OnTextChanged", true); eq(area.hint:IsShown(), false, "typing hides it")
area:SetText("short")
scroll:SetScroll(999); eq(scroll:GetScroll(), 0, "no scroll range under a short text after shrinking")
eq(scroll.thumb.shown, false)
eq(forced, 0, "the client sizes the box")

env.Restore()
