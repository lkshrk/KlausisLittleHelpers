_G.StaticPopupDialogs = {}
addon("Core/UI.lua")
addon("Core/UI/Confirm.lua")
local UI = ns.UI

_G.YES, _G.NO = "Yes", "No"
local shown, accepted, cancelled = {}, false, false
_G.StaticPopup_Show = function(key, text, _, data) shown[#shown + 1] = { key = key, text = text, data = data }; return {} end
eq(UI.Confirm("KLH_T", { text = "Sure?", accept = function() accepted = true end, cancel = function() cancelled = true end }), true)
local d = _G.StaticPopupDialogs.KLH_T
eq(d.text, "%s"); eq(d.button1, _G.YES); eq(d.button2, _G.NO); eq(d.timeout, 0); eq(d.whileDead, true); eq(d.hideOnEscape, true)
eq(shown[1].key, "KLH_T"); eq(shown[1].text, "Sure?")
d.OnAccept(nil, shown[1].data); eq(accepted, true)
d.OnCancel(nil, shown[1].data); eq(cancelled, true)
UI.Confirm("KLH_T", { text = "Stop?", accept = function() end, button1 = "Stop" })
eq(_G.StaticPopupDialogs.KLH_T.button1, "Stop", "labels follow the spec")
eq(_G.StaticPopupDialogs.KLH_T.button2, _G.NO)
local dialog = _G.StaticPopupDialogs.KLH_T
UI.Confirm("KLH_T", { text = "Again?", accept = function() end, button1 = "Stop" })
eq(_G.StaticPopupDialogs.KLH_T, dialog, "same labels keep the registered dialog")
local f = { SetFrameStrata = function(self, s) self.strata = s end }
dialog.OnShow(f); eq(f.strata, "FULLSCREEN_DIALOG")
dialog.OnAccept(nil, nil); dialog.OnCancel(nil, nil)

local runs = {}
_G.StaticPopup_Show = function(key, text, _, data)
    local old = shown[#shown]
    if old and old.key == key then _G.StaticPopupDialogs[key].OnCancel(nil, old.data) end
    shown[#shown + 1] = { key = key, text = text, data = data }
    return {}
end
UI.Confirm("KLH_T2", { text = "one", accept = function() runs[#runs + 1] = "a1" end, cancel = function() runs[#runs + 1] = "c1" end })
UI.Confirm("KLH_T2", { text = "two", accept = function() runs[#runs + 1] = "a2" end, cancel = function() runs[#runs + 1] = "c2" end })
_G.StaticPopupDialogs.KLH_T2.OnAccept(nil, shown[#shown].data)
eq(table.concat(runs, ","), "c1,a2", "a reshown key cancels the old closure once and accepts the new one")
_G.StaticPopup_Show = function() return nil end
local busy = false
eq(UI.Confirm("KLH_T3", { text = "x", accept = function() end, cancel = function() busy = true end }), false, "no free slot, nothing shown")
_G.StaticPopupDialogs.KLH_T3.OnCancel(nil, { accept = function() end, cancel = function() busy = true end })
eq(busy, true, "the client's own cancel call runs the closure")
_G.StaticPopup_Show = nil
eq(UI.Confirm("KLH_T", { text = "x", accept = function() end }), false, "no StaticPopup, nothing shown")
