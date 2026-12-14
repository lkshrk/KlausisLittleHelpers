_G.StaticPopupDialogs = {}
addon("Core/UI.lua")
addon("Core/UI/CopyText.lua")
local UI = ns.UI

_G.CLOSE = "Close"
local shown = {}
_G.StaticPopup_Show = function(key, text, _, data) shown[#shown + 1] = { key = key, text = text, data = data }; return {} end

eq(UI.CopyText("KLH_COPY_T", { text = "Copy this.", value = "Copper Bar/exact/x5;Silk Cloth/exact/x20" }), true)
local d = _G.StaticPopupDialogs.KLH_COPY_T
eq(d.text, "%s"); eq(d.button1, "Close"); eq(d.button2, nil, "one button"); eq(d.hasEditBox, true)
eq(d.maxLetters, 0, "no length limit"); eq(d.timeout, 0); eq(d.whileDead, true); eq(d.hideOnEscape, true)
eq(shown[1].key, "KLH_COPY_T"); eq(shown[1].text, "Copy this.")

local function Box(parent)
    local box = { calls = {} }
    function box:SetMaxLetters(n) self.max = n end
    function box:SetText(t) self.text = t end
    function box:SetFocus() self.calls[#self.calls + 1] = "focus" end
    function box:HighlightText() self.calls[#self.calls + 1] = "highlight" end
    function box:GetParent() return parent end
    return box
end
local function Dialog(field)
    local dialog = { SetFrameStrata = function(self, s) self.strata = s end, Hide = function(self) self.hidden = true end }
    local box = Box(dialog)
    if field == "method" then dialog.GetEditBox = function() return box end else dialog[field] = box end
    return dialog, box
end

for _, field in ipairs({ "editBox", "EditBox", "method" }) do
    local dialog, box = Dialog(field)
    d.OnShow(dialog, shown[1].data)
    eq(dialog.strata, "FULLSCREEN_DIALOG")
    eq(box.text, "Copper Bar/exact/x5;Silk Cloth/exact/x20", field .. ": the box holds the value")
    eq(box.max, 0); eq(table.concat(box.calls, ","), "focus,highlight", field .. ": focused and selected")
    d.EditBoxOnEscapePressed(box); eq(dialog.hidden, true, field .. ": Escape closes it")
    dialog.hidden = nil
    d.EditBoxOnEnterPressed(box); eq(dialog.hidden, true, field .. ": Enter closes it")
end

local bare = { SetFrameStrata = function() end }
d.OnShow(bare, nil)

UI.CopyText("KLH_COPY_T", { text = "x", value = "y" })
eq(_G.StaticPopupDialogs.KLH_COPY_T, d, "the same button keeps the registered dialog")
UI.CopyText("KLH_COPY_T", { text = "x", value = "y", button = "Done" })
eq(_G.StaticPopupDialogs.KLH_COPY_T.button1, "Done")
_G.StaticPopup_Show = function() return nil end
eq(UI.CopyText("KLH_COPY_T", { text = "x", value = "y" }), false, "no free popup slot")
_G.StaticPopup_Show = nil
eq(UI.CopyText("KLH_COPY_T", { text = "x", value = "y" }), false, "no StaticPopup")
