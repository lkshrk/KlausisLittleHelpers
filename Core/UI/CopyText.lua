local _, ns = ...
local UI = ns.UI

local registered = {}

local function EditBox(dialog)
    if type(dialog) ~= "table" then return nil end
    return dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox or dialog.EditBox
end

local function Fill(dialog, data)
    dialog:SetFrameStrata("FULLSCREEN_DIALOG")
    local box = EditBox(dialog)
    if not box then return end
    box:SetMaxLetters(0)
    box:SetText(data and data.value or "")
    box:SetFocus()
    box:HighlightText()
end

local function Close(box)
    local dialog = box:GetParent()
    if dialog and dialog.Hide then dialog:Hide() end
end

local function Register(key, button)
    local dialogs = _G.StaticPopupDialogs
    if not dialogs then return end
    if registered[key] == button and dialogs[key] then return end
    registered[key] = button
    dialogs[key] = {
        text = "%s",
        button1 = button,
        hasEditBox = true,
        editBoxWidth = 260,
        maxLetters = 0,
        OnShow = Fill,
        EditBoxOnEnterPressed = Close,
        EditBoxOnEscapePressed = Close,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
end

--- A popup with `spec.value` selected in an edit box for Ctrl+C; `spec.text` is the line above it.
function UI.CopyText(key, spec)
    Register(key, spec.button or _G.CLOSE or "Close")
    if not _G.StaticPopup_Show then return false end
    return _G.StaticPopup_Show(key, spec.text, nil, { value = spec.value }) ~= nil
end
