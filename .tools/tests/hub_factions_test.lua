local fx = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()({ atlases = "all", extraFactions = 10 })
local R = fx.R
ns.CharData("repFinder").favourites = { 9003, 576 }
local f = R.HubFactions(12)
eq(f.starred[1].faction.id, 9003); eq(f.starred[2].faction.id, 576)
eq(f.others[1].faction.id, 9010, "most to pick up first"); for i = 2, #f.others do ok(f.others[i - 1].available >= f.others[i].available) end
for _, fm in ipairs(f.others) do ok(fm.faction.id ~= 9003 and fm.faction.id ~= 576, "a starred faction is listed once") end
eq(#R.HubFactions(3).others, 3, "others are capped at the limit")
do
    local seen = {}
    for _, list in ipairs({ f.starred, f.others, f.closest }) do
        for _, fm in ipairs(list) do ok(not seen[fm], "no faction is listed twice: " .. fm.faction.id); seen[fm] = true end
    end
    local three = R.HubFactions(3)
    local inOthers = {}
    for _, fm in ipairs(three.others) do inOthers[fm] = true end
    for _, fm in ipairs(three.closest) do ok(not inOthers[fm], "the closest list leaves out the shown others") end
    ok(#three.closest > 0, "factions cut from the others can fill the closest list")
end
for _, fm in ipairs(fx.model.factions) do fm.available = 0 end
ns.CharData("repFinder").favourites = {}
f = R.HubFactions(12)
eq(#f.starred, 0); eq(#f.others, 0); ok(#f.closest > 6, "the closest list is capped by the panel, not here"); eq(f.closest[1].faction.id, 576, "highest cur/max first")
eq(f.closest[2].faction.id, 9010)
for _, fm in ipairs(f.closest) do ok(fm.discovered ~= false and not fm.exalted and not fm.currency) end
local model = R.window.model
R.window.model = nil; eq(R.HubFactions(12), nil, "no cached model, no list")
R.window.model = model

local UI = ns.UI
local panel = UI.Panel(fx.win, { slot = { 6, 6, 2, 4 }, title = "Factions", scroll = true })
ns.CharData("repFinder").favourites = { 9003, 576 }
for _, fm in ipairs(fx.model.factions) do fm.available = fm.faction.id - 9000 end
R.UI.FillHubFactions(panel)
eq(panel.count:GetText(), "2 starred"); eq(panel.empty:IsShown(), false)
local row = panel.rows[1]
eq(row.fm.faction.id, 9003); eq(row:GetWidth(), panel:BodyWidth()); eq(row:GetWidth(), 368)
eq(row.name:GetWidth(), 130); eq(row.standing.points[1][4], 166); eq(row.count.points[1][4], 255); eq(row.bar.points[1][4], 166)
eq(panel.rows[3].text:GetText(), "Most to pick up", "starred rows, then the group label")
eq(panel.rows[3].stackX, UI.Layout.LABEL_X - UI.Grid.INSET)
ns.Hub.Open("reputation"); fx.env.Fire(panel.rows[4], "OnClick"); eq(ns.Hub.Current(), "reputation")
local function Used()
    local last = panel.rows[#panel.rows]
    return -last.points[1][5] + last:GetHeight()
end
for _, fm in ipairs(fx.model.factions) do local k = fm.faction.id - 9000; fm.available = (k >= 1 and k <= 3) and k or 0 end
R.UI.FillHubFactions(panel)
do
    local most, next
    for i, r in ipairs(panel.rows) do
        if r.text and r.text:GetText() == "Most to pick up" then most = i end
        if r.text and r.text:GetText() == "Closest to the next standing:" then next = i end
    end
    ok(most and next and next > most, "the closest factions fill the room after the others")
    local listed = {}
    for _, r in ipairs(panel.rows) do
        if r.fm then ok(not listed[r.fm], "listed once: " .. r.fm.faction.id); listed[r.fm] = true end
    end
    ok(Used() <= panel:BodyHeight(), "the fill stays inside the visible body: " .. Used())
    ok(panel:BodyHeight() - Used() < 26 + UI.Layout.ROW_GAP, "and leaves no room for another row: " .. Used())
end
R.UI.FillHubFactions(panel)
ns.CharData("repFinder").favourites = {}
R.UI.FillHubFactions(panel)
eq(panel.count:GetText(), "0 starred")
eq(panel.rows[1].text:GetText(), "Star a faction to keep it here."); eq(panel.rows[1].stackX, UI.Layout.LABEL_X - UI.Grid.INSET)
eq(panel.rows[2].text:GetText(), "Most to pick up")
local third = panel.rows[4]
local id = third.fm.faction.id
fx.env.Fire(third.star, "OnClick")
fx.env.RunTimers()
eq(ns.CharData("repFinder").favourites[1], id, "the star toggles that row's faction")
R.UI.FillHubFactions(panel)
eq(panel.rows[1].fm.faction.id, id, "it moves into the starred group"); eq(panel.count:GetText(), "1 starred")
eq(panel.rows[2].text:GetText(), "Most to pick up")
for _, r in ipairs(panel.rows) do ok(r.fm == nil or r.fm.faction.id ~= id or r == panel.rows[1], "and is listed once") end
local seen
local realOpen = ns.Hub.Open
ns.Hub.Open = function(section, target) seen = { section, target } end
fx.env.Fire(panel.rows[1], "OnClick")
ns.Hub.Open = realOpen
eq(seen[1], "reputation"); eq(seen[2].faction, id, "a click opens that faction")

for _, fm in ipairs(fx.model.factions) do fm.available = 0 end
ns.CharData("repFinder").favourites = {}
R.UI.FillHubFactions(panel)
eq(panel.rows[1].text:GetText(), "Star a faction to keep it here. Closest to the next standing:", "no star: one hint line")
ok(panel.rows[2].fm ~= nil, "the closest factions follow it")
ns.CharData("repFinder").favourites = { 576 }
R.UI.FillHubFactions(panel)
eq(panel.count:GetText(), "1 starred"); eq(panel.rows[2].text:GetText(), "Closest to the next standing:", "a star: the group label alone")
ns.CharData("repFinder").favourites = {}

R.window.model = nil
R.UI.FillHubFactions(panel)
eq(panel.empty:IsShown(), true); eq(panel.body:IsShown(), false); eq(#panel.rows, 0); eq(panel.count:IsShown(), false)
eq(panel.empty.heading:GetText(), "Open Reputation to list factions here.", "never built this session")
R.window.model = model
R.outdated = true
R.UI.FillHubFactions(panel)
eq(panel.empty:IsShown(), false, "an outdated model keeps its rows"); ok(#panel.rows > 0)
R.outdated = false

local over = R.UI.FactionRow(fx.win, {})
eq(over:GetWidth(), 384, "the overview row keeps its width"); eq(over.name:GetWidth(), 146); eq(over.standing.points[1][4], 182)
over:SetRowWidth(344); eq(over.name:GetWidth(), 106); eq(over.standing.points[1][4], 142)
over:SetRowWidth(500); eq(over:GetWidth(), 384, "a wider width lays out as 384"); eq(over.name:GetWidth(), 146)
ok(not pcall(over.SetRowWidth, over, 300), "a width under 344 is refused")
over:SetRowWidth(368); over:Update(model.factions[1], false)
local env = fx.env
env.Fire(over, "OnEnter"); eq(env.tooltip.lines[1].left, model.factions[1].faction.name)
over:Update(model.factions[2], false); eq(env.tooltip.lines[1].left, model.factions[2].faction.name, "a refill under the cursor refreshes the tooltip")
env.Fire(over, "OnLeave"); env.tooltip.shown = false; over:Update(model.factions[1], false); eq(env.tooltip.shown, false, "no tooltip without hover")
env.Fire(over, "OnEnter"); env.Fire(over, "OnLeave"); env.Fire(over.star, "OnEnter")
eq(env.tooltip.lines[1].left, "Add to favourites")
over:Update(model.factions[2], false)
eq(env.tooltip.lines[1].left, "Add to favourites", "a refill while the star is hovered keeps the star's tooltip"); eq(env.tooltip.shown, true)
env.Fire(over.star, "OnLeave"); env.Fire(over, "OnEnter"); eq(env.tooltip.lines[1].left, model.factions[2].faction.name, "back on the row: the row tooltip")
over:Hide(); eq(env.tooltip.shown, false, "hiding a hovered row hides its tooltip")
over:Show()
fx.Done()
