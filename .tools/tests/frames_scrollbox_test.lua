local F = assert(loadfile(".tools/tests/frames.lua"))()
F.Install()
local G = _G

local function List(n)
    local t = {}
    for i = 1, n do t[i] = { id = i } end
    return t
end

local box = CreateFrame("Frame", nil, UIParent, "WowScrollBoxList")
local bar = CreateFrame("Frame", nil, UIParent)
function bar:Init(visible, pan) self.inited = { visible, pan } end
local view = G.CreateScrollBoxListGridView(5, 0, 0, 0, 0, 2, 2)
local seen = {}
view:SetElementInitializer("Button", function(frame, element)
    seen[#seen + 1] = element.id
    frame.id = element.id
end)
ok(not pcall(view.SetElementExtent, view, 32), "grid views reject SetElementExtent")
view:SetElementSize(32, 32)
eq(view.elementSize[1], 32, "element size")
G.ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
ok(bar.inited and bar.inited[1] == 0, "the binder initializes the bar; no rows = 0 visible")
ok(not pcall(G.ScrollUtil.InitScrollBoxListWithScrollBar, CreateFrame("Frame", nil, UIParent, "WowScrollBoxList"), CreateFrame("Frame", nil, UIParent), view), "a plain bar frame fails")
ok(not box:HasScrollableExtent(), "nothing to scroll while empty")

local dp = G.CreateDataProvider(List(30))
eq(dp:GetSize(), 30, "size")
eq(dp:Find(7).id, 7, "find")
box:SetDataProvider(dp)
eq(#seen, 20, "initialized " .. #seen)
for i = 1, 20 do ok(seen[i] == i, "element " .. i) end

local frames = 0
box:ForEachFrame(function(frame, element)
    frames = frames + 1
    ok(frame.id == element.id and frame.template == "Button", "frame")
end)
eq(frames, 20, "frames " .. frames)
eq(box:GetDataProvider(), dp, "provider")

seen = {}
box:SetDataProvider(G.CreateDataProvider(List(3)))
eq(#seen, 3, "reinit " .. #seen)
frames = 0
box:ForEachFrame(function() frames = frames + 1 end)
eq(frames, 3, "frames after shrink " .. frames)

box:SetDataProvider(dp)
local got
box:RegisterCallback(G.ScrollBoxListMixin.Event.OnScroll, function(owner, pct) got = { owner, pct } end, "me")
box:SetScrollPercentage(0.5)
eq(box:GetScrollPercentage(), 0.5, "percentage")
ok(got and got[1] == "me" and got[2] == 0.5, "OnScroll")
eq(box:GetVisibleExtentPercentage(), 4 / 6, "extent")
ok(box:HasScrollableExtent(), "scrollable")
box:SetScrollPercentage(0)
box:OnMouseWheel(-1)
eq(box:GetScrollPercentage(), 0.5, "wheel down one row of two")
box:OnMouseWheel(1)
eq(box:GetScrollPercentage(), 0, "wheel up")

box:ScrollToElementDataIndex(30)
eq(box:GetScrollPercentage(), 1, "scroll to end")
box:SetDataProvider(dp, true)
eq(box:GetScrollPercentage(), 1, "retained")
box:SetDataProvider(dp)
eq(box:GetScrollPercentage(), 0, "reset")
