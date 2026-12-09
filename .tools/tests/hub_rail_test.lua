local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua")
for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
local looks = {}
ns.UI.OnLooksChanged = function(fn) looks[#looks + 1] = fn end
addon("Core/Hub/Contract.lua"); addon("Core/Hub/Hub.lua"); addon("Core/Hub/Rail.lua")
local UI = ns.UI
local L = UI.Layout

local parent = CreateFrame("Frame", nil, UIParent)
parent:SetSize(150, 470)
local selected, running = {}, {}
local rail = ns.Hub.UI.Rail(parent, {
    onSelect = function(id) selected[#selected + 1] = id end,
    onRunning = function(entry) running[#running + 1] = entry end,
})

local function Sec(id, group, title) return { id = id, group = group, title = title } end
local sections = { Sec("today", "go", "Today"), Sec("reputation", "track", "Reputation"), Sec("books", "track", "Books") }
rail:Update(sections, "reputation", { reputation = "31/40" }, {})

local function Size(fs) return select(2, fs:GetFont()) end
local function Grey(fs)
    local r, g, b = UI.Style.Color("grey")
    return fs.textColor[1] == r and fs.textColor[2] == g and fs.textColor[3] == b
end
local function White(fs)
    local r, g, b = UI.Style.Color("white")
    return fs.textColor[1] == r and fs.textColor[2] == g and fs.textColor[3] == b
end
local function At(frame, i)
    local _, _, _, x, y = frame:GetPoint(i or 1)
    return x, y
end
local function Shown(list)
    local out = {}
    for _, f in ipairs(list) do if f:IsShown() then out[#out + 1] = f end end
    return out
end

local labels = Shown(rail.labels)
eq(#labels, 2, "one label per group with sections")
eq(labels[1].text, "Go"); eq(labels[2].text, "Track")
for _, l in ipairs(labels) do
    eq(Size(l), 10, "group label is small"); ok(Grey(l), "group label is grey"); eq((At(l)), L.LABEL_X, "label at LABEL_X")
end
eq(select(2, At(labels[1])), -L.PAD, "first label at -PAD")

local lines = Shown(rail.lines)
eq(#lines, 3, "one line per section")
local labelH = labels[1]:GetStringHeight()
ok(labelH > 0, "the label height is the measured one")
local firstY = select(2, At(lines[1]))
eq(firstY, -(L.PAD + labelH + L.ROW_GAP), "a line ROW_GAP below its label")
eq(select(2, At(labels[2])), firstY - L.HEADER_H - L.GROUP_GAP, "next label GROUP_GAP below the previous group's last line")
eq(select(2, At(lines[2])), select(2, At(labels[2])) - labelH - L.ROW_GAP)
eq(select(2, At(lines[3])), select(2, At(lines[2])) - L.HEADER_H, "lines stack with no gap")

for _, line in ipairs(lines) do
    eq(line.kind, "Button"); eq(line:GetWidth(), 149); eq(line:GetHeight(), L.HEADER_H)
    eq(Size(line.title), 12, "title is body"); ok(White(line.title), "title is white"); eq((At(line.title)), L.LABEL_X)
end
eq(lines[1].title.text, "Today"); eq(lines[2].title.text, "Reputation")
eq(lines[2].count.text, "31/40"); eq(lines[2].count:IsShown(), true)
eq(Size(lines[2].count), 10, "count is small"); ok(Grey(lines[2].count), "count is grey")
eq(lines[2].count.justifyH, "RIGHT")
eq((At(lines[2].count)), -L.LABEL_X, "count LABEL_X from the line edge")
eq(lines[1].count:IsShown(), false, "no count for a nil count")
ok(lines[2].title:GetWidth() + lines[2].count:GetWidth() <= 149 - 2 * L.LABEL_X, "title and count share the line")

local function Wash(line) return line.hl end
local function Is(tex, r, g, b, a)
    local c = tex.colorTexture
    return tex:IsShown() and c and c[1] == r and c[2] == g and c[3] == b and c[4] == a
end
local ar, ag, ab = UI.Accent()
ok(Is(Wash(lines[2]), ar, ag, ab, UI.SELECTED_ALPHA), "the current line shows the accent at SELECTED_ALPHA")
eq(Wash(lines[1]):IsShown(), false, "other lines show no wash")
env.Fire(lines[1], "OnEnter")
ok(Is(Wash(lines[1]), 1, 1, 1, UI.HOVER_ALPHA), "hover shows white at HOVER_ALPHA")
env.Fire(lines[1], "OnLeave")
eq(Wash(lines[1]):IsShown(), false, "leave clears the hover")
env.Fire(lines[2], "OnEnter")
ok(Is(Wash(lines[2]), ar, ag, ab, UI.SELECTED_ALPHA), "hovering the current line keeps the accent (intended: no white wash)")
env.Fire(lines[2], "OnLeave")
ok(Is(Wash(lines[2]), ar, ag, ab, UI.SELECTED_ALPHA), "the current line stays accent after leave")
eq(Wash(lines[1]).layer, "BACKGROUND", "manual wash")

env.Fire(lines[3], "OnClick")
eq(selected[1], "books", "a click selects the section id"); eq(#selected, 1)

UI.Accent = function() return 0.2, 0.4, 0.6 end
for _, fn in ipairs(looks) do fn() end
ok(Is(Wash(lines[2]), 0.2, 0.4, 0.6, UI.SELECTED_ALPHA), "the selection repaints on a looks change")
ok(#looks > 0, "the rail registered for looks changes")

eq(rail.rule:GetWidth(), 1, "the rule is 1 px")
local point = rail.rule.points
local anchors = {}
for _, p in ipairs(point) do anchors[p[1]] = true end
ok(anchors.TOPRIGHT and anchors.BOTTOMRIGHT, "the rule sits at the right edge")
local rr, rg, rb, ra = UI.RuleColor()
local rc = rail.rule.colorTexture
ok(rc and rc[1] == rr and rc[2] == rg and rc[3] == rb and rc[4] == ra, "the rule is painted through PaintRule")

eq(#Shown(rail.runLines), 0, "no running lines with {}")
eq(rail.runHeading:IsShown(), false, "no running heading with {}")

local short = { text = "Farm: 3", section = "helpers" }
local long = { text = "Route: a very long running entry that is cut off", section = "route" }
rail:Update(sections, "reputation", {}, { short, long })
eq(rail.runHeading:IsShown(), true); eq(rail.runHeading.text, "Running")
eq(Size(rail.runHeading), 10); ok(Grey(rail.runHeading))
local runs = Shown(rail.runLines)
eq(#runs, 2)
eq(runs[1].text.text, short.text); eq(runs[2].text.text, long.text)
eq(select(2, At(runs[2])), L.BOTTOM, "the last running line sits BOTTOM above the rail bottom")
eq(select(2, At(runs[1])), L.BOTTOM + L.HEADER_H, "running lines stack with no gap")
eq(select(2, At(rail.runHeading)), L.BOTTOM + 2 * L.HEADER_H + L.ROW_GAP, "the heading ROW_GAP above the first line")
eq(runs[1]:GetWidth(), 149); eq(runs[1]:GetHeight(), L.HEADER_H)

env.Fire(runs[2], "OnClick")
eq(running[1], long, "a click passes the entry")
env.Fire(runs[2], "OnEnter")
eq(env.tooltip.shown, true, "a cut entry shows a tooltip"); eq(env.tooltip.text, long.text, "with the full text")
ok(Is(runs[2].hl, 1, 1, 1, UI.HOVER_ALPHA), "a running line washes on hover")
env.Fire(runs[2], "OnLeave")
eq(env.tooltip.shown, false)
env.Fire(runs[1], "OnEnter")
eq(env.tooltip.shown, false, "an uncut entry shows none")
env.Fire(runs[1], "OnLeave")

rail:Update({ sections[1] }, "today", {}, { short })
eq(#Shown(rail.lines), 1, "fewer sections hide the extra lines")
eq(#Shown(rail.labels), 1, "and the extra labels")
eq(#Shown(rail.runLines), 1, "and the extra running lines")
eq(rail.lines[1].title.text, "Today")
ok(Is(rail.lines[1].hl, 0.2, 0.4, 0.6, UI.SELECTED_ALPHA), "the current section moved")

rail:Update({ sections[2], sections[3] }, "books", {}, {})
eq(#Shown(rail.labels), 1, "a group whose sections are all absent draws no label")
eq(Shown(rail.labels)[1].text, "Track")

-- reuse of pooled lines
local gone = Sec("gone", "track", "Gone")
rail:Update({ sections[1], sections[2], gone }, "today", { gone = "9/9", reputation = "1" }, {})
local reused = Shown(rail.lines)
eq(reused[3].count.text, "9/9")
rail:Update({ sections[1], sections[2], Sec("fresh", "track", "Fresh") }, "today", {}, {})
reused = Shown(rail.lines)
eq(reused[3].title.text, "Fresh"); eq(reused[3].count.text, "", "the old count text is gone")
eq(reused[3].count:IsShown(), false); eq(reused[2].count:IsShown(), false)
env.Fire(reused[3], "OnClick")
eq(selected[#selected], "fresh", "a reused section line calls the new id")

local e1, e2 = { text = "One", section = "a" }, { text = "Two", section = "b" }
rail:Update(sections, "today", {}, { e1 })
rail:Update(sections, "today", {}, { e2 })
env.Fire(Shown(rail.runLines)[1], "OnClick")
eq(running[#running], e2, "a reused running line passes its new entry")

-- tooltips follow the line
local tall = { text = "Route: a very long running entry that is cut off", section = "route" }
rail:Update(sections, "today", {}, { tall })
local hovered = Shown(rail.runLines)[1]
env.Fire(hovered, "OnEnter")
eq(env.tooltip.shown, true)
rail:Update(sections, "today", {}, { { text = "Short", section = "route" } })
eq(env.tooltip.shown, false, "a changed entry drops the stale tooltip")
env.Fire(hovered, "OnEnter")
eq(env.tooltip.shown, false, "and the new short text shows none")
rail:Update(sections, "today", {}, { tall })
env.Fire(hovered, "OnEnter")
eq(env.tooltip.shown, true)
rail:Update(sections, "today", {}, {})
eq(env.tooltip.shown, false, "hiding a hovered running line drops its tooltip")

-- cut section titles
local wide = Sec("long", "go", "A very long section title that is cut off")
rail:Update({ wide, sections[2] }, "reputation", { long = "3 stops" }, {})
local first = Shown(rail.lines)[1]
env.Fire(first, "OnEnter")
eq(env.tooltip.shown, true, "a cut title shows a tooltip"); eq(env.tooltip.text, wide.title, "with the full title")
env.Fire(first, "OnLeave")
eq(env.tooltip.shown, false)
local second = Shown(rail.lines)[2]
env.Fire(second, "OnEnter")
eq(env.tooltip.shown, false, "an uncut title shows none")
env.Fire(second, "OnLeave")

-- overflow: sections and the Running block never overlap
local many, manyRun = {}, {}
for i = 1, 8 do many[i] = Sec("s" .. i, i <= 4 and "go" or "track", "Section " .. i) end
for i = 1, 12 do manyRun[i] = { text = "Run " .. i, section = "x" } end
rail:Update(many, "s1", {}, manyRun)
local sectionBottom = 0
for _, line in ipairs(Shown(rail.lines)) do sectionBottom = math.max(sectionBottom, -select(2, At(line)) + L.HEADER_H) end
local runLines = Shown(rail.runLines)
ok(#runLines > 0 and #runLines < 12, "some entries are dropped")
ok(rail.more:IsShown(), "the more line shows")
local headingTop = 470 - select(2, At(rail.runHeading)) - rail.runHeading:GetStringHeight()
ok(headingTop >= sectionBottom, "the heading clears the last section line: " .. headingTop .. " vs " .. sectionBottom)
eq(rail.more.text, "+" .. (12 - #runLines) .. " more", "the count of dropped entries is right")
eq(Size(rail.more), 10); ok(Grey(rail.more), "small and grey")
eq(rail.more.mouse, nil, "not clickable")
eq(select(2, At(rail.more)) < L.BOTTOM + L.HEADER_H, true, "the more text sits in the last slot")
eq(select(2, At(runLines[#runLines])), L.BOTTOM + L.HEADER_H, "the last shown entry sits above it")
rail:Update(many, "s1", {}, { manyRun[1] })
eq(rail.more:IsShown(), false, "no more line without overflow")
