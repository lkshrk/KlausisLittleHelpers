local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
local function Open(withEUI)
    ns = { Data = {} }
    register = nil
    _G.EllesmereUI = withEUI and { RegisterSkin = function(_, fn) register = fn end } or nil
    addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
    addon("Core/ListWindow.lua")
    local settings, charData = {}, {}
    ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.Print = function() end
    local spec
    ns.RegisterFeature = function(s) spec = s end
    ns.WritState = {
        Api = function()
            return { GetAuctionPriceByItemID = function() end, CreateShoppingList = function() end, ConvertToSearchString = function() end }
        end,
        Standing = function() return {} end,
    }
    addon("Features/WritCrate/WritCratePlanner.lua")
    spec.launcher.onClick()
    local found = {}
    for _, f in ipairs(env.frames) do
        if f.kind == "Button" and (f.text == "Rep" or f.text == "Favor") then found[f.text] = f end
    end
    return found.Rep, found.Favor
end

local rep, favor = Open(false)
ok(rep and favor, "the planner builds its Rep and Favor buttons")
eq(rep.selectionMark.shown, true, "without EUI the selected mode shows its accent mark")
eq(favor.selectionMark.shown, false)
eq(ns.UI.IsSkinnedTab(rep), false, "and stays a plain button")

rep, favor = Open(true)
eq(favor.selectionMark.shown, false, "with EUI loaded but KLH never skinned only the current mode is marked")
eq(rep.selectionMark.shown, true, "with EUI loaded but KLH never skinned the accent mark still shows")
eq(ns.UI.IsSkinnedTab(rep), false, "and no tab skin applies")
eq(rep.label.alpha, 1, "and the label stays visible")

rep, favor = Open(true)
local tabs, buttons, selection = {}, {}, {}
register({ Tab = function(b) tabs[b] = true end, SetTabSelection = function(b, on) selection[b] = on end,
    Button = function(b) buttons[b] = true end, EditBox = function() end, CloseButton = function() end, Shell = function() end })
ok(tabs[rep] and tabs[favor], "the mode buttons become EUI tabs")
ok(not buttons[rep] and not buttons[favor], "not EUI buttons")
eq(selection[rep], true, "the current mode shows selected")
eq(selection[favor], false)
eq(rep.selectionMark.shown, false, "the EUI underline replaces the accent mark")
env.Fire(favor, "OnClick")
eq(selection[favor], true, "selection follows a mode change")
eq(selection[rep], false)
eq(favor.selectionMark.shown, false, "and the accent mark stays hidden")
eq(rep.label, rep.Text, "the window button label is the button's own font string")
rep:SetActive(false); rep:SetActive(true)
eq(rep.label.alpha, 0, "SetActive keeps the Blizzard label hidden on a skinned tab")

_G.EllesmereUI = nil
env.Restore()
