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
    onMore = function() selected[#selected + 1] = "more" end,
})

local function Sec(id, group, title, icon) return { id = id, group = group, title = title, icon = icon } end
local sections = { Sec("today", "start", "Today", "hubFeatures"), Sec("reputation", "quests", "Reputation", "hubReputation"), Sec("books", "quests", "Books") }
rail:Update(sections, "reputation", { reputation = { text = "31/40" } }, {})

local function Size(fs) return select(2, fs:GetFont()) end
local function Grey(fs)
    local r, g, b = UI.Style.Color("grey")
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
local function White(fs)
    local r, g, b = UI.Style.Color("white")
    return fs.textColor[1] == r and fs.textColor[2] == g and fs.textColor[3] == b
end
local SEP = UI.Style.SEP
local tips = {}
local realTip = UI.ShowLinesTooltip
UI.ShowLinesTooltip = function(owner, lines) tips[#tips + 1] = { owner = owner, lines = lines }; return realTip(owner, lines) end
local function Is(tex, r, g, b, a)
    local c = tex.colorTexture
    return tex:IsShown() and c and c[1] == r and c[2] == g and c[3] == b and c[4] == a
end


local function Hidden(what)
    eq(#Shown(rail.runLines), 0, what .. ": no entries"); eq(rail.runHeading:IsShown(), false, what .. ": no heading")
    eq(rail.moreSlot:IsShown(), false, what .. ": no slot"); eq(rail.more:IsShown(), false, what .. ": no more text")
end
Hidden("zero entries")

local one = { text = "Timbermaw Hold", detail = "+1,250 rep" .. SEP .. "0:42", iconFile = 134400, section = "reputation", target = { faction = 576 } }
rail:Update(sections, "today", {}, { one })
local r = Shown(rail.runLines)[1]
eq(r:GetWidth(), 149); eq(r:GetHeight(), 36); eq(r.points[1][1], "BOTTOMLEFT"); eq(r.points[1][5], L.BOTTOM, "the block's bottom is BOTTOM")
eq(r.points[1][4], 0, "entries start at x 0")
eq((At(r.text)), 32); eq(select(2, At(r.text)), -4); eq(Size(r.text), 12); ok(White(r.text)); eq(r.text:GetWidth(), 107)
eq(select(2, At(r.detail)), -20); eq((At(r.detail)), 32); eq(Size(r.detail), 10); ok(Grey(r.detail)); eq(r.detail:GetWidth(), 107)
eq(r.icon.file, 134400); eq(r.icon.width, 16); eq(r.icon.points[1][1], "CENTER"); eq(r.icon.points[1][4], 18)
eq(r.icon.texCoord[1], UI.Textures.ICON_INSET, "a file icon is cropped")
eq(rail.runHeading.points[1][5], L.BOTTOM + 36 + L.ROW_GAP); eq(rail.runHeading.points[1][4], L.LABEL_X)
eq(rail.moreSlot:IsShown(), false, "no slot for one entry")

rail:Update(sections, "today", {}, { { text = "Fishing" } })
eq(r.text.points[1][1], "LEFT"); eq(r.text.points[1][4], 32); eq(r.detail:IsShown(), false); eq(r.icon:IsShown(), false)
eq(select(2, At(r.text)), 0)
env.Fire(r, "OnEnter")
eq(tips[#tips].lines[1].left, "Fishing"); eq(tips[#tips].lines[1].gold, true); eq(#tips[#tips].lines, 1)
rail:Update(sections, "today", {}, { one })
env.Fire(r, "OnEnter")
eq(tips[#tips].lines[2].left, one.detail); eq(tips[#tips].lines[2].grey, nil, "the detail is a white data line")
env.Fire(r, "OnClick"); eq(running[#running], one)
ok(Is(r.hl, 1, 1, 1, UI.HOVER_ALPHA), "the entry washes white at HOVER_ALPHA")
eq(r.hl.points[1][1], "TOPLEFT"); eq(r.hl.points[2][1], "BOTTOMRIGHT"); eq(r.hl.points[1][2], r); eq(r.hl.layer, "BACKGROUND")
local saved = UI.Accent
UI.Accent = function() return 0.2, 0.4, 0.6 end
for _, fn in ipairs(looks) do fn() end
ok(Is(r.hl, 1, 1, 1, UI.HOVER_ALPHA), "a looks change keeps the hovered wash white")
UI.Accent = saved
env.Fire(r, "OnLeave")
eq(r.hl:IsShown(), false, "leave clears the wash"); eq(env.tooltip.shown, false)
env.Fire(r, "OnEnter"); ok(r.hl:IsShown()); eq(env.tooltip.shown, true)
r:Hide()
eq(r.hl:IsShown(), false, "hiding a hovered entry clears its wash"); eq(env.tooltip.shown, false, "and its tooltip"); eq(r.hover, false)
r:Show()

eq(rail.runHeading.text, "Active"); eq(Size(rail.runHeading), 10); ok(Grey(rail.runHeading), "the heading is small grey")

-- a reused line passes the entry it shows now; a hovered one shows the new tooltip
local a, b = { text = "A", detail = "a", section = "a" }, { text = "B", section = "b", target = { n = 1 } }
rail:Update(sections, "today", {}, { a })
r = Shown(rail.runLines)[1]
env.Fire(r, "OnEnter"); eq(env.tooltip.shown, true)
r.mouseOver = true
rail:Update(sections, "today", {}, { b })
eq(env.tooltip.shown, true, "a hovered line keeps a tooltip across an update"); eq(tips[#tips].lines[1].left, "B", "from the new entry")
rail:Update(sections, "today", {}, { a })
eq(tips[#tips].lines[1].left, "A"); eq(tips[#tips].lines[2].left, "a")
rail:Update(sections, "today", {}, { b })
r.mouseOver = false
rail:Update(sections, "today", {}, { a })
eq(env.tooltip.shown, false, "a line the mouse left shows none")
rail:Update(sections, "today", {}, { b })
env.Fire(r, "OnClick"); eq(running[#running], b, "the click passes the new entry")
eq(r.text.text, "B"); eq(r.detail:IsShown(), false)

-- icon state does not leak between pooled entries
do
    local T = UI.Textures
    local spec = { atlas = T.NAMES.loreBook.atlas }
    env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
    local function Icon(e) rail:Update(sections, "today", {}, { e }); return Shown(rail.runLines)[1].icon end
    local icon = Icon({ text = "f", iconFile = 134400 })
    eq(icon.file, 134400); eq(icon.atlas, nil); eq(icon:IsShown(), true)
    icon = Icon({ text = "n", icon = "loreBook" })
    eq(icon.atlas, spec.atlas, "a named icon draws its atlas"); eq(icon.file, nil)
    local aw, ah = T.DrawDims("loreBook", 16)
    eq(icon.width, aw); eq(icon.height, ah); eq(icon.iconName, "loreBook")
    icon = Icon({ text = "none" })
    eq(icon:IsShown(), false, "no icon, nothing drawn"); eq(icon.iconName, nil)
    eq((At(Shown(rail.runLines)[1].text)), 32, "the text keeps x 32 without an icon")
    icon = Icon({ text = "f2", iconFile = 134401 })
    eq(icon.file, 134401); eq(icon.atlas, nil); eq(icon.width, 16); eq(icon.height, 16); eq(icon.iconName, nil)
    eq(icon.texCoord[1], T.ICON_INSET)
    icon = Icon({ text = "n2", icon = "hubFeatures" })
    eq(icon.file, T.Resolve("hubFeatures").file); eq(icon.atlas, nil)
    icon = Icon({ text = "ghost", icon = "noSuchIcon" })
    eq(icon:IsShown(), false, "an unresolved name without a file draws nothing"); eq((At(Shown(rail.runLines)[1].text)), 32)
    icon = Icon({ text = "ghost2", icon = "noSuchIcon", iconFile = 134400 })
    eq(icon.file, 134400, "an unresolved name falls back to its file"); eq(icon:IsShown(), true)
    env.atlases[spec.atlas] = nil
end

-- the cap: two entries, then "+N more"
local function Sec6()
    return { Sec("today", "start", "Today"), Sec("route", "start", "Route"), Sec("reputation", "quests", "Reputation"), Sec("books", "quests", "Books"),
        Sec("writs", "tools", "Writs"), Sec("helpers", "tools", "Helpers") }
end
local six = Sec6()
local function SectionBottom()
    local bottom = 0
    for _, line in ipairs(Shown(rail.lines)) do bottom = math.max(bottom, -select(2, At(line)) + L.HEADER_H) end
    return bottom
end
local function HeadingTop() return rail:GetHeight() - select(2, At(rail.runHeading)) - rail.runHeading:GetStringHeight() end
local two = { { text = "One", section = "x" }, { text = "Two", section = "y" } }
rail:Update(six, "today", {}, two)
eq(#Shown(rail.runLines), 2); eq(rail.more:IsShown(), false, "exactly two entries show no +N more"); eq(rail.moreSlot:IsShown(), false)
eq(Shown(rail.runLines)[2].points[1][5], L.BOTTOM, "the block's bottom is the lowest entry"); eq(Shown(rail.runLines)[1].points[1][5], L.BOTTOM + 36, "entries stack with no gap")
eq(Shown(rail.runLines)[1].text.text, "One", "the first entry is the top one")
local five = {}
for i = 1, 5 do five[i] = { text = "Run " .. i } end
rail:Update(six, "today", {}, five)
local runs = Shown(rail.runLines)
eq(#runs, 2); eq(rail.more:GetText(), "+3 more"); ok(rail.more:IsShown()); ok(rail.moreSlot:IsShown())
eq(rail.moreSlot:GetHeight(), 26); eq(rail.moreSlot.points[1][5], L.BOTTOM)
eq(runs[1].points[1][5], L.BOTTOM + 26 + 36); eq(runs[2].points[1][5], L.BOTTOM + 26)
eq(rail.runHeading.points[1][5], L.BOTTOM + 26 + 72 + L.ROW_GAP)
eq(rail.more.points[1][4], L.LABEL_X, "the text sits at LABEL_X")
ok(rail.more.points[1][5] >= L.BOTTOM and rail.more.points[1][5] + rail.more:GetStringHeight() <= L.BOTTOM + 26, "inside its slot")
eq(Size(rail.more), 10); ok(Grey(rail.more))
do
    local slot = rail.moreSlot
    eq(slot:GetWidth(), 149); eq(slot:GetHeight(), 26)
    env.Fire(slot, "OnEnter")
    ok(Is(slot.hl, 1, 1, 1, UI.HOVER_ALPHA), "the slot washes white at HOVER_ALPHA")
    eq(slot.hl.points[1][1], "TOPLEFT"); eq(slot.hl.points[2][1], "BOTTOMRIGHT"); eq(slot.hl.points[1][2], slot)
    eq(env.tooltip.shown, true); eq(env.tooltip.owner, slot)
    local lines = tips[#tips].lines
    eq(#lines, 4, "the heading and one line per hidden entry")
    eq(lines[1].left, "Active"); eq(lines[1].gold, true)
    eq(lines[2].left, "Run 3"); eq(lines[3].left, "Run 4"); eq(lines[4].left, "Run 5")
    eq(lines[2].gold, nil); eq(lines[2].grey, nil, "the hidden entries are white data lines")
    slot.mouseOver = true
    rail:Update(six, "today", {}, { five[1], five[2], five[3], five[4] })
    eq(env.tooltip.shown, true, "a hovered slot keeps its tooltip across an update"); eq(#tips[#tips].lines, 3, "now for the entries still hidden")
    ok(slot.hl:IsShown(), "and its wash")
    slot.mouseOver = false
    rail:Update(six, "today", {}, five)
    eq(env.tooltip.shown, false, "a slot the mouse left shows none"); eq(slot.hl:IsShown(), false)
    env.Fire(slot, "OnEnter")
    env.Fire(slot, "OnClick"); eq(selected[#selected], "more", "a click opens Tracking")
    local onMore = rail.handlers.onMore
    rail.handlers.onMore = nil
    local before = #selected
    local good = pcall(env.Fire, slot, "OnClick")
    ok(good and #selected == before, "a click with no onMore handler does nothing")
    rail.handlers.onMore = onMore
    env.Fire(slot, "OnLeave")
    eq(slot.hl:IsShown(), false, "leave clears the wash"); eq(env.tooltip.shown, false)
    env.Fire(slot, "OnEnter")
    rail:Update(six, "today", {}, two)
    eq(slot:IsShown(), false); eq(env.tooltip.shown, false, "hiding the slot clears its tooltip"); eq(slot.hl:IsShown(), false)
    rail:Update(six, "today", {}, five)
end
ok(HeadingTop() >= SectionBottom(), "the heading clears the last section line: " .. HeadingTop() .. " vs " .. SectionBottom())
local fullHeight = rail:GetHeight()
rail:SetHeight(SectionBottom() + L.GROUP_GAP + L.BOTTOM + rail.runHeading:GetStringHeight() + L.ROW_GAP + 62)
rail:Update(six, "today", {}, five)
runs = Shown(rail.runLines)
eq(#runs, 1, "a short rail shows one entry"); eq(rail.more:GetText(), "+4 more")
ok(HeadingTop() >= SectionBottom(), "the heading still clears the last section line: " .. HeadingTop() .. " vs " .. SectionBottom())
rail:SetHeight(fullHeight - 200)
rail:Update(six, "today", {}, five)
ok(HeadingTop() >= SectionBottom(), "a very short rail never overlaps the sections")
for _, line in ipairs(Shown(rail.runLines)) do ok(line.points[1][5] + 36 <= rail:GetHeight() - SectionBottom(), "an entry never covers a section line") end
rail:SetHeight(SectionBottom() + L.GROUP_GAP + L.BOTTOM + rail.runHeading:GetStringHeight() + L.ROW_GAP + 20)
rail:Update(six, "today", {}, five)
Hidden("under 26 px of room")
rail:SetHeight(fullHeight)
rail:Update(six, "today", {}, {})
Hidden("cleared")
