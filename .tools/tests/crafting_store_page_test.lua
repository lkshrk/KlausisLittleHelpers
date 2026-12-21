local Build = setfenv(assert(loadfile(".tools/tests/crafting_page_fixture.lua")), getfenv(1))()
local List = assert(loadfile(".tools/tests/crafting_list.lua"))()
local SOURCES = "g@ @userData@customPriceSources"

local function Names(panel)
    local out = {}
    List.Each(panel, function(frame, i)
        out[i] = frame.ShowColumn and frame:Cell("name"):GetText() or ("[%s %s]"):format(frame.label:GetText(), frame.count:GetText())
    end)
    return table.concat(out, ",")
end

local function Plain(text) return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function Tip(env)
    local out = {}
    for i, l in ipairs(env.tooltip.lines or {}) do out[i] = tostring(l.left) end
    return table.concat(out, "|")
end

local function Tick(fx) fx.page.scripts.OnUpdate(fx.page, 61) end

local charData, names
do
    local fx = Build({ state = "typical" })
    local SEP = fx.ns.UI.Style.SEP
    local page, D = fx.page, fx.D
    local record = fx.charData.craftDemand.scans.regular
    eq(type(record), "table", "a finished scan is kept per character and profile"); eq(record.at, fx.clock.now); eq(record.v, D.Store.VERSION)
    eq(fx.charData.craftDemand.scans.high, nil, "only the profiles that were scanned")
    eq(Plain(page.band.summary:GetText()), "3 pass" .. SEP .. "12 recipes")
    eq(page.panel.footerText:GetText(), "Prices and sales come from TradeSkillMaster.", "no TSM data time heard: the plain line")
    local times = D.Tsm.DataTimes
    D.Tsm.DataTimes = function() return fx.clock.now - 1800, fx.clock.now - 5 * 3600 end
    D.Page.Update()
    eq(page.panel.footerText:GetText(), "TSM prices from date " .. (fx.clock.now - 1800) .. " (30 min ago), sales from date " .. (fx.clock.now - 5 * 3600) .. " (5h ago)",
        "the footer dates TSM's own data, not the scan")
    D.Tsm.DataTimes = function() return nil, fx.clock.now - 5 * 3600 end
    D.Page.Update()
    eq(page.panel.footerText:GetText(), "TSM sales from date " .. (fx.clock.now - 5 * 3600) .. " (5h ago)", "only the sales time")
    local pricedAt = fx.clock.now - 1800
    D.Tsm.DataTimes = function() return pricedAt, nil end
    D.Page.Update()
    fx.env.Fire(page.band.summaryHit, "OnEnter")
    eq(Tip(fx.env), "Scan|3 pass" .. SEP .. "12 recipes|Scanned just now|date " .. fx.clock.now .. "|Refresh reads TradeSkillMaster again.",
        "the summary tooltip gives the exact time")
    fx.env.Fire(page.band.summaryHit, "OnLeave")

    local asked = fx.Scanned()
    fx.clock.now = fx.clock.now + 2 * 3600 + 5
    page.scripts.OnUpdate(page, 30)
    ok(page.panel.footerText:GetText():find("(30 min ago)", 1, true), "the age waits for the minute tick")
    Tick(fx)
    eq(page.panel.footerText:GetText(), "TSM prices from date " .. pricedAt .. " (2h ago)", "the age ticks while the page shows")
    D.Tsm.DataTimes = times
    Tick(fx)
    eq(fx.Scanned(), asked, "a tick reads nothing from TSM")
    fx.hubFx.Open("other"); fx.env.RunTimers()
    fx.hubFx.Open("crafting"); fx.env.RunTimers()
    eq(fx.Scanned(), asked, "opening the page again does not rescan")
    D.Scan.Tip(1001, "regular", 1)
    eq(fx.Scanned(), asked, "a current scan feeds the item tooltip")

    fx.clock.now = fx.clock.now + 86400
    Tick(fx)
    eq(Plain(page.band.summary:GetText()), "3 pass" .. SEP .. "outdated", "an old scan says so in the band")
    ok(page.band.summary:GetText():find("|cffff8700outdated|r", 1, true), "in the warn colour")
    eq(page.panel.footerText:GetText(), "Outdated" .. SEP .. "Older than a day." .. SEP .. "Prices and sales come from TradeSkillMaster.")
    local w = { fx.ns.UI.Style.Color("warn") }
    eq(page.panel.footerText.textColor[2], w[2], "the footer turns warn"); eq(page.band.refresh.idleColor[2], w[2], "and so does the Refresh icon")
    eq(page.band.refresh.idleAlpha, 1)
    fx.env.Fire(page.band.refresh, "OnEnter")
    eq(Tip(fx.env), "Refresh|Older than a day.|Reads TradeSkillMaster's prices again.")
    fx.env.Fire(page.band.refresh, "OnLeave")
    fx.env.Fire(page.band.summaryHit, "OnEnter")
    ok(Tip(fx.env):find("Outdated. Older than a day.", 1, true), "the summary tooltip names the reason")
    fx.env.Fire(page.band.summaryHit, "OnLeave")
    eq(fx.Scanned(), asked, "an outdated scan stays shown and is not scanned again"); eq(page.panel.list:Count(), 16)
    eq(fx.ns.Hub.CountOf("crafting"), "3", "the rail count comes from the stored scan")
    D.Scan.Tip(1005, "regular", 100)
    ok(fx.Scanned() > asked, "the item tooltip evaluates live while the scan is outdated")

    fx.env.Fire(page.band.refresh, "OnClick")
    fx.env.RunTimers()
    eq(fx.charData.craftDemand.scans.regular.at, fx.clock.now, "Refresh scans and stores again")
    eq(Plain(page.band.summary:GetText()), "3 pass" .. SEP .. "12 recipes"); eq(page.band.refresh.idleColor, nil); eq(page.band.refresh.idleAlpha, fx.ns.UI.IDLE_ALPHA)
    ok(fx.charData.craftDemand.scans.regular ~= record, "as a new record")

    fx.SetG("TradeSkillMasterDB", { [SOURCES] = { regprofit = "first - crafting", reggold = "ifgt(regprofit, 1, regprofit)", first = "dbminbuyout" } })
    D.Page.Update()
    eq(page.model.outdated, "sources", "a scan made without readable texts is outdated once they can be read")
    fx.env.Fire(page.band.refresh, "OnClick"); fx.env.RunTimers()
    eq(page.model.outdated, nil)
    _G.TradeSkillMasterDB[SOURCES].first = "dbmarket"
    Tick(fx)
    eq(page.model.outdated, "sources", "a changed TSM source text outdates the scan on the next tick")
    ok(page.panel.footerText:GetText():find("Your TSM sources changed.", 1, true))
    _G.TradeSkillMasterDB[SOURCES].first = "dbminbuyout"
    Tick(fx)
    eq(page.model.outdated, nil, "and the old text makes it current again")
    fx.SetG("TradeSkillMasterDB", nil)
    fx.env.Fire(page.band.refresh, "OnClick"); fx.env.RunTimers()
    charData, names = fx.charData, Names(page.panel)
    fx.Done()
end

do
    local fx = Build({ state = "typical", charData = charData, keepScans = true })
    local SEP = fx.ns.UI.Style.SEP
    local page = fx.page
    eq(fx.Scanned(), 0, "after a reload the stored scan shows without one TSM read")
    eq(Names(page.panel), names, "with the same rows"); eq(Plain(page.band.summary:GetText()), "3 pass" .. SEP .. "12 recipes")
    eq(fx.ns.Hub.CountOf("crafting"), "3"); eq(fx.D.View.State(), "3 recipes pass")
    local row
    row = List.Find(page.panel, function(frame) return frame.ShowColumn and frame:Cell("name"):GetText() == "Recipe 9" end)
    eq(row:Cell("gold"):GetText(), "18.0g"); eq(row:Cell("rate"):GetText(), "50%"); ok(row:Cell("learned"):IsShown(), "learned state is stored too")
    fx.D.SetSort("high"); fx.D.Scan.Start("high"); fx.env.RunTimers()
    ok(fx.Scanned() > 0, "a profile without a stored scan is scanned")
    eq(type(fx.charData.craftDemand.scans.high), "table"); eq(type(fx.charData.craftDemand.scans.regular), "table")

    fx.keepScans = true
    fx.SetState("full")
    eq(fx.Scanned(), 0, "other recipe data: the stored scan still shows, unscanned")
    eq(page.model.outdated, "data"); ok(page.panel.footerText:GetText():find("Recipe data changed.", 1, true))
    fx.env.Fire(page.band.refresh, "OnEnter")
    eq(Tip(fx.env), "Refresh|Recipe data changed.|Reads TradeSkillMaster's prices again.")
    fx.env.Fire(page.band.refresh, "OnLeave")

    for _, bad in ipairs({ { v = 99, at = 5, items = {} }, "text", { v = 1, at = "x", items = {} }, { v = 1, at = 5, items = { "junk" } } }) do
        fx.charData.craftDemand.scans.regular = bad
        fx.SetState("typical")
        ok(fx.Scanned() > 0, "a malformed or older record counts as none and is scanned")
        eq(fx.charData.craftDemand.scans.regular.v, fx.D.Store.VERSION, "and replaced")
    end
    fx.charData.craftDemand.scans = "junk"
    fx.keepScans = true
    fx.SetState("typical")
    eq(type(fx.charData.craftDemand.scans), "table", "a malformed scans table is replaced")

    fx.keepScans = false
    fx.SetState("scanning")
    eq(fx.charData.craftDemand.scans, nil, "an unfinished scan is not stored")
    eq(page.model.at, nil); ok(not page.panel.footerText:GetText():find("Scanned", 1, true), "and shows no scan time")
    while #fx.held > 0 do fx.StepScan() end
    eq(type(fx.charData.craftDemand.scans.regular), "table", "it is stored once it completes")
    fx.SetState("setup")
    eq(fx.charData.craftDemand.scans, nil, "a setup state stores nothing")
    fx.Done()
end

do
    local fx = Build({ state = "typical" })
    local SEP = fx.ns.UI.Style.SEP
    local page, D = fx.page, fx.D
    local function Reads()
        return #fx.tsm.asked - fx.Scanned()
    end
    local function Stored(item)
        local info = D.Store.Unpack(fx.charData.craftDemand.scans.regular, D.Catalog.Entries(), "regular")
        return info.byItem[item]
    end
    fx.env.RunTimers()
    local scanned, at, rows = fx.Scanned(), fx.charData.craftDemand.scans.regular.at, Names(page.panel)
    eq(Stored(1004).learned, false); eq(Stored(1001).learned, true)
    local record = fx.charData.craftDemand.scans.regular
    local before = Reads()
    fx.hubFx.Open("crafting"); fx.env.RunTimers()
    eq(Reads() - before, 12, "each show checks every item's learned flag once")
    eq(fx.charData.craftDemand.scans.regular, record, "nothing changed: the stored record is left alone")

    fx.tsm.items[1004].cost = 1000
    fx.tsm.items[1001].cost = nil
    fx.clock.now = fx.clock.now + 500
    D.Scan.STEP = 5
    fx.hold = true
    before = Reads()
    fx.env.Fire(page, "OnEvent", "NEW_RECIPE_LEARNED", 5004)
    fx.env.Fire(page, "OnEvent", "TRADE_SKILL_LIST_UPDATE")
    fx.env.RunTimers()
    eq(#fx.held, 1, "two events queue one pass"); eq(Reads(), before, "which reads nothing before its first step")
    for _, expected in ipairs({ 5, 10, 12 }) do
        local list = fx.held
        fx.held = {}
        for _, fn in ipairs(list) do fn() end
        eq(Reads() - before, expected, "a step reads at most STEP items")
    end
    eq(#fx.held, 0, "the pass ends after the last item")
    D.Scan.STEP = 200
    local ms, clock = 0, _G.debugprofilestop
    _G.debugprofilestop = function() ms = ms + 4 return ms end
    before = Reads()
    fx.env.Fire(page, "OnEvent", "NEW_RECIPE_LEARNED", 5004)
    fx.env.RunTimers()
    local list = fx.held
    fx.held = {}
    for _, fn in ipairs(list) do fn() end
    eq(Reads() - before, 1, "a pass step also stops once the shared frame budget is spent")
    while #fx.held > 0 do
        list = fx.held
        fx.held = {}
        for _, fn in ipairs(list) do fn() end
    end
    eq(Reads() - before, 12, "and the next steps finish the pass")
    _G.debugprofilestop = clock
    fx.hold = false
    fx.env.RunTimers()
    eq(fx.Scanned(), scanned, "no price or sales source is read again")
    eq(Stored(1004).learned, true, "a learned recipe is stored as learned"); eq(Stored(1001).learned, false, "and an unlearned one as not")
    eq(Stored(1004).tier, D.Logic.TIER.UNKNOWN, "tiers stay"); eq(Stored(1001).tier, D.Logic.TIER.PASS)
    eq(fx.charData.craftDemand.scans.regular.at, at, "the scan keeps its time")
    eq(Names(page.panel), rows, "the rows keep their order")
    eq(Plain(page.band.summary:GetText()), "3 pass" .. SEP .. "12 recipes")
    List.Each(page.panel, function(frame)
        local name = frame.ShowColumn and frame:Cell("name"):GetText()
        if name == "Recipe 4" then ok(frame:Cell("learned"):IsShown() and not frame.teachTool:IsShown(), "the row shows the check") end
        if name == "Recipe 1" then ok(not frame.learned, "the unlearned row loses it") end
    end)
    D.SetLearned("learned"); D.Page.Update(); fx.ns.Hub.Refresh(); fx.env.RunTimers()
    eq(Plain(page.band.summary:GetText()), "2 pass" .. SEP .. "9 recipes", "counts follow the new flags")
    eq(fx.ns.Hub.CountOf("crafting"), "2", "and so does the rail")

    fx.tsm.items[1001].cost = 1000
    fx.hold = true
    fx.env.Fire(page, "OnEvent", "NEW_RECIPE_LEARNED", 5001); fx.env.RunTimers()
    fx.hub:Hide()
    before = Reads()
    fx.StepScan()
    eq(Reads(), before, "a hidden page stops the pass"); eq(#fx.held, 0)
    eq(Stored(1001).learned, false)
    fx.hold = false
    fx.hubFx.Open("crafting"); fx.env.RunTimers()
    eq(Stored(1001).learned, true, "the next show catches up")
    fx.Done()
end

do
    local fx = Build({ state = "typical" })
    local D = fx.D
    local function Stored(item)
        return D.Store.Unpack(fx.charData.craftDemand.scans.regular, D.Catalog.Entries(), "regular").byItem[item]
    end
    fx.env.RunTimers()
    eq(Stored(1004).learned, false, "no TSM crafting value and an unknown spell")
    local known = {}
    fx.SetG("C_SpellBook", { IsSpellKnown = function(spell) return known[spell] == true end })
    known[5004] = true
    fx.hubFx.Open("crafting"); fx.env.RunTimers()
    eq(Stored(1004).learned, true, "a show reads the spellbook, no profession window needed")
    eq(Stored(1001).learned, true, "a TSM crafting value still counts")
    known[5004] = nil
    fx.SetG("C_SpellBook", { IsSpellKnown = function() error("no") end })
    fx.hubFx.Open("crafting"); fx.env.RunTimers()
    eq(Stored(1004).learned, false, "a failing spellbook call is not learned"); eq(#fx.errors, 0)
    fx.Done()
end
