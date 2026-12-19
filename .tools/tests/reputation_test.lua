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
eq(Rep.Reaction({ reaction = 3 }), 3); eq(Rep.Reaction({}), 4, "an empty standing counts as Neutral"); eq(Rep.Reaction(nil), 4)
local u = Rep.Standing(nil, 3500)
eq(u.label, "Friendly"); eq(u.reaction, 5); eq(u.value, 3500); eq(u.cur, 500); eq(u.max, 6000); ok(not u.capped, "not capped")
local n = Rep.Standing(nil, true)
eq(n.label, "Neutral"); eq(n.cur, 0); eq(n.max, 3000)
local m = Rep.Standing({ reaction = 6, currentStanding = 10000, currentReactionThreshold = 9000, nextReactionThreshold = 21000 })
eq(m.label, "Honored"); eq(m.reaction, 6); eq(m.cur, 1000); eq(m.max, 12000); ok(not m.capped, "mid-tier not capped");

addon("Core/Plain.lua")
ns.Data = ns.Data or {}
ns.Data.RepFactions = { { id = 77, name = "Data Name" } }
_G.issecretvalue = nil
_G.C_Reputation = { GetFactionDataByID = function(id) return id == 5 and { name = "Client Name" } or nil end }
eq(Rep.FactionName(5), "Client Name", "the client name wins")
eq(Rep.FactionName(77), "Data Name", "else the data name")
eq(Rep.FactionName(9), nil, "else nil")
local hidden = {}
_G.issecretvalue = function(v) return v == hidden end
_G.C_Reputation = { GetFactionDataByID = function() return { name = hidden } end }
eq(Rep.FactionName(77), "Data Name", "a secret name falls back to the data name")
eq(Rep.FactionName(9), nil, "a secret name with no data name is nil")
_G.issecretvalue = nil
_G.C_Reputation = nil
eq(Rep.FactionName(77), "Data Name", "no API: the data name")

_G.UnitRace = function() return "Human", "Human" end
local race, raceName = Rep.PlayerRace()
eq(race, "Human"); eq(raceName, "Human")
_G.issecretvalue = function(v) return v == "Human" end
eq(Rep.PlayerRace(), nil, "a secret race reads as no race")
_G.issecretvalue, _G.UnitRace = nil, nil
eq(Rep.PlayerRace(), nil, "no API: no race")
local free = Rep.RaceFree({ [1] = { "Human" }, [2] = { "Dwarf" }, [3] = "junk" }, "Human")
eq(free[1], true); eq(free[2], nil); eq(free[3], nil)
eq(Rep.RaceFree({ [2] = { "Dwarf" } }, "Human"), nil, "no exempt item for the race")
