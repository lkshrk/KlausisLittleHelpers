addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/QuestFixes.lua"); addon("Features/RepFinder/Data/Hints.lua")
local F, H = ns.Data.RepFactions, ns.Data.RepHints
local LABELS = { Friendly = true, Honored = true, Revered = true, Exalted = true }
eq(#F, 8); eq(F[1].id, 2765); eq(F[8].notLive[2][2], 9378)
for _, f in ipairs(F) do
    eq(f.color, nil, f.name .. " has no colour of its own")
    ok(type(f.icon) == "string" and f.icon:find("^Interface\\Icons\\"), f.name .. " icon")
    ok(type(f.home) == "string" and #f.home > 0, f.name .. " home"); ok(type(f.start) == "number", f.name .. " start")
    for label, list in pairs(f.rewards) do ok(LABELS[label] and #list > 0, f.name .. " " .. label) end
end
eq(F[7].note, "Libram turn-ins give the Arcanum of Focus, Rapidity and Protection."); eq(next(F[7].rewards), nil)
eq(F[5].rewards.Friendly[1], "Darkspear Voodoo Seal"); eq(#F[5].rewards.Honored, 4)
eq(F[6].rewards.Exalted[1], "Defender of the Timbermaw")
eq(F[2].start, -3400); eq(F[6].start, -42000); eq(F[1].start, 0)
eq(ns.Data.RepQuestFixes[93828].minRep[2], 0)
eq(ns.Data.RepQuestFixes[98918].quest.npc, 275273)
ok(H[244425] and H[244425] == H[249722], "both Matriarch ids share a hint")
eq(H[14368].entrance.mapID, 1444); eq(H[14368].entrance.instanceID, 429); eq(H[14382].entrance.instanceID, 429); eq(H[14368].entrance.x, 0.590); eq(H[14382].entrance.y, 0.450)
eq(H[235903].entrance, nil)
for id, h in pairs(H) do
    ok(type(h.text) == "string" and #h.text > 20, id .. " text")
    local e = h.entrance
    ok(e == nil or (type(e.mapID) == "number" and e.x > 0 and e.x < 1 and e.y > 0 and e.y < 1 and type(e.name) == "string"), id .. " entrance")
end
eq(F[1].upcoming, nil, "Guardians of Hyjal has no raid announcement")
eq(F[3].id, 2819); eq(F[3].upcoming, nil, "The Watchers have no raid announcement")
