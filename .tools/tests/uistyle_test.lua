local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
_G.EllesmereUI = { RegisterSkin = function(_, callback) register = callback end }
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/UI/Style.lua")
local S = ns.UI.Style
local r, g, b = S.Color("gold"); eq(r, 1); eq(g, 0.82); eq(b, 0)
eq(select(2, S.DifficultyColor(false)), 0.82)
local wr, wg, wb = ns.UI.Hex("#ff8700")
local sr, sg, sb = S.Color("warn"); eq(sr, wr); eq(sg, wg); eq(sb, wb)
local wfs = S.Text(UIParent, "body", "warn")
eq(wfs.textColor[1], wr); eq(wfs.textColor[2], wg); eq(wfs.textColor[3], wb)
local btn = S.Button(UIParent, { text = "Refresh", width = 72 })
eq(btn.template, "UIPanelButtonTemplate"); eq(btn.width, 72); eq(btn.height, 22)
local normalFont, highlightFont, disableFont = {}, {}, {}
_G.GameFontNormal, _G.GameFontHighlight, _G.GameFontDisable = normalFont, highlightFont, disableFont
local stretch = S.Button(UIParent, { text = "Factions", template = "UIMenuButtonStretchTemplate" })
eq(stretch.fontObject, highlightFont, "a button label is body white, not the gold label font")
eq(stretch.highlightFontObject, highlightFont, "and keeps that font while hovered")
eq(stretch.disabledFontObject, disableFont, "every button template uses the shared disabled font")
local made = {}
_G.CreateFont = function(name)
    local font = { name = name, CopyFontObject = function(self, from) self.from = from end,
        GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end, SetFont = function(self, path) self.path = path end }
    made[#made + 1] = font
    _G[name] = font
    return font
end
local owned = S.Button(UIParent, { text = "Owned", template = "UIMenuButtonStretchTemplate" })
eq(#made, 2, "the client's CreateFont gives the buttons two font objects of their own")
eq(owned.fontObject, _G.KLHButtonFont, "the label uses the owned font object"); eq(owned.fontObject.from, highlightFont, "copied from body white")
eq(owned.highlightFontObject, _G.KLHButtonFont); eq(owned.disabledFontObject.from, disableFont)
S.Button(UIParent, { text = "Again", template = "UIMenuButtonStretchTemplate" })
eq(#made, 2, "made once, shared by every button")
local buttonFont = _G.KLHButtonFont
_G.CreateFont, _G.KLHButtonFont, _G.KLHButtonDisabledFont = nil, nil, nil
_G.GameFontNormal, _G.GameFontHighlight, _G.GameFontDisable = nil, nil, nil
eq(ns.RepFinder.UI.Style.Text, S.Text); eq(ns.RepFinder.UI.Style.SEP, " \194\183 ")
eq(S.Font, nil, "no public font object entry point"); eq(S.SetFont, nil); eq(S.SetTextStyle, nil)
local originalAccent = ns.UI.Accent
ns.UI.Accent = function() return 0.3, 0.4, 0.5 end
eq(select(2, S.Color("accent")), 0.4, "accent resolves dynamically")
ns.UI.Accent = function() return 0.6, 0.7, 0.8 end
eq(select(2, S.Color("accent")), 0.7, "accent is not cached")
ns.UI.Accent = originalAccent
local EXPECT = { title = { "GameFontNormalHuge", 20, 0.82 }, heading = { "GameFontNormalLarge", 16, 0.82 }, body = { "GameFontHighlight", 12, 1 },
    small = { "GameFontHighlightSmall", 10, 1 }, count = { "NumberFontNormal", 14, 1 } }
for role, want in pairs(EXPECT) do
    eq(S.ROLES[role][1], want[1], role .. " font object")
    local fs = S.Text(UIParent, role)
    eq(fs.font[2], want[2], role .. " fallback size"); eq(fs.textColor[2], want[3], role .. " default colour")
end
do
    local swapped, saved, locale = {}, _G.STANDARD_TEXT_FONT, _G.GetLocale
    _G.STANDARD_TEXT_FONT = "Fonts\\Swapped.ttf"
    local skinFont = ns.UI.ThemeFont
    ns.UI.ThemeFont = function(fs) swapped[fs] = true end
    local plain = S.Text(UIParent, "plain")
    eq(plain.font[1], "Fonts\\FRIZQT__.TTF", "plain keeps the game's font when an addon replaces it"); eq(plain.font[2], 12); eq(swapped[plain], nil, "and is not themed")
    _G.GetLocale = function() return "ruRU" end
    eq(S.Text(UIParent, "plain").font[1], "Fonts\\Swapped.ttf", "another script takes the client's choice")
    ns.UI.ThemeFont, _G.STANDARD_TEXT_FONT, _G.GetLocale = skinFont, saved, locale
end
local title = S.Text(UIParent, "title")
eq(title.layer, "OVERLAY"); eq(title.justifyH, "LEFT")
local body = S.Text(UIParent, "body", nil, "ARTWORK")
eq(body.layer, "ARTWORK"); eq(body.font[2], 12); eq(body.textColor[1], 1)
local native = {}; _G.GameFontHighlightSmall = native
local small = S.Text(UIParent, "small")
eq(small.fontObject, native, "native small font")
_G.DISABLED_FONT_COLOR = { r = 0.2, g = 0.3, b = 0.4 }
S.SetText(small, "small", "grey"); eq(small.textColor[1], 0.2, "colour argument")
eq(S.SetText(body, "heading", "red"), body, "SetText returns the string"); eq(body.font[2], 16); eq(body.textColor[2], 0.1)
ok(not pcall(S.Text, UIParent, "caption"), "an unknown role is refused")
ok(not pcall(S.Text, UIParent, "body", "purple"), "an unknown colour is refused")
_G.ITEM_QUALITY_COLORS = { [3] = { r = 0, g = 0.44, b = 0.87 } }
eq(select(3, S.QualityColor(3)), 0.87, "quality colour"); eq(select(3, S.QualityColor(9)), 1, "unknown quality is white")
eq(select(2, S.QualityColor(false)), 1, "no quality is white")
eq(select(4, S.QualityColor(3)), true, "a known quality says so"); eq(select(4, S.QualityColor(9)), false, "an unknown one does not")
_G.issecretvalue = function(v) return v == 3 end
eq(select(3, S.QualityColor(3)), 1, "a secret quality is white"); eq(select(4, S.QualityColor(3)), false)
_G.issecretvalue = nil
_G.ITEM_QUALITY_COLORS = nil
local accent = S.Text(UIParent, "body", "accent")
local restyled = S.Text(UIParent, "body", "accent")
S.SetText(restyled, "body", "red")
register({ GetAccentColor = function() return 0.21, 0.43, 0.65 end, GetFont = function() return "Fonts\\EUI.TTF" end })
eq(buttonFont.path, "Fonts\\EUI.TTF", "the owned button font takes EUI's font, so a state change keeps it")
eq(accent.textColor[1], 0.21, "existing accent text follows late skin")
eq(accent.textColor[2], 0.43, "existing accent text updates all channels")
eq(restyled.textColor[1], 1, "restyled text keeps its non-accent color")
eq(restyled.textColor[2], 0.1, "restyled text is not overwritten by late skin")
_G.EllesmereUI = nil
_G.GameFontHighlightSmall = nil; _G.DISABLED_FONT_COLOR = nil
env.Restore()
