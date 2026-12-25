local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "MarkButton" }) do addon("Core/UI/" .. f .. ".lua") end

local function Tip(f)
    env.Fire(f, "OnEnter")
    local t = {}
    for _, l in ipairs(env.tooltip.lines or {}) do t[#t + 1] = l.left end
    env.Fire(f, "OnLeave")
    return table.concat(t, "|")
end
local function Pin(b)
    for _, p in ipairs(b.pin.points) do if p[1] == "LEFT" then return p[4] end end
end

local active, line, count, clicks = false, "Nothing yet.", 0, 0
local b = ns.UI.MarkButton(UIParent, { state = function() return active, line, count end,
    onClick = function() clicks = clicks + 1 end })
eq(b.width, 52); eq(b.template, "UIMenuButtonStretchTemplate")
eq(b.measure.text, "00"); eq(b.measure.shown, false)

b:Refresh()
eq(b:IsEnabled(), false); eq(b.count.text, "0")
eq(Tip(b), "Mark all on the map|Nothing yet.")
env.Fire(b, "OnClick"); eq(clicks, 0, "inactive: a click does nothing")

active, line, count = true, "7 NPCs to mark", 7
b:Refresh()
eq(b.count.text, "7"); eq(b:IsEnabled(), true)
env.Fire(b, "OnClick"); eq(clicks, 1)
eq(Tip(b), "Mark all on the map|7 NPCs to mark")
env.combat = true
eq(Tip(b), "Mark all on the map|7 NPCs to mark|Runs after combat.")
env.combat = false

count = 1; b:Refresh(); local p1 = Pin(b)
count = 99; b:Refresh(); eq(Pin(b), p1, "the pin stays put when the count changes")
eq(b.pressed, nil, "never pressed")
env.Fire(b, "OnClick"); eq(b.pressed, nil)
ok(b.pin:GetParent() ~= b, "the pin lives on a child frame")

local empty = ns.UI.MarkButton(UIParent, { state = function() return false, "", 0 end })
empty:Refresh()
env.tooltip.lines = nil
eq(Tip(empty), "", "no reason line: no tooltip")

env.Restore()
