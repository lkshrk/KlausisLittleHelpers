local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "EmptyState" }) do addon("Core/UI/" .. f .. ".lua") end
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end

local e = ns.UI.EmptyState(UIParent)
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
eq(e.detail, nil, "no text: no detail line is made")
e:Fit(600)
e:Set({ heading = "Needs an addon.", text = string.rep("A plain sentence. ", 8) })
ok(e.detail:IsShown()); eq(e.detail:GetWidth(), 420, "the explanation keeps a readable width"); eq(e.detail.justifyH, "CENTER")
eq(anchor(e.detail, "TOP")[2], e.heading, "under the heading")
eq(e.height, e.heading:GetStringHeight() + 8 + e.detail:GetStringHeight(), "the frame spans heading and text")
e:Fit(300)
eq(e.detail:GetWidth(), 300, "a narrow body narrows it"); eq(e.height, e.heading:GetStringHeight() + 8 + e.detail:GetStringHeight(), "and the height follows")
e:Set({ heading = "Done." })
eq(e.detail:IsShown(), false, "a later heading alone hides it"); eq(e.height, e.heading:GetStringHeight())
local narrow = ns.UI.EmptyState(UIParent)
narrow:Set({ heading = string.rep("A long heading. ", 6) })
local wide = narrow.height
narrow:Fit(100)
ok(narrow.height > wide, "a narrower heading wraps"); eq(narrow.height, narrow.heading:GetStringHeight(), "and the height follows without a detail line")
env.Restore()
