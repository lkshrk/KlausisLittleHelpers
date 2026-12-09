local Build = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()

local fx = Build({ currency = true, tracker = "start", planner = "ready" })
local R, ns, win, env = fx.R, fx.ns, fx.win, fx.env
local UI = ns.UI
local real, info = fx.currency, fx.currencyInfo
local function Is(fs, name)
    local r, g, b = UI.Style.Color(name)
    local c = fs.textColor or {}
    return c[1] == r and c[2] == g and c[3] == b
end
local function LineIs(line, name)
    local r, g, b = UI.Style.Color(name)
    return line.r == r and line.g == g and line.b == b
end

local function Row()
    for _, row in ipairs(win.overview.rows) do
        if row.fm == real then return row end
    end
end
local function Header(name)
    for _, h in ipairs(win.overview.headers) do
        if h.label:GetText() == name then return h end
    end
end

win.overview:Update(fx.model, R.Settings(), R.OverviewOptions())
ok(Header("Currencies"), "the overview has a Currencies group")
local row = Row()
ok(row, "the overview lists the currency")
eq(row.standing:GetText(), "80", "the held amount where the standing name sits")
ok(Is(row.standing, "white"), "the held amount is white")
ok(not row.bar:IsShown(), "no standing bar")
ok(row.dash:IsShown(), "the status column shows the dash")
ok(not row.statusIcon:IsShown(), "no status icon")
eq(row.content:GetAlpha(), 1, "never dimmed")

env.Fire(row, "OnEnter")
local lines = env.tooltip.lines
eq(lines[1].left, "Tarnished Undermine Real"); ok(LineIs(lines[1], "gold"), "gold name")
eq(lines[2].left, "80 held"); ok(LineIs(lines[2], "white"), "the held amount is a white data line")
eq(lines[3].left, real.faction.note); ok(LineIs(lines[3], "grey"), "the note is grey")
eq(#lines, 3, "no quest state line")
env.Fire(row, "OnLeave")

info.maxQuantity = 250
local capped = R.CurrencyModel(ns.Data.RepCurrencies[1])
row:Update(capped, false)
eq(row.standing:GetText(), "80 / 250", "held and max when the client gives a max")
env.Fire(row, "OnEnter"); eq(env.tooltip.lines[2].left, "80 / 250 held"); env.Fire(row, "OnLeave")
info.quantity = ns.Plain
_G.issecretvalue = function(v) return v == ns.Plain end
local secret = R.CurrencyModel(ns.Data.RepCurrencies[1])
row:Update(secret, false)
eq(row.standing:GetText(), "", "a secret amount shows nothing")
env.Fire(row, "OnEnter")
eq(env.tooltip.lines[2].left, "Amount unknown", "a secret amount still gives a white data line"); ok(LineIs(env.tooltip.lines[2], "white"))
env.Fire(row, "OnLeave")
_G.issecretvalue = nil
_G.C_CurrencyInfo = nil
row:Update(R.CurrencyModel(ns.Data.RepCurrencies[1]), false)
env.Fire(row, "OnEnter"); eq(env.tooltip.lines[2].left, "Amount unknown", "no currency API gives the same white line"); env.Fire(row, "OnLeave")
_G.C_CurrencyInfo = { GetCurrencyInfo = function() return info end }
info.quantity, info.maxQuantity = 80, 0
row:Update(real, false)

local tm = fx.model.byId[576]
row:Update(tm, false)
ok(row.bar:IsShown(), "a reused row shows the bar again for a faction")
eq(row.standing:GetText(), "Neutral")
row:Update(real, false)

local page = win.page
win.overview:Hide(); page:Show()
page:Update(tm, {})
page:SetView("quests")
page:Update(real, {})
ok(page.rewards:IsShown(), "the currency page opens on Rewards")
ok(not page.left:IsShown() and not page.detail:IsShown() and not page.emptyState:IsShown(), "no quest list, detail or empty state")
ok(not page.questsButton:IsShown() and not page.rewardsButton:IsShown(), "no Quests or Rewards buttons")
ok(not page.trackButton:IsShown(), "no Track this faction")
ok(not page.giversButton:IsShown(), "no Add givers to route")
eq(page.standing:GetText(), "80 held", "the held amount instead of the standing")
ok(Is(page.standing, "white"), "in white")
ok(not page.barHolder:IsShown(), "no standing bar"); ok(not page.standingCount:IsShown(), "no standing count")
eq(page.nextText:GetText(), real.faction.note, "the note under the amount")
eq(page.name:GetText(), "Tarnished Undermine Real"); eq(page.homeLine:GetText(), "Booty Bay, Stranglethorn Vale")

local rewards = page.rewards
eq(#rewards.vendors, 1, "one vendor line")
eq(rewards.vendors[1].text:GetText(), "Pix Xizzix (Stranglethorn Vale)")
ok(rewards.vendors[1].pin:IsEnabled(), "the vendor pin is active")
eq(#rewards.headers, 6, "Vendors and five groups")
local names = { "Vendors", "Trinkets", "Belts", "Rings and cloaks", "Relics", "Other" }
local counts = { 1, 4, 13, 8, 10, 1 }
for i, h in ipairs(rewards.headers) do
    eq(h.label:GetText(), names[i], "group " .. i)
    eq(h.count:GetText(), tostring(counts[i]), "count of " .. names[i])
    ok(not h.status:IsShown(), names[i] .. ": no lock or done status")
end
eq(#rewards.rows, 36, "every item is a row")
local function Price(id)
    for _, r in ipairs(rewards.rows) do
        if r.itemID == id then return r.prices[1] end
    end
end
local trinket, ring, crate = Price(272437), Price(272406), Price(272151)
eq(trinket.component.kind, "currency"); eq(trinket.component.id, 3469); eq(trinket.amount:GetText(), "125")
ok(Is(trinket.amount, "red"), "125 Reals is red with 80 held")
ok(Is(ring.amount, "white"), "75 Reals is white with 80 held")
ok(Is(crate.amount, "white"))
eq(trinket.icon.texture or trinket.icon.file, 99, "the currency's own icon")
env.Fire(trinket, "OnEnter"); eq(env.tooltip.currencyID, 3469, "the price shows the currency tooltip"); env.Fire(trinket, "OnLeave")

page:Update(tm, {})
ok(page.questsButton:IsShown() and page.rewardsButton:IsShown(), "a faction shows the view buttons again")
ok(page.left:IsShown() and not page.rewards:IsShown(), "and returns to the view it had")
ok(page.barHolder:IsShown() and page.standingCount:IsShown(), "and its standing bar")
fx.Done()
