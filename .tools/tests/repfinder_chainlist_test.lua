local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
for _, f in ipairs({ "Style", "ChainList" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end

local list = ns.RepFinder.UI.ChainList(UIParent)
local steps = { { name = "One", state = "done" }, { name = "Two", state = "current" }, { name = "Three", state = "todo" } }
eq(list:Update(steps, 300), 54, "18 px per step"); eq(list.height, 54)
local l = list.lines
eq(l[1].mark.shown, true); eq(l[2].mark.shown, false); eq(l[3].mark.shown, false)
eq(l[1].arrow.shown, false); eq(l[2].arrow.shown, true); eq(l[3].arrow.shown, false)
eq(l[1].tag.shown, false); eq(l[2].tag.shown, true); eq(l[3].tag.shown, false)
eq(l[1].alpha, 0.72); eq(l[2].alpha, 1); eq(l[3].alpha, 0.72)
eq(l[2].text, "2. Two")

eq(list:Update({ { name = "Only", state = "current" } }, 300), 18)
eq(l[1].shown, true); eq(l[1].arrow.shown, true); eq(l[1].tag.shown, true)
for i = 2, 3 do
    eq(l[i].shown, false, "line " .. i .. " hidden"); eq(l[i].tag.shown, false); eq(l[i].mark.shown, false); eq(l[i].arrow.shown, false)
end
eq(list:Update({}, 300), 0)
env.Restore()
