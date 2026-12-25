local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ZoneHeader" }) do addon("Core/UI/" .. f .. ".lua") end
local saved = { NORMAL_FONT_COLOR = rawget(_G, "NORMAL_FONT_COLOR") }
_G.NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
local function near(a, b, msg) ok(math.abs(a - b) < 1e-3, (msg or "") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local function anchor(f, point) for _, pt in ipairs(f.points) do if pt[1] == point then return pt end end end
local grey = { ns.UI.Style.Color("grey") }

local toggled
local zone = ns.UI.ZoneHeader(UIParent, function(key, on) toggled = { key, on } end)
eq(zone.height, 26); eq(zone.plain, nil, "no fill band"); eq(zone.edge, nil, "no border")
eq(zone.rule.shown, true, "a 1 px rule under it"); eq(zone.rule.height, 1)
local line = ns.UI.Palette.line
near(zone.rule.colorTexture[1], line[1], "the rule in the palette line"); near(zone.rule.colorTexture[4], 1)
local hover
for _, c in ipairs(zone.children) do if c.layer == "HIGHLIGHT" then hover = c end end
ok(hover and hover.colorTexture and math.abs(hover.colorTexture[4] - ns.UI.HOVER_ALPHA) < 1e-6, "the shared hover wash on a header")
zone:Set("zone:Felwood", "Felwood", nil, false)
eq(zone.label.text, "Felwood"); eq(zone.label.textColor[2], 0.82, "zone name in gold"); eq(zone.count.text, "")
eq(zone.glyph, nil, "no +/- text glyph, it read like the n/a dash")
eq(zone.fold.shown, true); eq(zone.fold.iconName, "foldOpen"); eq(zone.fold.file, "Interface\\AddOns\\KlausisLittleHelpers\\Media\\chevron-down.png", "the arrow points down when open")
eq(anchor(zone.fold, "RIGHT")[2], zone, "the fold sits at the right edge")
env.Fire(zone, "OnClick"); eq(toggled[1], "zone:Felwood"); eq(toggled[2], true, "a click asks to collapse")
zone:Set("later", "Not available yet", 3, true); eq(zone.count.text, "3")
near(zone.count.textColor[1], grey[1], "count grey"); near(zone.count.textColor[2], grey[2])
eq(zone.fold.iconName, "foldClosed"); eq(zone.fold.file, "Interface\\AddOns\\KlausisLittleHelpers\\Media\\step-next.png", "and right when collapsed")
env.Fire(zone, "OnClick"); eq(toggled[2], false)
toggled = nil
zone:SetLocked(true)
eq(zone.enabled, false, "a locked header is disabled"); eq(zone.fold.shown, false, "and has no fold arrow")
env.Fire(zone, "OnClick"); eq(toggled, nil, "a locked header click does nothing")
zone:SetLocked(false); eq(zone.enabled, true, "headers unlock"); eq(zone.fold.shown, true)
eq(zone.status.shown, false, "no status icon until one is set")
zone:Set("r:5", "Honored", 2, false); zone:SetStatus("lockQuest")
eq(zone.status.shown, true); eq(zone.status.iconName, "lockQuest"); eq(zone.status.file, "Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
eq(zone.status.width, 14); eq(zone.status.height, 14, "a 14 px status icon")
local stp = anchor(zone.status, "LEFT"); eq(stp[2], zone.count); eq(stp[3], "RIGHT"); eq(stp[4], 6, "6 px after the count")
zone:SetStatus("done"); eq(zone.status.iconName, "done"); eq(zone.status.file, "Interface\\RaidFrame\\ReadyCheck-Ready", "the done check fallback")
env.atlases["achievementcompare-GreenCheckmark"] = {}
zone:SetStatus("done"); eq(zone.status.width, 9); eq(zone.status.height, 11, "the done check at its own size")
env.atlases["achievementcompare-GreenCheckmark"] = nil
zone:SetStatus(nil); eq(zone.status.shown, false, "a nil status hides it")

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Theme.lua")
local earlyHeader = ns.UI.ZoneHeader(UIParent, nil)
local panels = {}
register({ Panel = function(f) panels[f] = true end, Button = function() end, GetAccentColor = function() return 0.2, 0.4, 0.8 end })
local lateHeader = ns.UI.ZoneHeader(UIParent, nil)
for _, h in ipairs({ earlyHeader, lateHeader }) do
    eq(h.rule.shown, true, "the accent rule in EUI"); near(h.rule.colorTexture[1], 0.2, "rule in the accent"); near(h.rule.colorTexture[4], ns.UI.RULE_ALPHA)
    eq(panels[h], nil, "headers are not themed as panels")
    h:Set("k", "Kind", 2, true); eq(h.fold.shown, true, "the fold arrow in EUI")
    eq(h.fold.file, "Interface\\AddOns\\KlausisLittleHelpers\\Media\\step-next.png", "our right arrow when collapsed")
    h:Set("k", "Kind", 2, false); eq(h.fold.file, "Interface\\AddOns\\KlausisLittleHelpers\\Media\\chevron-down.png", "and its down arrow when open")
end
_G.EllesmereUI = nil

for k, v in pairs(saved) do _G[k] = v end
env.Restore()
