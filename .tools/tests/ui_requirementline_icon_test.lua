local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Section", "RequirementLine" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI

env.atlases["Waypoint-MapPin-Untracked"] = { width = 30, height = 30 }
local line = UI.RequirementLine(UIParent, { width = 300, icon = "mapPin" })
for _, met in ipairs({ true, false }) do
    line:Set("Somewhere", met)
    eq(line.status.atlas, "Waypoint-MapPin-Untracked", "the icon replaces the check and the lock")
    eq(line.status.width, 14); eq(line.status.height, 14, "at the icon size")
    local c = line.text.textColor
    eq(c[1], 1); eq(c[2], 1); eq(c[3], 1, "white text, met or not")
end

env.atlases["Waypoint-MapPin-Untracked"] = nil
local plain = UI.RequirementLine(UIParent, { width = 300, icon = "mapPin" })
plain:Set("Somewhere", false)
eq(plain.status.width, UI.Textures.DOT, "no art draws the plain dot"); eq(plain.status.height, UI.Textures.DOT)

local normal = UI.RequirementLine(UIParent)
normal:Set("x", false)
local rr, rg, rb = UI.Style.Color("red")
local nc = normal.text.textColor
eq(nc[1], rr, "unmet line without icon stays red (r)"); eq(nc[2], rg, "(g)"); eq(nc[3], rb, "(b)")
