local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Menu", "IconButton" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua")
for _, f in ipairs({ "Style", "FactionRow", "QuestRow", "StepRow" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local saved = { FACTION_BAR_COLORS = rawget(_G, "FACTION_BAR_COLORS"), NORMAL_FONT_COLOR = rawget(_G, "NORMAL_FONT_COLOR"),
    SOUNDKIT = rawget(_G, "SOUNDKIT"), PlaySound = rawget(_G, "PlaySound") }
_G.FACTION_BAR_COLORS = { [4] = { r = 0.9, g = 0.7, b = 0 }, [5] = { r = 0, g = 0.6, b = 0.1 }, [8] = { r = 0, g = 0.6, b = 0.1 } }
_G.NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
local sounds = {}
_G.SOUNDKIT = { IG_SPELLBOOK_OPEN = 829 }
_G.PlaySound = function(id) sounds[#sounds + 1] = id end
local function near(a, b, msg) ok(math.abs(a - b) < 1e-3, (msg or "") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local function Anchor(f, point) for _, pt in ipairs(f.points) do if pt[1] == point then return pt end end end

local function FM(id, name, group, extra)
    local fm = { faction = { id = id, name = name, group = group, icon = "Interface\\Icons\\INV_Misc_Book_11" },
        standing = { label = "Neutral", reaction = 4, cur = 750, max = 3000 }, total = 9, done = 1, available = 0, open = 0,
        repNow = 0, discovered = true }
    for k, v in pairs(extra or {}) do fm[k] = v end
    return fm
end

local tm = FM(576, "Timbermaw Hold", "classic", { available = 2, repNow = 1250 })
local ad = FM(529, "Argent Dawn", "classic", { available = 1, repNow = 300 })
local cc = FM(609, "Cenarion Circle", "classic")
local zt = FM(270, "Zandalar Tribe", "classic", { exalted = true, standing = { label = "Exalted", reaction = 8, cur = 1, max = 1, capped = true } })
local hw = FM(749, "Hydraxian Waterlords", "classic")
hw.faction.noQuests = true
local gh = FM(2765, "Guardians of Hyjal", "forever", { upcoming = "A future event." })
gh.faction.note = "Raid reputation."
local wa = FM(2819, "The Watchers", "forever", { questsUnavailable = "Quest data unavailable" })
local grey = { ns.UI.Style.Color("grey") }

local calls = { open = {}, star = {} }
local handlers = {
    onOpen = function(id) calls.open[#calls.open + 1] = id end,
    onStar = function(id) calls.star[#calls.star + 1] = id end,
}
local trow = ns.RepFinder.UI.FactionRow(UIParent, handlers)
trow:Update(tm, false)
eq(trow.name.text, "Timbermaw Hold"); eq(trow.name.wordWrap, false)
local gr, gg = ns.UI.Style.Color("gold"); near(trow.name.textColor[1], gr, "name in gold"); near(trow.name.textColor[2], gg)
eq(trow.icon.file, "Interface\\Icons\\INV_Misc_Book_11")
eq(trow.icon:GetParent(), trow.content, "the icon lives on the content frame"); ok(trow.icon.shown ~= false)
eq(trow.icon.desaturated, false, "a met faction's icon in colour")
eq(trow.content:GetParent(), trow); eq(trow.star:GetParent(), trow, "the star stays on the row")
for _, k in ipairs({ "name", "standing", "count", "rep", "dash", "statusIcon", "marker" }) do
    eq(trow[k]:GetParent(), trow.content, k .. " on the content frame")
end
eq(trow.bar:GetParent(), trow.content)
local rowHover
for _, c in ipairs(trow.children) do if c.layer == "HIGHLIGHT" then rowHover = c end end
near(rowHover.colorTexture[4], ns.UI.HOVER_ALPHA, "the shared hover wash on a row")
local raise = ns.UI.Palette.raise
near(trow.bg.colorTexture[1], raise[1], "row fill is the raise colour"); near(trow.bg.colorTexture[4], 0.6, "at 0.6")
eq(trow.standing.text, "Neutral"); near(trow.standing.textColor[1], 0.9, "standing in FACTION_BAR_COLORS")
near(trow.bar.value, 0.25); near(trow.bar.barColor[1], 0.9, "bar by reaction")
eq(trow.state, "available"); eq(trow.statusIcon.iconName, "questAvailable"); eq(trow.statusIcon.shown, true)
local slotX = Anchor(trow.dash, "CENTER")[4]
local gx, gy = ns.UI.Textures.GlyphOffset("questAvailable", trow.statusIcon.width)
local sc = Anchor(trow.statusIcon, "CENTER"); eq(sc[2], trow.content); eq(sc[3], "LEFT")
near(sc[4], slotX + gx, "the status icon's glyph centred on the slot"); near(sc[5], gy)
eq(trow.count.text, "2"); eq(trow.count.shown, true); eq(trow.count.wordWrap, false)
ok(Anchor(trow.count, "LEFT")[4] > slotX, "the count right of the status slot")
local wr = ns.UI.Style.Color("white"); near(trow.count.textColor[1], wr, "count white")
eq(trow.rep.text, "+1,250"); eq(trow.rep.shown, true)
eq(trow.dash.shown, false)
eq(trow.content.alpha or 1, 1); eq(trow.alpha or 1, 1); eq(trow.marker.shown, false)
eq(trow.star.icon.shown, false, "no star atlas in this client: no icon")
eq(trow.plainStar.shown, true, "a plain square stands in")
eq(trow.plainStar.fill.shown, false, "outlined when not starred"); ok(trow.plainStar.edge, "with an outline")
trow:Update(tm, true); eq(trow.plainStar.fill.shown, true, "filled when starred"); trow:Update(tm, false)
local arow = ns.RepFinder.UI.FactionRow(UIParent, handlers)
arow:Update(ad, false); eq(arow.count.text, "1"); eq(arow.rep.text, "+300")

local row = ns.RepFinder.UI.FactionRow(UIParent, handlers)
local function Expect(fm, state, icon, count, dash)
    row:Update(fm, false)
    eq(row.state, state, state)
    eq(row.statusIcon.shown, icon ~= nil, state .. " icon shown"); if icon then eq(row.statusIcon.iconName, icon, state .. " icon") end
    eq(row.count.shown, count ~= nil, state .. " count shown"); if count then eq(row.count.text, count) end
    eq(row.dash.shown, dash == true, state .. " dash"); eq(row.rep.shown, state == "available", state .. " rep")
end
local function TooltipLines(fm)
    row:Update(fm, false)
    env.Fire(row, "OnEnter")
    local lines = env.tooltip.lines
    env.Fire(row, "OnLeave")
    return lines
end
Expect(cc, "locked", "lockQuest")
eq(Anchor(row.statusIcon, "CENTER")[4], slotX, "the lock centred on the slot")
eq(row.statusIcon.width, trow.statusIcon.width, "every status icon shares one size")
Expect(hw, "none", nil, nil, true)
eq(row.dash.text, "-")
near(row.dash.textColor[1], grey[1], "dash grey"); eq(select(2, row.dash:GetFont()), 12, "dash at body size")
Expect(zt, "exalted", "met")
eq(row.content.alpha, 0.6, "Exalted content dimmed"); eq(row.alpha or 1, 1, "the row itself is not")
eq(row.star.alpha or 1, 1, "the star is not dimmed")
Expect(wa, "nodata", nil, nil, true)
Expect(gh, "locked", "lockQuest")
eq(row.marker.shown, true, "upcoming marker when nothing can be picked up")
eq(Anchor(row.marker, "RIGHT")[4], Anchor(row.rep, "RIGHT")[4], "the clock in the rep column"); eq(row.rep.shown, false)
local lines = TooltipLines(gh)
eq(lines[1].left, "Guardians of Hyjal"); eq(lines[2].left, "Raid reputation."); eq(lines[3].left, "A future event.")
gh.repeatableNow = 1; row:Update(gh, false)
eq(row.marker.shown, false, "a repeatable to pick up is something to pick up: no clock")
eq(TooltipLines(gh)[3].left, "Only repeatable quests to pick up now.", "and no upcoming line")
gh.repeatableNow = nil

env.Fire(trow, "OnEnter"); eq(#env.tooltip.lines, 2, "name and the state line"); eq(env.tooltip.lines[2].left, "2 quests to pick up now")
eq(env.tooltip.lines[2].right, "+1,250"); env.Fire(trow, "OnLeave")
tm.discovered = false; trow:Update(tm, false)
eq(trow.icon.desaturated, true, "an undiscovered faction's icon is grey")
env.Fire(trow, "OnEnter"); eq(env.tooltip.lines[3].left, "Not met yet", "an undiscovered faction says so")
env.Fire(trow, "OnLeave"); tm.discovered = true; trow:Update(tm, false); eq(trow.icon.desaturated, false)
local GREY_STATES = {
    { cc, "Not available yet: needs a higher level, more standing or an earlier quest." },
    { hw, "No reputation quests in WoW Forever." },
    { zt, "Exalted: nothing left to earn." },
    { wa, "Quest data unavailable" },
}
for _, case in ipairs(GREY_STATES) do
    local l = TooltipLines(case[1])[2]
    eq(l.left, case[2]); near(l.r, grey[1], case[2] .. ": grey line in the type scale grey")
end
lines = TooltipLines(ad)
eq(lines[2].left, "1 quest to pick up now"); eq(lines[2].right, "+300")
local green = { ns.UI.Style.Color("green") }
for i = 1, 3 do near(lines[2].rightColor[i], green[i], "the tooltip rep is green like the row") end
eq(lines[2].r, 1, "the left text stays white")
cc.inProgress = 2
Expect(cc, "progress", "questInProgress", "2")
lines = TooltipLines(cc); eq(lines[2].left, "2 quests in progress", "quests in the log are not locked"); eq(#lines, 2)
cc.inProgress = 1; eq(TooltipLines(cc)[2].left, "1 quest in progress")
cc.inProgress = nil; cc.allDone = true
Expect(cc, "done", "met")
eq(TooltipLines(cc)[2].left, "All quests completed.")
cc.allDone = nil; cc.repeatableNow = 2
Expect(cc, "repeatable", "questRepeatableNow", "2")
eq(row.statusIcon.file, "Interface\\GossipFrame\\AvailableQuestIcon", "without the atlas the available icon stands in")
ok(row.statusIcon.vertexColor[3] > row.statusIcon.vertexColor[1], "tinted blue")
lines = TooltipLines(cc); eq(lines[2].left, "Only repeatable quests to pick up now.", "the page's wording")
eq(lines[2].right, nil, "no rep: rep now leaves out repeatables")
cc.inProgress = 1
Expect(cc, "repeatable", "questRepeatableNow", "2")
lines = TooltipLines(cc); eq(lines[2].left, "Only repeatable quests to pick up now.", "something to pick up beats in progress")
eq(lines[3].left, "1 quest in progress", "the quests in progress follow"); eq(#lines, 3)
cc.available = 1
Expect(cc, "available", "questAvailable", "1"); eq(row.statusIcon.vertexColor[3], 1); eq(row.statusIcon.vertexColor[1], 1, "the tint resets")
lines = TooltipLines(cc); eq(lines[3].left, "1 quest in progress", "an available row names its quests in progress too")
cc.inProgress = nil
cc.available, cc.repeatableNow = 0, nil
Expect(cc, "locked", "lockQuest")

local theramore = FM(1, "Theramore Expeditionary Force", "classic")
trow:Update(theramore, false); eq(trow.name.text, "Theramore Expeditionary Force")
local nameRight = Anchor(trow.name, "LEFT")[4] + trow.name.width
local standX = Anchor(trow.standing, "TOPLEFT")[4]
ok(nameRight < standX, "the name ends before the standing block"); ok(trow.name.width >= 175, "the longest faction name fits in the game font"); eq(standX, 210); eq(Anchor(trow.bar, "BOTTOMLEFT")[4], standX)
ok(standX + trow.standing.width < slotX, "the standing block ends before the status slot")
local big = FM(5, "D", "classic", { available = 12, repNow = 12345 })
trow:Update(big, false)
ok(Anchor(trow.count, "LEFT")[4] + trow.count:GetStringWidth() < trow.width + Anchor(trow.rep, "RIGHT")[4] - trow.rep:GetStringWidth(),
    "count and rep do not meet")
trow:Update(tm, false)

env.Fire(trow, "OnClick"); eq(calls.open[1], 576, "row click opens the faction"); eq(sounds[1], 829)
env.Fire(trow.star, "OnEnter"); eq(env.tooltip.lines[1].left, "Add to favourites"); ok(env.tooltip.lines[1].r > env.tooltip.lines[1].b, "a gold verb title")
eq(env.tooltip.lines[2].left, "Timbermaw Hold", "and the faction in grey"); ok(env.tooltip.lines[2].r < 0.9)
near(trow.star.icon.vertexColor[1], 1, "the Blizzard star is not tinted on hover"); near(trow.star.icon.vertexColor[3], 1)
env.Fire(trow.star, "OnLeave")
env.Fire(trow.star, "OnClick"); eq(calls.star[1], 576, "the star toggles"); eq(#calls.open, 1, "and does not open")
trow:Update(tm, true); eq(trow.starred, true)
env.Fire(trow.star, "OnEnter"); eq(env.tooltip.lines[1].left, "Remove from favourites"); eq(env.tooltip.lines[2].left, "Timbermaw Hold"); env.Fire(trow.star, "OnLeave")
trow:Update(gh, false); eq(trow.starred, false, "star resets"); eq(trow.content.alpha, 1, "alpha resets"); eq(trow.marker.shown, true)
trow:Update(zt, false); trow:Update(cc, false); eq(trow.marker.shown, false, "marker resets"); eq(trow.content.alpha, 1)

local both = FM(2765, "Guardians of Hyjal", "forever", { upcoming = "Soon.", questsUnavailable = "Quest data unavailable" })
row:Update(both, false)
eq(row.state, "nodata"); eq(row.marker.shown, false, "no clock without quest data")
eq(TooltipLines(both)[2].left, "Soon.", "the tooltip still names what is coming")

env.atlases["auctionhouse-icon-favorite"] = {}; env.atlases["auctionhouse-icon-favorite-off"] = {}
local arted = ns.RepFinder.UI.FactionRow(UIParent, {})
arted:Update(tm, false)
eq(arted.plainStar.shown, false, "no plain square with the atlases")
eq(arted.star.icon.atlas, "auctionhouse-icon-favorite-off", "outline star when not starred")
arted:Update(tm, true); eq(arted.star.icon.atlas, "auctionhouse-icon-favorite", "filled star when starred")
arted:Update(tm, false); eq(arted.star.icon.atlas, "auctionhouse-icon-favorite-off")
ok(arted.star.icon.height < arted.star.icon.width, "the atlas star keeps its wide shape")
eq(arted.star.color[1], 1, "Blizzard gold art is not tinted"); eq(arted.star.idleColor, nil); eq(arted.star.idleAlpha, 0.6)
arted:Update(tm, true); eq(arted.star.idleAlpha, 1, "a starred star at full strength"); eq(arted.star.idleColor, nil)
for _, a in ipairs({ "ui-questtracker-tracker-check", "questlog-questtypeicon-lock" }) do env.atlases[a] = {} end
arted:Update(zt, false); eq(arted.statusIcon.iconName, "stepCheck", "the tracker check when the client has it")
eq(arted.statusIcon.width, trow.statusIcon.width, "at the status size")
arted:Update(cc, false); eq(arted.statusIcon.atlas, "questlog-questtypeicon-lock"); eq(arted.statusIcon.width, trow.statusIcon.width)
arted:Update(ad, false); eq(arted.statusIcon.iconName, "questAvailable", "a reused row moves from the lock atlas to a file")
eq(arted.statusIcon.atlas, nil); eq(arted.statusIcon.file, "Interface\\GossipFrame\\AvailableQuestIcon")
local tc = arted.statusIcon.texCoord; eq(tc[1], 0); eq(tc[2], 1); eq(tc[3], 0); eq(tc[4], 1, "full tex coords for the file")
env.atlases["ui-questtracker-tracker-check"] = nil; env.atlases["achievementcompare-GreenCheckmark"] = {}
arted:Update(zt, false); eq(arted.statusIcon.iconName, "stepDone"); eq(arted.statusIcon.width, 9, "the small check at its native 9x11")
eq(arted.statusIcon.height, 11)
env.atlases["achievementcompare-GreenCheckmark"] = nil; env.atlases["questlog-questtypeicon-lock"] = nil

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
local skinnedRow = ns.RepFinder.UI.FactionRow(UIParent, {})
local earlyRow = ns.RepFinder.UI.FactionRow(UIParent, {})
earlyRow:Update(tm, true); eq(earlyRow.star.icon.atlas, "auctionhouse-icon-favorite", "the Blizzard star before EUI")
local panels, fills = {}, {}
local function Fade(f)
    for _, c in ipairs(f.children or {}) do if c.layer then c:SetAlpha(0) end end
end
local fireLooks
register({ Panel = function(f) panels[f] = true; Fade(f) end, Button = function() end, OnLooksChanged = function(fn) fireLooks = fn end,
    ApplyBarFill = function(bar, flat) fills[bar] = flat; bar:SetStatusBarColor(0.2, 0.4, 0.8, 1) end, GetAccentColor = function() return 0.2, 0.4, 0.8 end,
    GetPanelColor = function() return 0.1, 0.11, 0.12, 0.9 end })
eq(panels[skinnedRow], nil, "the row is not skinned as a panel")
eq(skinnedRow.icon.alpha or 1, 1, "the icon survives EUI"); eq(skinnedRow.marker.alpha or 1, 1, "and so does the clock")
eq(skinnedRow.bg.shown ~= false, true, "the row keeps its fill"); near(skinnedRow.bg.colorTexture[1], 0.1, "in EUI's panel colour")
near(skinnedRow.bg.colorTexture[4], 0.9, "at EUI's panel alpha")
eq(earlyRow.star.icon.file, "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-star-filled.png", "the star repaints when EUI registers")
eq(earlyRow.star.icon.height, earlyRow.star.icon.width, "EUI's star is square"); eq(earlyRow.star.color[2], (select(2, ns.RepFinder.UI.Style.Color("gold"))), "and hovers gold, not accent")
skinnedRow:Update(tm, true)
eq(skinnedRow.star.icon.file, "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-star-filled.png", "EUI's filled star while skinned")
local sgr, sgg, sgb = ns.RepFinder.UI.Style.Color("gold")
near(skinnedRow.star.color[1], sgr, "gold on hover in EUI, never the accent"); near(skinnedRow.star.color[2], sgg); near(skinnedRow.star.color[3], sgb)
local gold = { ns.UI.Style.Color("gold") }
near(skinnedRow.star.idleColor[1], gold[1], "a starred EUI star in gold"); eq(skinnedRow.star.idleAlpha, 1)
skinnedRow:Update(tm, false)
eq(skinnedRow.star.icon.file, "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-star.png"); eq(skinnedRow.star.idleColor, nil)
eq(skinnedRow.star.idleAlpha, 0.6)
eq(fills[skinnedRow.bar], true, "the standing bar takes EUI's flat fill")
local sr, sg = ns.RepFinder.UI.Style.StandingColor(4)
near(earlyRow.bar.barColor[1], sr, "a row drawn before EUI keeps the standing colour on its fill")
skinnedRow:Update(tm, false); near(skinnedRow.bar.barColor[1], sr, "the skinned fill in the standing colour, like its track"); near(skinnedRow.bar.barColor[2], sg)
skinnedRow.bar:SetStatusBarColor(0.2, 0.4, 0.8, 1); fireLooks()
near(skinnedRow.bar.barColor[1], sr, "an EUI looks change repaints the fill in the standing colour")
_G.EllesmereUI = nil

for k, v in pairs(saved) do _G[k] = v end
env.Restore()
