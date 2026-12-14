local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

local function Planned(opts, target)
    opts.atlases = "all"
    local fx = Build(opts)
    fx.Search(target or "8000")
    fx.Complete()
    fx.Pick(1)
    return fx
end

local function QuestRows(fx)
    local rows = {}
    local pool = fx.win.side.area.pools.quest
    for _, row in ipairs(pool and pool.all or {}) do
        if row:IsShown() then rows[#rows + 1] = row end
    end
    table.sort(rows, function(a, b) return a.points[1][5] > b.points[1][5] end)
    return rows
end

do
    local fx = Planned({ quests = true })
    local P, env, UI = fx.P, fx.env, fx.ns.UI
    local r = P.LastResult()
    local plan = (r.view or r).plan
    eq(#plan.quests, 2, "the plan includes both camp quests")
    local summary = P.Summary(r)
    eq(#summary.quests, 2, "the summary lists them as rows")
    local first = summary.quests[1]
    eq(first.quest.id, 100360); eq(first.quest.name, "You're Hired!")
    eq(first.text, "|cff9d9d9dIncludes |r|cffffff00[You're Hired!]|r|cff9d9d9d: +3,000 rep (hand in 3 stocked crates)|r", "the name is in the quest link style")
    eq(first.plain, "|cff9d9d9dIncludes You're Hired!: +3,000 rep (hand in 3 stocked crates)|r")
    ok(summary.text:find(first.plain, 1, true), "the joined text keeps every line")
    ok(not (summary.head or ""):find("Includes", 1, true) and not summary.tail:find("Includes", 1, true), "head and tail hold the other lines only")
    eq(first.quest.lines[1].left, "You're Hired!"); eq(first.quest.lines[1].gold, true)
    eq(first.quest.lines[2].left, "+3,000 reputation"); eq(first.quest.lines[3].left, "Hand in 3 stocked crates")
    eq(summary.quests[2].quest.lines[3].left, "Fulfill 3 writs")

    local side = fx.win.side
    local rows = QuestRows(fx)
    eq(#rows, 4, "two summary rows and the two Gain rows")
    ok(rows[1].text:GetText():find("[You're Hired!]", 1, true))
    eq(rows[1].points[1][5], -side.summary:GetStringHeight(), "the first quest row follows the text above it")
    eq(rows[2].points[1][5], rows[1].points[1][5] - rows[1]:GetHeight(), "the rows stack with no gap")
    ok(side.tail:GetText():find("Calculated:", 1, true), "the lines after the quests follow them: " .. side.tail:GetText())
    eq(side.tail.points[1][5], rows[2].points[1][5] - rows[2]:GetHeight())
    ok(not side.summary:GetText():find("Includes", 1, true), "the text above no longer repeats the quest lines")
    eq(rows[3].text:GetText(), "  You're Hired!", "the Gain breakdown names the quest")
    eq(rows[3].right:GetText(), "+3,000"); eq(rows[3].quest.id, 100360)

    env.Fire(rows[1], "OnEnter")
    eq(rows[1].hl:IsShown(), true, "a quest row has the hover wash")
    eq(#env.tooltip.lines, 4, "without a quest tooltip from the client the data tooltip shows")
    eq(env.tooltip.lines[4].left, "Accept it first: only hand-ins made while it is in your log are sure to count.", "a quest not in the log says to accept it first")
    eq(env.tooltip.lines[1].left, "You're Hired!")
    local gr, gg, gb = UI.Style.Color("gold")
    ok(env.tooltip.lines[1].r == gr and env.tooltip.lines[1].g == gg and env.tooltip.lines[1].b == gb, "gold title")
    eq(env.tooltip.lines[2].left, "+3,000 reputation"); eq(env.tooltip.lines[3].left, "Hand in 3 stocked crates")
    env.Fire(rows[1], "OnLeave")
    eq(rows[1].hl:IsShown(), false)

    local asked
    _G.GameTooltip.NumLines = function() return #env.tooltip.lines end
    _G.GameTooltip.SetHyperlink = function(_, link)
        asked = link
        if link == "quest:100360" then _G.GameTooltip:AddLine("Game quest title") end
    end
    env.Fire(rows[1], "OnEnter")
    eq(asked, "quest:100360", "the game's quest tooltip is asked for")
    eq(env.tooltip.lines[1].left, "Game quest title")
    eq(env.tooltip.lines[#env.tooltip.lines - 1].left, "Hand in 3 stocked crates", "with the reward and what is left added")
    eq(env.tooltip.lines[#env.tooltip.lines - 2].left, "+3,000 reputation")
    env.Fire(rows[1], "OnLeave")
    env.Fire(rows[2], "OnEnter")
    eq(asked, "quest:100362")
    eq(env.tooltip.lines[1].left, "Special Deliveries", "an empty game tooltip falls back to the data tooltip")
    env.Fire(rows[2], "OnLeave")
    _G.GameTooltip.SetHyperlink = function() error("no such link") end
    env.Fire(rows[2], "OnEnter")
    eq(env.tooltip.lines[1].left, "Special Deliveries", "and so does a failing one")
    env.Fire(rows[2], "OnLeave")

    local inserted, modified = {}, false
    _G.IsModifiedClick = function(action) return modified and action == "CHATLINK" end
    _G.GetQuestLink = function(id) return id == 100360 and "|cffffff00|Hquest:100360:60|h[You're Hired!]|h|r" or nil end
    _G.ChatEdit_InsertLink = function(link) inserted[#inserted + 1] = link; return true end
    env.Fire(rows[1], "OnMouseUp", "LeftButton")
    eq(#inserted, 0, "a plain click does nothing")
    modified = true
    env.Fire(rows[1], "OnMouseUp", "LeftButton")
    eq(inserted[1], "|cffffff00|Hquest:100360:60|h[You're Hired!]|h|r", "a chat-link click links the quest")
    env.Fire(rows[2], "OnMouseUp", "LeftButton")
    eq(#inserted, 1, "no link from the client, nothing inserted")
    _G.ChatFrameUtil = { InsertLink = function(link) inserted[#inserted + 1] = "util:" .. link; return true end }
    eq(UI.LinkQuest(100360), true)
    ok(inserted[2]:find("^util:"), "the client's ChatFrameUtil is preferred")
    _G.GetQuestLink = function() error("boom") end
    eq(UI.LinkQuest(100360), false, "a failing link call is swallowed")
    fx.Done()
end

do
    local fx = Planned({ quests = "titles" })
    local rows = QuestRows(fx)
    ok(rows[1].text:GetText():find("[You're Hired! (client)]", 1, true), "the client's quest title wins over the data name: " .. rows[1].text:GetText())
    eq(rows[1].quest.lines[1].left, "You're Hired! (client)")
    fx.Done()
end

do
    local fx = Planned({}, "600")
    eq(#QuestRows(fx), 0, "no camp quests, no quest rows")
    eq(fx.win.side.tail:GetText(), "", "and no tail text")
    ok(fx.win.side.summary:GetText():find("Calculated:", 1, true), "the summary stays one text")
    local receipt
    for _, row in ipairs(fx.win.lines) do
        if (row.text:GetText() or ""):find("Forged Delivery Receipt", 1, true) then receipt = row end
    end
    if receipt then eq(receipt.itemID, fx.ns.Data.DeliveryReceipt, "the receipt line shows the item tooltip") end
    fx.Done()
end
