local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local function FontObject(path, size, flags)
    return { GetFont = function() return path, size, flags end }
end
local objects = { GameFontNormalLarge = FontObject("Fonts\\FRIZQT__.TTF", 16, "OUTLINE"),
    GameFontHighlight = FontObject("Fonts\\FRIZQT__.TTF", 12, ""), GameFontHighlightSmall = FontObject("Fonts\\FRIZQT__.TTF", 10, ""),
    GameFontNormalHuge = FontObject("Fonts\\FRIZQT__.TTF", 20, "") }
local saved = {}
for name, obj in pairs(objects) do
    saved[name] = rawget(_G, name)
    _G[name] = obj
end
local function Load()
    addon("Core/UI.lua"); addon("Core/Theme.lua")
    for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
end
local function font(fs) return { fs:GetFont() } end
local function near(a, b, msg) ok(math.abs((a or -1) - b) < 1e-6, (msg or "near") .. ": " .. tostring(a) .. " vs " .. tostring(b)) end

Load()
local plain = ns.UI.Style.Text(UIParent, "heading")
eq(plain.font, nil, "without EUI a styled string keeps its font object, untouched")
for size, name in pairs({ [10] = "GameFontHighlightSmall", [12] = "GameFontHighlight", [16] = "GameFontNormalLarge", [20] = "GameFontNormalHuge" }) do
    local fs = ns.UI.Font(UIParent, size, 1, 1, 1)
    eq(fs.fontObject, objects[name], "UI.Font " .. size .. " uses " .. name)
    eq(font(fs)[2], size, "at exactly that size")
    eq(ns.UI.FontObject(size), objects[name])
end
eq(ns.UI.Font(UIParent).fontObject, objects.GameFontHighlight, "no size is body")
for _, size in ipairs({ 9, 11, 13, 13.5, 14, 15, 15.5, 18 }) do
    ok(not pcall(ns.UI.Font, UIParent, size), "size " .. size .. " off the scale is refused")
    ok(not pcall(ns.UI.FontObject, size), "and has no font object")
end
_G.GameFontNormalHuge = nil
local raw = ns.UI.Font(UIParent, 20, 1, 1, 1)
eq(raw.font[2], 20, "without the font object a scale size falls back to the path at that size")
_G.GameFontNormalHuge = objects.GameFontNormalHuge

ns = { Data = {} }
local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
Load()
local UI = ns.UI
local early = UI.Style.Text(UIParent, "heading")
early:SetJustifyH("CENTER")
early:SetTextColor(0.3, 0.4, 0.5)
local sized = UI.Font(UIParent, 12, 0.9, 0.1, 0.2)
_G.GameFontNormalHuge = nil
local pathOnly = UI.Font(UIParent, 20, 1, 1, 1)
_G.GameFontNormalHuge = objects.GameFontNormalHuge
eq(early.font, nil, "before the theme registers nothing is re-fonted")

local fontPath = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway.ttf"
local S = { GetFont = function() return fontPath, "THICKOUTLINE" end }
register(S)
eq(font(early)[1], fontPath, "a string made before the theme takes EUI's font when it registers")
eq(font(early)[2], 16, "at the size of its font object")
eq(font(early)[3], "OUTLINE", "with its own flags")
eq(early.justifyH, "CENTER", "keeping its justification")
near(early.textColor[1], 0.3, "and a colour set after the font"); near(early.textColor[3], 0.5)
eq(font(sized)[1], fontPath, "a UI.Font string takes EUI's font")
eq(font(sized)[2], 12, "at its own size")
near(sized.textColor[1], 0.9, "keeping its colour")
eq(font(pathOnly)[2], 20, "a string without a font object keeps its own size")

local late = UI.Style.Text(UIParent, "body", "gold")
eq(font(late)[1], fontPath, "a string made while themed takes EUI's font at once")
eq(font(late)[2], 12)
local r, g = UI.Style.Color("gold")
near(late.textColor[1], r, "keeping its role colour"); near(late.textColor[2], g)
UI.Style.SetText(late, "heading", "white")
eq(font(late)[1], fontPath, "restyling a string keeps EUI's font")
eq(font(late)[2], 16, "at the new role's size")

ns = { Data = {} }
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
Load()
local noGetter = ns.UI.Style.Text(UIParent, "heading")
register({})
eq(noGetter.font, nil, "a theme without GetFont leaves the font alone")

for name in pairs(objects) do _G[name] = saved[name] end
_G.EllesmereUI = nil
env.Restore()
