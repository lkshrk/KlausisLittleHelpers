local F = assert(loadfile(".tools/tests/frames.lua"))()
F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "ScrollBar", "ScrollList" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI

local setups, inits, wrongKind, made = { row = 0, head = 0 }, 0, 0, {}
local function Kind(kind, frameType, extent)
    return {
        frameType = frameType, extent = extent,
        setup = function(frame)
            setups[kind] = setups[kind] + 1
            frame.setupCount = (frame.setupCount or 0) + 1
            frame.kind = kind
            made[#made + 1] = frame
        end,
        init = function(frame, data)
            inits = inits + 1
            if frame.kind ~= data.kind then wrongKind = wrongKind + 1 end
            frame.shownId = data.id
        end,
    }
end

local list = UI.ScrollList(UIParent, 400, 300, { kinds = { row = Kind("row", "Button", 22), head = Kind("head", "Frame", 26) } })
list.bar:SetHeight(300)
ok(list.box and list.bar, "box and bar exposed")
eq(list.box:GetWidth(), 400 - UI.ScrollBar.WIDTH, "rows leave the bar strip")
eq(list:ContentWidth(), 400 - UI.ScrollBar.WIDTH)
eq(list:Count(), 0)

local function Items(n, tag)
    local out = {}
    for i = 1, n do out[i] = { kind = i % 10 == 1 and "head" or "row", id = i, tag = tag } end
    return out
end

local function Shown()
    local out = {}
    list:ForEachFrame(function(frame, data) out[#out + 1] = { frame = frame, data = data } end)
    return out
end

local function OnlyShownVisible(label)
    local live = {}
    for _, s in ipairs(Shown()) do live[s.frame] = true end
    for _, frame in ipairs(made) do
        if live[frame] then
            ok(frame:IsShown(), label .. ": a listed frame is shown")
        else
            ok(not frame:IsShown(), label .. ": a released frame is hidden")
            eq(frame.klhListData, nil, label .. ": a released frame drops its item")
        end
    end
end

list:SetItems(Items(5))
ok(not list.bar:IsShown(), "bar hidden when everything fits")
eq(#Shown(), 5)

local items = Items(1000)
list:SetItems(items)
eq(list:Count(), 1000)
ok(list.bar:IsShown(), "bar shown when the list scrolls")
eq(list.box:GetScrollPercentage(), 0)
local first = Shown()
eq(first[1].data, items[1], "starts at the first item")
for _, s in ipairs(first) do eq(s.frame.shownId, s.data.id, "frame shows its own item") end

local maxSeen = { row = 0, head = 0 }
for step = 0, 100 do
    list.box:SetScrollPercentage(step / 100)
    local seen = { row = 0, head = 0 }
    for _, s in ipairs(Shown()) do seen[s.data.kind] = seen[s.data.kind] + 1 end
    for kind, n in pairs(seen) do maxSeen[kind] = math.max(maxSeen[kind], n) end
end
local rowCap = math.ceil(300 / 22) + 1
ok(maxSeen.head <= 2, "at most two headers are ever in view")
ok(setups.row <= maxSeen.row + 1, "row frames stay within what is in view at once: " .. setups.row)
ok(setups.head <= maxSeen.head + 1, "header frames stay within what is in view at once: " .. setups.head)
eq(wrongKind, 0, "a frame only ever shows items of its own kind")

list.box:SetScrollPercentage(0.5)
local mid = Shown()
ok(#mid > 0 and #mid <= rowCap + 1, "only what fits is shown")
local lo, hi = math.huge, 0
for _, s in ipairs(mid) do
    eq(s.frame.shownId, s.data.id, "init got the frame's own item after a scroll")
    eq(s.frame.setupCount, 1, "setup runs once per frame")
    lo, hi = math.min(lo, s.data.id), math.max(hi, s.data.id)
end
ok(lo >= 480 and hi <= 520, "the middle of the list is shown: " .. lo .. "-" .. hi)
eq(hi - lo + 1, #mid, "a contiguous run")
OnlyShownVisible("after a scroll")
local host = mid[1].frame:GetParent()
eq(host:GetParent(), list.box:GetScrollTarget(), "hosts live on the box's scroll target")

local before = inits
list:ForEachFrame(function() end)
eq(inits, before, "ForEachFrame does not initialise")

local topId = Shown()[1].data.id
list:SetItems(Items(1000, "b"), { keep = true })
eq(list.box:GetScrollPercentage(), 0.5, "keep holds the scroll position")
for _, s in ipairs(Shown()) do eq(s.data.tag, "b", "kept list shows the new items") end
list:SetItems(Items(600, "s"), { keep = true })
eq(Shown()[1].data.id, topId, "a shorter list keeps the pixel offset, so the same item stays on top")
list:SetItems(Items(400, "t"), { keep = true })
eq(list.box:GetScrollPercentage(), 1, "a list too short for the old offset clamps to the end")
local tail = Shown()
eq(tail[#tail].data.id, 400, "the last item is in view")
list:SetItems(Items(5, "f"), { keep = true })
eq(list.box:GetScrollPercentage(), 0, "a list that fits goes to the top even with keep")
eq(#Shown(), 5)
list.box:SetScrollPercentage(0.5)
list:SetItems(Items(1000, "c"))
eq(list.box:GetScrollPercentage(), 0, "new items start at the top")
eq(Shown()[1].data.id, 1)

list.box:SetScrollPercentage(1)
list:SetItems(Items(3))
eq(list.box:GetScrollPercentage(), 0)
ok(not list.bar:IsShown(), "bar hidden again once everything fits")
OnlyShownVisible("after a short list")

ok(list.bar.mouseWheel, "bar takes the wheel")
list:SetItems(items)
list.bar.scripts.OnMouseWheel(list.bar, -1)
ok(list.box:GetScrollPercentage() > 0, "wheel on the bar scrolls the list")

list:SetRowWidth(500)
eq(list:GetWidth(), 500)
eq(list:ContentWidth(), 500 - UI.ScrollBar.WIDTH)

local count = list:Count()
local bad, why = pcall(list.SetItems, list, { { kind = "row" }, { kind = "nope" } })
ok(not bad and tostring(why):find("unknown kind nope", 1, true), "an unknown kind is an error")
eq(list:Count(), count, "the box keeps its items when SetItems rejects the list")
ok(not pcall(UI.ScrollList, UIParent, 100, 100, { kinds = { row = { extent = 22 } } }), "a kind needs setup and init")

local view = _G.CreateScrollBoxListLinearView()
ok(not pcall(function()
    local box = CreateFrame("Frame", nil, UIParent, "WowScrollBoxList")
    box:Init(view)
    box:SetDataProvider(_G.CreateDataProvider({ 1 }))
end), "the stub rejects a data provider before the element factory, like the real box")

do
    local refill = Items(1000, "r")
    list:SetItems(refill)
    list.box:SetScrollPercentage(0.5)
    local prior, setupsBefore, pct = Shown(), setups.row + setups.head, list.box:GetScrollPercentage()
    local same = {}
    for i, item in ipairs(refill) do same[i] = i == prior[1].data.id and { kind = item.kind, id = item.id, tag = "new" } or item end
    local initsBefore = inits
    ok(list:Refill(same), "a list of the same kinds refills in place")
    local after = Shown()
    eq(#after, #prior)
    for i, s in ipairs(after) do ok(s.frame == prior[i].frame, "a frame in view keeps its item slot") end
    eq(after[1].data.tag, "new", "the stored item takes the new fields"); eq(after[1].frame.shownId, prior[1].data.id)
    eq(inits - initsBefore, #after, "only the frames in view are re-inited")
    eq(setups.row + setups.head, setupsBefore, "no frame is built"); eq(list.box:GetScrollPercentage(), pct, "and the place is kept")
    local swapped = {}
    for i, item in ipairs(refill) do swapped[i] = item end
    swapped[1], swapped[2] = refill[2], refill[1]
    ok(list:Refill(swapped) == (refill[1].kind == refill[2].kind), "a swap of two items refills only when their kinds match")
    local wrong = {}
    for i, item in ipairs(refill) do wrong[i] = { kind = item.kind == "row" and "head" or "row", id = item.id } end
    eq(list:Refill(wrong), false, "a kind change is refused")
    eq(list:Refill(Items(999)), false, "a count change is refused")
    eq(Shown()[1].data.tag, "new", "and a refused refill changes nothing")

    local aliased = {}
    for i = 1, 1000 do aliased[i] = { kind = refill[i].kind, id = refill[i].id } end
    list:SetItems(aliased)
    local rows = {}
    for i, item in ipairs(aliased) do if item.kind == "row" then rows[#rows + 1] = i end end
    local moved = {}
    for i, item in ipairs(aliased) do moved[i] = item end
    moved[rows[1]], moved[rows[2]] = aliased[rows[2]], aliased[rows[1]]
    local a, b = aliased[rows[1]].id, aliased[rows[2]].id
    ok(list:Refill(moved), "items moved between slots refill")
    local dp = list.box:GetDataProvider()
    eq(dp:Find(rows[1]).id, b, "the first slot takes the moved item's fields"); eq(dp:Find(rows[2]).id, a, "and the second the other's, not a copy of itself")

    list:SetListHeight(150)
    eq(list:GetHeight(), 150); eq(list.box:GetHeight(), 150, "the box follows the list height")
    list:SetItems(Items(3))
    list:SetListHeight(300)
    ok(not list.bar:IsShown(), "the bar updates with the height")
    list:SetItems(Items(1000))
    list:SetListHeight(20)
    ok(list.bar:IsShown(), "and shows once the list no longer fits")
    list:SetListHeight(300)
end
