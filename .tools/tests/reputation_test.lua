addon("Core/Reputation.lua")
local Rep = ns.Reputation
eq(Rep.TierIndex(-42000), 1); eq(Rep.TierIndex(2999), 4); eq(Rep.TierIndex(42999), 8)
eq(Rep.StandingLabel(9000), "Honored"); eq(Rep.EXALTED, 42000); eq(Rep.CAP, 42999)
local s = Rep.Standing({ reaction = 8, currentStanding = 42999, currentReactionThreshold = 42000, nextReactionThreshold = 42000 })
ok(s.capped, "exalted is capped"); eq(s.cur, 1); eq(s.max, 1)
_G.FACTION_BAR_COLORS = nil
local r, g, b = Rep.Color(6); ok(r and g and b, "fallback colour without FACTION_BAR_COLORS")
_G.FACTION_BAR_COLORS = { [6] = { r = 0, g = 0.6, b = 0.1 } }
r, g, b = Rep.Color(6); eq(r, 0); eq(g, 0.6); eq(b, 0.1)
eq(Rep.TierLabel(5), "Friendly"); eq(Rep.TierLabel(8), "Exalted")
eq(Rep.Reaction({ reaction = 3 }), 3); eq(Rep.Reaction({ label = "Honored" }), 6); eq(Rep.Reaction({ label = "?" }), 4); eq(Rep.Reaction(nil), 4)
local u = Rep.Standing(nil, 3500)
eq(u.label, "Friendly"); eq(u.reaction, 5); eq(u.value, 3500); eq(u.cur, 500); eq(u.max, 6000); ok(u.start, "undiscovered is start"); ok(not u.capped, "not capped")
local n = Rep.Standing(nil, true)
eq(n.label, "Neutral"); eq(n.cur, 0); eq(n.max, 3000)
local m = Rep.Standing({ reaction = 6, currentStanding = 10000, currentReactionThreshold = 9000, nextReactionThreshold = 21000 })
eq(m.label, "Honored"); eq(m.reaction, 6); eq(m.cur, 1000); eq(m.max, 12000); ok(not m.capped, "mid-tier not capped"); ok(not m.start, "discovered is not start")
