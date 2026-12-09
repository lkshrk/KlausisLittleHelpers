local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/UI/Palette.lua")
local UI = ns.UI
local SHARED = { PAD = 14, GROUP_GAP = 10, ROW_GAP = 4, BOTTOM = 10, LABEL_X = 10, HEADER_H = 26, STATUS_ICON = 14, SMALL_ICON = 12 }
local n = 0
for k, v in pairs(UI.Layout) do n = n + 1; eq(v, SHARED[k], "UI.Layout." .. k) end
eq(n, 8, "UI.Layout holds exactly the eight shared keys")

local tex = UIParent:CreateTexture(nil, "ARTWORK")
UI.PaintRule(tex)
local r, g, b, a = UI.RuleColor()
eq(tex.colorTexture[1], r); eq(tex.colorTexture[2], g); eq(tex.colorTexture[3], b); eq(tex.colorTexture[4], a, "the rule in UI.RuleColor")

addon("Features/RepFinder/UI/Style.lua")
local Lay = ns.RepFinder.UI.Layout
for k, v in pairs(SHARED) do eq(Lay[k], v, "R.UI.Layout." .. k .. " copies UI.Layout") end
eq(Lay.WIDTH, 800, "the Rep Finder keeps its own fields")
eq(ns.RepFinder.UI.Style.PaintRule, UI.PaintRule, "the Rep Finder paints rules through UI.PaintRule")
env.Restore()
