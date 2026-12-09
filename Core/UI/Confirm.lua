local _, ns = ...
local UI = ns.UI

local registered = {}

local function Register(key, button1, button2)
    local dialogs = _G.StaticPopupDialogs
    if not dialogs then return end
    local known = registered[key]
    if known and known[1] == button1 and known[2] == button2 and dialogs[key] then return end
    registered[key] = { button1, button2 }
    dialogs[key] = {
        text = "%s",
        button1 = button1,
        button2 = button2,
        OnAccept = function(_, data) if data and data.accept then data.accept() end end,
        OnCancel = function(_, data) if data and data.cancel then data.cancel() end end,
        OnShow = function(dialog) dialog:SetFrameStrata("FULLSCREEN_DIALOG") end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
end

function UI.Confirm(key, spec)
    Register(key, spec.button1 or _G.YES or "Yes", spec.button2 or _G.NO or "No")
    if not _G.StaticPopup_Show then return false end
    return _G.StaticPopup_Show(key, spec.text, nil, { accept = spec.accept, cancel = spec.cancel }) ~= nil
end
