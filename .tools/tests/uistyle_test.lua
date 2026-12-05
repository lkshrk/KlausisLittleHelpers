local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
_G.EllesmereUI = { RegisterSkin = function(_, callback) register = callback end }
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/UI/Style.lua")
local S = ns.UI.Style
local r, g, b = S.Color("gold"); eq(r, 1); eq(g, 0.82); eq(b, 0)
eq(select(2, S.DifficultyColor(false)), 0.82)
local btn = S.Button(UIParent, { text = "Refresh", width = 72 })
eq(btn.template, "UIPanelButtonTemplate"); eq(btn.width, 72); eq(btn.height, 22)
local normalFont, highlightFont, disableFont = {}, {}, {}
_G.GameFontNormal, _G.GameFontHighlight, _G.GameFontDisable = normalFont, highlightFont, disableFont
local stretch = S.Button(UIParent, { text = "Factions", template = "UIMenuButtonStretchTemplate" })
eq(stretch.fontObject, normalFont, "every button template uses the shared label font")
eq(stretch.highlightFontObject, highlightFont, "every button template uses the shared pressed font")
eq(stretch.disabledFontObject, disableFont, "every button template uses the shared disabled font")
_G.GameFontNormal, _G.GameFontHighlight, _G.GameFontDisable = nil, nil, nil
eq(ns.RepFinder.UI.Style.Font, S.Font); eq(ns.RepFinder.UI.Style.SEP, " \194\183 ")
local originalAccent = ns.UI.Accent
ns.UI.Accent = function() return 0.3, 0.4, 0.5 end
eq(select(2, S.Color("accent")), 0.4, "accent resolves dynamically")
ns.UI.Accent = function() return 0.6, 0.7, 0.8 end
eq(select(2, S.Color("accent")), 0.7, "accent is not cached")
ns.UI.Accent = originalAccent
local title = S.Text(UIParent, "title")
eq(title.font[2], 20, "title fallback size")
eq(title.textColor[1], 1); eq(title.textColor[2], 0.82)
local body = S.Text(UIParent, "body", "ARTWORK")
eq(body.layer, "ARTWORK"); eq(body.font[2], 12); eq(body.textColor[1], 1)
local native = {}; _G.GameFontHighlightSmall = native
local caption = S.Text(UIParent, "caption")
eq(caption.fontObject, native, "native caption font")
_G.DISABLED_FONT_COLOR = { r = 0.2, g = 0.3, b = 0.4 }
S.SetTextStyle(caption, "muted"); eq(caption.textColor[1], 0.2)
local fallback = S.Text(UIParent, "unknown"); eq(fallback.font[2], 12)
local addonBody = S.Text(UIParent, "addon-body"); eq(addonBody.font[2], 12)
local addonCaption = S.Text(UIParent, "addon-caption"); eq(addonCaption.fontObject, native)
S.SetTextStyle(body, "body", "GameFontNormalLarge", "red"); eq(body.font[2], 16); eq(body.textColor[2], 0.1)
local accent = S.Font(UIParent, "GameFontHighlight", "accent")
local restyled = S.Font(UIParent, "GameFontHighlight", "accent")
S.SetFont(restyled, "GameFontHighlight", "red")
register({ GetAccentColor = function() return 0.21, 0.43, 0.65 end })
eq(accent.textColor[1], 0.21, "existing accent text follows late skin")
eq(accent.textColor[2], 0.43, "existing accent text updates all channels")
eq(restyled.textColor[1], 1, "restyled text keeps its non-accent color")
eq(restyled.textColor[2], 0.1, "restyled text is not overwritten by late skin")
_G.EllesmereUI = nil
_G.GameFontHighlightSmall = nil; _G.DISABLED_FONT_COLOR = nil
env.Restore()
