local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
for _, f in ipairs({ "Style", "EmptyState" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local R = ns.RepFinder
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end

local e = R.UI.EmptyState(UIParent)
eq(e.shown, false, "hidden until set")
e:Set({ icon = "Interface\\Icons\\X", heading = "All quests completed." })
eq(e.icon.file, "Interface\\Icons\\X"); eq(e.icon.width, 48); eq(e.icon.desaturated, true); eq(e.icon.alpha, ns.UI.DISABLED_ALPHA, "faded on the shared alpha scale")
eq(e.heading.text, "All quests completed."); eq(e.heading.textColor[2], 0.82, "the heading is gold"); eq(e.heading.justifyH, "CENTER")
eq(e.line, nil, "a heading only: no line"); eq(e.clock, nil, "and no clock")
eq(e.height, 48 + 8 + e.heading:GetStringHeight(), "icon and heading only")
eq(anchor(e.heading, "TOP")[2], e.icon)
e:Set({ heading = "No reputation quests in WoW Forever." })
eq(e.icon.shown, false); eq(anchor(e.heading, "TOP")[2], e, "no icon: the heading at the top")
eq(e.height, e.heading:GetStringHeight())
env.Restore()
