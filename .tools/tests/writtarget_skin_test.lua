local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/ListWindow.lua")
local UI = ns.UI
local createButton = UI.Style.Button
UI.Style.Button = function(...)
    local button = createButton(...)
    local label = button:CreateFontString(nil, "OVERLAY")
    button.GetFontString = function() return label end
    return button
end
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

local function TargetBox()
    for _, f in ipairs(env.frames) do
        if f.kind == "EditBox" and f.maxLetters == 64 then return f end
    end
end
local function Edges(box)
    local out = {}
    for _, c in ipairs(box.children) do
        if c.kind == "Texture" and c.layer == "BORDER" and c.colorTexture then out[#out + 1] = c end
    end
    return out
end

spec.launcher.onClick()
local box = TargetBox()
ok(box ~= nil, "opening the planner builds its target box")
eq(#Edges(box), 4, "the target box draws its own border")
for _, e in ipairs(Edges(box)) do eq(e.shown, true, "an unskinned target box keeps its border") end
local skinned
register({ EditBox = function(f) if f == box then skinned = true end end, Button = function() end,
    CloseButton = function() end, Shell = function() end })
ok(skinned, "the target box takes the EUI edit box skin")
for _, e in ipairs(Edges(box)) do eq(e.shown, false, "the EUI edit box replaces the target box border") end

_G.EllesmereUI = nil
env.Restore()
