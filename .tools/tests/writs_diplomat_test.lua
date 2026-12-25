addon("Core/UI.lua")
ns.RegisterFeature = function() end
for _, file in ipairs({ "WritCrateSearch", "WritCrateState", "WritCrateQuests", "WritCrateHistory", "WritPlanCore", "WritPlanOptions",
    "WritPlanPrice", "WritPlanText" }) do
    addon("Features/WritCrate/" .. file .. ".lua")
end
local P, W, Rep = ns.WritPlanner, ns.WritState, ns.Reputation
local percent, known = 0, true
Rep.BonusPercent = function() return percent, known end
ns.GetSettings = function() return {} end

local writs, prices = {}, {}
local REPS = { 175, 225, 300 }
for i = 1, 45 do
    writs[i] = { questID = i, writID = 100 + i, itemID = 200 + i, name = "W" .. i, item = "I", qty = 1, rep = REPS[i % 3 + 1],
        tier = "t" .. i, zone = i % 5 }
    prices[100 + i], prices[200 + i] = 60 + i * 37 % 101, 10
end
writs[1].rep = 175
local quests, observed
W.Snapshot = function()
    return { data = { Writs = writs, WaylaidCrates = {} }, prices = prices, owned = {}, done = {}, quests = quests, observed = observed }
end
W.Standing = function() return { standingID = 4, current = 0 } end
local function Plan(target) return P.Calculate(nil, nil, "rep", tostring(target)) end

local plain = Plan(3300).options[1].plan
percent = 10
local raised = Plan(3300)
eq(raised.target, 3300, "the target stays what was typed")
ok(raised.options[1].plan.cost < plain.cost, "the bonus buys fewer writs"); eq(raised.options[1].plan.short, 0)

for _, p in ipairs({ 2, 4, 6, 8, 10 }) do
    percent = p
    for target = 100, 6100, 400 do
        for _, o in ipairs(Plan(target).options) do
            local sum = 0
            for _, line in ipairs(o.plan.lines) do sum = sum + Rep.WithBonus(line.ref.rep) * line.count end
            if o.plan.gain < target or o.plan.short ~= 0 or sum ~= o.plan.gain then
                ok(false, ("%d%% to %d: gain %d, lines %d, short %d"):format(p, target, o.plan.gain, sum, o.plan.short))
            end
        end
    end
end

percent = 10
local tiebreak = ns.WritSearch.Tiebreak
ns.WritSearch.Tiebreak = function(plan)
    plan.lines = { plan.lines[1] }
    return plan
end
eq(Plan(3300).options[1].plan.short, 0, "a swap that loses the target to rounding is dropped")
ns.WritSearch.Tiebreak = tiebreak

local at = P.CheapestAt(raised, prices, {})
eq(at.gain, raised.options[1].plan.gain, "the price check counts the same rep")
quests = { { key = "special", name = "Special Deliveries", rep = 4000, favor = 30, kind = "writ", need = 0 } }
local withQuest = Plan(4400).options[1].plan
eq(withQuest.gain, 4400, "the one-time quest is raised too"); eq(#withQuest.lines, 0); eq(withQuest.short, 0)
ok(P.QuestLine(quests[1], "rep"):find("+4,400 rep", 1, true), "and shown raised")
ok(P.QuestLine(quests[1], "favor"):find("+30 Favor", 1, true), "Favor has no bonus")
quests = nil

local row = writs[1]
local function Learned() return W.BuildCandidates(W.Snapshot()).writs[1].rep end
local learner = W.Learner.New({ data = { Writs = writs }, observed = function() return {} end })
local function HandIn(gain)
    learner:OnQuestComplete(1, { standingID = 5, current = 100, total = 100 })
    learner:OnTurnedIn(1, 10)
    return learner:OnFaction({ standingID = 5, current = 100 + gain, total = 100 + gain })[1]
end
local event = HandIn(192)
eq(event.rep, 175, "a measured gain is learned without the bonus")
observed = W.Observe({}, event); eq(Learned(), 175); eq(observed.writRep.t1.plain, true)
observed = { writRep = { t1 = { rep = 200, base = 175 } } }
eq(Learned(), row.rep, "an amount learned before KLH knew the bonus may already hold it")
percent = 0; eq(Learned(), 200, "without the talent it still counts")
known = false; eq(HandIn(192), nil, "nothing is learned while the talent cannot be read")
