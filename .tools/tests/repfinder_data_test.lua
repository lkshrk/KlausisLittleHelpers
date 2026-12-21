addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/QuestFixes.lua"); addon("Features/RepFinder/Data/Hints.lua"); addon("Features/RepFinder/Logic/Grouping.lua")
local F, H = ns.Data.RepFactions, ns.Data.RepHints
eq(#F, 50); eq(F[1].id, 2765); eq(F[8].notLive[2][2], 9378)
for _, f in ipairs(F) do
    eq(f.color, nil, f.name .. " has no colour of its own")
    ok(type(f.icon) == "string" and f.icon:find("^Interface\\Icons\\"), f.name .. " icon")
    ok(type(f.home) == "string" and #f.home > 0, f.name .. " home"); ok(type(f.start) == "number", f.name .. " start")
    eq(f.rewards, nil, f.name .. " reward items live in Rewards.lua")
end
local kindOf = {}
for _, id in ipairs({ 2765, 2747, 2819, 2778, 2779, 2758, 2826, 2782, 2827, 2641, 2740, 2787 }) do kindOf[id] = "forever" end
for _, id in ipairs({ 2799, 2798, 509, 510, 730, 729, 890, 889 }) do kindOf[id] = "battlegrounds" end
for _, id in ipairs({ 72, 47, 54, 69, 76, 81, 68, 530 }) do kindOf[id] = "cities" end
for _, id in ipairs({ 2586, 2587 }) do kindOf[id] = "writs" end
local kindKeys = {}
for _, k in ipairs(ns.RepFinderLogic.OVERVIEW_KINDS) do kindKeys[k.key] = true end
for _, f in ipairs(F) do
    ok(kindKeys[f.group], f.name .. " has a known group")
    eq(f.group, kindOf[f.id] or "classic", f.name .. " group")
end
eq(F[7].note, "Libram turn-ins give the Arcanum of Focus, Rapidity and Protection.")
eq(F[2].start, -3400); eq(F[6].start, -42000); eq(F[1].start, 0)
eq(ns.Data.RepQuestFixes[93828].minRep[2], 0)
eq(ns.Data.RepQuestFixes[98918].quest.npc, 275273)
local summit = ns.Data.RepQuestFixes[93314]
eq(summit.quest.npc, 278025, "The Gods of the Summit starts from Jereman"); eq(summit.rep[1][1], 2765); eq(summit.rep[1][2], 200); eq(summit.rep[2][1], 609)
for _, id in ipairs({ 99600, 99602 }) do eq(ns.Data.RepQuestFixes[id].rep[1][1], 2765, id .. " faction") end
eq(ns.Data.RepQuestFixes[99600].quest.npc, 278025, "Jereman gives The Darkness Below")
eq(ns.Data.RepQuestFixes[99602].quest.npc, 278025, "Jereman gives The Wild King Must Die")
local owl = ns.Data.RepQuestFixes[97267]
eq(owl.rep[1][1], 2819); eq(owl.rep[1][2], 1500); eq(owl.startItem, 275985, "the statuette starts its own quest"); eq(owl.repeatable, nil, "not sourced as repeatable")
eq(F[3].home, "Barrow Deeps entrance, Winterspring"); ok(F[3].note:find("Friendly") and F[3].note:find("1,500"), "The Watchers note names the trash cap and the statuette")
ok(F[1].note:find("Hyjal Summit") and F[1].note:find("250"), "Guardians of Hyjal note names the raid and the boss gain")
for _, id in ipairs({ 99199, 99200 }) do eq(ns.Data.RepQuestFixes[id].side, "Horde", id .. " side") end
for _, id in ipairs({ 92646, 92700, 93735, 92551 }) do eq(ns.Data.RepQuestFixes[id].side, "both", id .. " side (ForeverDB)") end
for _, id in ipairs({ 96241, 96259, 96260, 96294 }) do eq(ns.Data.RepQuestFixes[id].notRaces[1], "Tauren", id .. " excludes Tauren") end
for id, faction in pairs({ [96602] = 2740, [98476] = 2787 }) do eq(ns.Data.RepQuestFixes[id].maxRep[1], faction, id .. " cap faction"); eq(ns.Data.RepQuestFixes[id].maxRep[2], 9000, id .. " cap Honored") end
local CC = { [9248] = 9000, [8548] = 3000, [8572] = 9000, [8574] = 21000, [8573] = 42000 }
for id, value in pairs(CC) do eq(ns.Data.RepQuestFixes[id].minRep[1], 609, id .. " Cenarion gate"); eq(ns.Data.RepQuestFixes[id].minRep[2], value, id .. " Cenarion standing") end
for _, f in ipairs(F) do
    for _, range in ipairs(f.notLive or {}) do
        for id, fix in pairs(ns.Data.RepQuestFixes) do
            local own = (fix.minRep and fix.minRep[1] == f.id) or (fix.maxRep and fix.maxRep[1] == f.id)
            for _, reward in ipairs(fix.rep or {}) do own = own or reward[1] == f.id end
            ok(not (own and id >= range[1] and id <= range[2]), id .. " has no fix inside the notLive ranges of " .. f.name)
        end
    end
end
ok(H[12238] and H[12238].text:find("Maraudon") and H[12238].text:find("Theradras"), "Zaetar's Spirit appears in Maraudon after Theradras")
ok(H[244425] and H[244425] == H[249722], "both Matriarch ids share a hint")
local jereman = H[278025].entrance
eq(jereman.mapID, 2482, "Hyjal Summit is entered from Mount Hyjal"); eq(jereman.x, 0.89); eq(jereman.y, 0.32); eq(jereman.instanceID, 2981)
eq(H[14368].entrance.mapID, 1444); eq(H[14368].entrance.instanceID, 429); eq(H[14382].entrance.instanceID, 429); eq(H[14368].entrance.x, 0.590); eq(H[14382].entrance.y, 0.450)
eq(H[235903].entrance, nil)
ok(H[276170] and H[276170].text:find("Sky Enclave"), "Belanaa Windveil is in the Sky Enclave"); eq(H[276170].entrance, nil)
ok(H[252085] and H[252085].text:find("Violet Citadel"), "Archmage Celindra is in the Violet Citadel")
ok(H[268425] and H[268425].text:find("inn"), "Ranath Nightstride is in the inn")
ok(H[264265] and H[264265].text:find("Silver Enclave"), "Magus Olvek is in the Silver Enclave")
ok(H[269127] and H[269127].text:find("sewer gate"), "Image of Archmage Modera is at the sewer gate")
for id, h in pairs(H) do
    ok(type(h.text) == "string" and #h.text > 20, id .. " text")
    local e = h.entrance
    ok(e == nil or (type(e.mapID) == "number" and e.x > 0 and e.x < 1 and e.y > 0 and e.y < 1 and type(e.name) == "string"), id .. " entrance")
end
eq(F[1].upcoming, nil, "Guardians of Hyjal has no raid announcement")
eq(F[3].id, 2819); eq(F[3].upcoming, nil, "The Watchers have no raid announcement")
local NEW = {
    [2778] = "Windshapers", [2779] = "High Order", [2758] = "Nightclaw Druids", [2826] = "Brotherhood of the Horse",
    [2782] = "Bolder'ok Clan", [2827] = "Powderfuse", [2641] = "Emerald Wardens", [2740] = "Kirin Tor",
    [2787] = "Earthen Ring", [630] = "Ravasaur Trainers", [2586] = "Azeroth Commerce Authority", [2587] = "Durotar Supply and Logistics",
}
local seen, byId = {}, {}
for _, f in ipairs(F) do
    ok(not seen[f.id], f.id .. " is unique"); seen[f.id] = true; byId[f.id] = f
    ok(f.noQuests == nil or f.noQuests == true, f.name .. " noQuests")
    ok(f.side == nil or f.side == "Alliance" or f.side == "Horde", f.name .. " side")
end
for id, name in pairs(NEW) do eq(byId[id] and byId[id].name, name, id .. " name") end
local NO_QUESTS = { [2586] = true, [2587] = true, [2641] = true, [270] = true, [749] = true }
for id, f in pairs(byId) do eq(f.noQuests, NO_QUESTS[id], f.name .. " noQuests only where no quest is live") end
eq(byId[2641].note, "Its missions are not in WoW Forever."); ok(#byId[2641].notLive > 0, "Emerald Wardens keeps its notLive record")
eq(byId[2586].note, "Reputation comes from Craftsman's Writs and Waylaid Crates."); eq(byId[2587].note, byId[2586].note)
eq(byId[2827].start, 500); eq(byId[2778].side, "Horde"); eq(byId[2779].side, "Alliance"); eq(byId[2827].side, nil)
local WAVE2 = {
    { 609, "Cenarion Circle" }, { 910, "Brood of Nozdormu" }, { 270, "Zandalar Tribe" }, { 59, "Thorium Brotherhood" },
    { 471, "Wildhammer Clan" }, { 93, "Magram Clan Centaur" }, { 92, "Gelkis Clan Centaur" }, { 349, "Ravenholdt" },
    { 87, "Bloodsail Buccaneers" }, { 21, "Booty Bay" }, { 369, "Gadgetzan" }, { 470, "Ratchet" }, { 577, "Everlook" },
    { 589, "Wintersaber Trainers" }, { 749, "Hydraxian Waterlords" }, { 909, "Darkmoon Faire" },
    { 72, "Stormwind" }, { 47, "Ironforge" }, { 54, "Gnomeregan Exiles" }, { 69, "Darnassus" },
    { 76, "Orgrimmar" }, { 81, "Thunder Bluff" }, { 68, "Undercity" }, { 530, "Darkspear Trolls" },
    { 509, "The League of Arathor" }, { 510, "The Defilers" }, { 730, "Stormpike Guard" }, { 729, "Frostwolf Clan" },
    { 890, "Silverwing Sentinels" }, { 889, "Warsong Outriders" },
}
eq(#F, 20 + #WAVE2, "every faction after the first twenty is pinned in order")
for i, want in ipairs(WAVE2) do eq(F[20 + i].id, want[1], want[2] .. " in display order"); eq(F[20 + i].name, want[2], want[1] .. " name") end
eq(byId[471].side, "Alliance"); eq(byId[589].side, "Alliance"); eq(byId[609].side, nil); eq(byId[87].side, nil)
local function covered(f, id)
    for _, r in ipairs(f.notLive or {}) do if id >= r[1] and id <= r[2] then return true end end
    return false
end
for _, id in ipairs({ 8556, 8558, 8579, 8595, 8689, 8712, 8733, 8736, 8742, 8743, 8791, 8801, 8802, 8446, 8447, 9023 }) do ok(covered(byId[609], id), id .. " is not live for the Cenarion Circle") end
for _, id in ipairs({ 8548, 8572, 8574, 8687, 8731, 8737, 8739, 8740, 8770, 8787, 8800, 8804, 8319, 8829, 8856, 9338, 8304, 9248, 9419, 28, 8382, 8496 }) do ok(not covered(byId[609], id), id .. " stays listed for the Cenarion Circle") end
for _, id in ipairs({ 8305, 8519, 8544, 8555, 8562, 8575, 8669, 8728, 8730, 8733, 8736, 8741, 8761, 8784, 8789, 8791, 8801, 8802, 9250, 9271 }) do ok(covered(byId[910], id), id .. " is not live for the Brood") end
for _, id in ipairs({ 8286, 8288, 8301, 8302, 8303 }) do ok(not covered(byId[910], id), id .. " (Baristolth) stays listed for the Brood") end
eq(byId[910].start, -42000); eq(byId[93].start, 2000); eq(byId[92].start, 2000); eq(byId[471].start, 150)
ok(byId[87].start < 0, "Bloodsail starts below Neutral")
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua")
local bloodsail = ns.RepFinderLogic.Standing(nil, byId[87].start)
eq(bloodsail.label, "Hated", "Bloodsail's start is labelled by its tier"); eq(bloodsail.reaction, 1); eq(bloodsail.cur, 35500)
ok(byId[909].note:find("^In town one week a month%."), "Darkmoon Faire says when it is in town")
local fx = ns.Data.RepQuestFixes
local MAGRAM = { 92841, 92844, 92846, 92847, 92873, 92893, 92894, 93066, 93072, 93129, 93188, 93196 }
local GELKIS = { 93034, 93035, 93037, 93041, 93044, 93045, 93058, 93062, 93122, 93125, 93128 }
for _, id in ipairs(MAGRAM) do eq(fx[id] and fx[id].minRep[1], 93, id .. " Magram gate"); eq(fx[id] and fx[id].minRep[2], 9000, id .. " needs Magram Honored") end
for _, id in ipairs(GELKIS) do eq(fx[id] and fx[id].minRep[1], 92, id .. " Gelkis gate"); eq(fx[id] and fx[id].minRep[2], 9000, id .. " needs Gelkis Honored") end
for _, id in ipairs({ 92743, 92754, 92818, 92755, 92814, 92817, 1367, 1368, 1382, 1385 }) do eq(fx[id], nil, id .. " keeps Questie's data") end
for _, id in ipairs({ 92841, 92844, 92846, 92847, 92873, 92893, 92894, 93066, 93196, 93035, 93037, 93044, 93045, 93062, 93125, 96782 }) do
    eq(fx[id] and fx[id].side, "both", id .. " side (ATT and ForeverDB)")
end
eq(fx[93122].side, "both", "Checking Things Out is open to both sides like the rest of its chain")
for _, fix in pairs(fx) do ok(not (fix.maxRep and (fix.maxRep[1] == 92 or fix.maxRep[1] == 93)), "the centaur rivalry gates no quest") end
for _, id in ipairs({ 8041, 8240, 9208, 9210, 8053, 8184, 8195 }) do ok(covered(byId[270], id), id .. " is not live for the Zandalar Tribe") end
for _, id in ipairs({ 6642, 6646, 7604, 7736, 7737, 8241, 8242, 8858 }) do ok(covered(byId[59], id), id .. " is not live for the Thorium Brotherhood") end
for _, id in ipairs({ 7652, 7659, 7701, 7704, 7722, 7729 }) do ok(not covered(byId[59], id), id .. " stays listed for the Thorium Brotherhood") end
for _, id in ipairs({ 6641, 6647, 7735, 7738, 8240, 8243, 8857, 8859 }) do ok(not covered(byId[59], id), id .. " is outside the Thorium range edges") end
ok(covered(byId[749], 7486), "7486 is not live for the Hydraxian Waterlords")
for _, id in ipairs({ 7485, 7487 }) do ok(not covered(byId[749], id), id .. " is outside the Hydraxian range") end
for _, f in ipairs({ 471, 93, 92, 349, 87, 589, 909 }) do eq(byId[f].notLive, nil, byId[f].name .. " has no quest marked not live") end
for _, npc in ipairs({ 14829, 14832, 14833, 14841 }) do
    ok(H[npc] and H[npc].text:find("Elwynn Forest") and H[npc].text:find("Mulgore"), npc .. " hint names both faire sites")
    eq(H[npc].entrance, nil, npc .. " has no entrance")
end
ok(H[14829] == H[14833], "the faire givers share one hint")
local RAID_NOTES = {
    [270] = "Most of its reputation came from Zul'Gurub. Neither Zul'Gurub nor its quests are in WoW Forever.",
    [749] = "Most of its reputation came from Molten Core. Neither Molten Core nor its quest is in WoW Forever.",
}
for id, note in pairs(RAID_NOTES) do
    eq(byId[id].noQuests, true, byId[id].name .. " lists no quests"); ok(#byId[id].notLive > 0, byId[id].name .. " keeps its notLive record")
    eq(byId[id].note, note, byId[id].name .. " note")
end
local KIN = { steamwheedle = { 21, 369, 470, 577, 2827 }, ["alliance-cities"] = { 72, 47, 54, 69 }, ["horde-cities"] = { 76, 81, 68, 530 } }
local kinOf = {}
for kin, ids in pairs(KIN) do for _, id in ipairs(ids) do kinOf[id] = kin end end
for _, f in ipairs(F) do eq(f.kin, kinOf[f.id], f.name .. " kin") end
for _, id in ipairs(KIN["alliance-cities"]) do eq(byId[id].side, "Alliance", id .. " side"); eq(byId[id].start, 3100, id .. " start") end
for _, id in ipairs(KIN["horde-cities"]) do eq(byId[id].side, "Horde", id .. " side") end
eq(byId[68].start, 500, "Undercity starts Neutral 500 for most races"); eq(byId[76].start, 3100)
for _, id in ipairs({ 21, 369, 470, 577 }) do eq(byId[id].side, nil, id .. " is both sides"); eq(byId[id].start, 500, id .. " start") end
local icons = {}
for _, f in ipairs(F) do ok(not icons[f.icon] or f.id == 92 or f.id == 93, f.name .. " icon is its own"); icons[f.icon] = true end
ok(covered(byId[21], 8857) and covered(byId[369], 8585) and covered(byId[369], 8586), "the goblin AQ and Isle of Dread quests are not live")
for _, id in ipairs({ 72, 47, 54, 69 }) do ok(covered(byId[id], 7781) and covered(byId[id], 7782), id .. " Lord of Blackrock not live") end
for _, id in ipairs({ 76, 81, 68, 530 }) do ok(covered(byId[id], 7783) and covered(byId[id], 7784), id .. " Lord of Blackrock not live") end
local SIGNETS = {
    [72] = { 8814, 8837, { 8814, 8822, 8836, 8837 } }, [47] = { 8813, 8835, { 8813, 8821, 8834, 8835 } },
    [54] = { 8812, 8839, { 8812, 8820, 8838, 8839 } }, [69] = { 8811, 8831, { 8811, 8819, 8830, 8831 } },
    [76] = { 8815, 8841, { 8815, 8823, 8840, 8841 } }, [81] = { 8818, 8843, { 8818, 8825, 8842, 8843 } },
    [68] = { 8817, 8833, { 8817, 8826, 8832, 8833 } }, [530] = { 8816, 8845, { 8816, 8824, 8844, 8845 } },
}
for id, signets in pairs(SIGNETS) do
    local low, high = signets[1], signets[2]
    for _, quest in ipairs(signets[3]) do ok(covered(byId[id], quest), quest .. " Commendation Signet not live for " .. id) end
    ok(not covered(byId[id], low - 1) and not covered(byId[id], high + 1), id .. " signet range ends at " .. low .. "-" .. high)
    local inside = 0
    for _, range in ipairs(byId[id].notLive) do
        if range[1] <= high and range[2] >= low then inside = inside + 1; eq(range[1], low, id .. " range start"); eq(range[2], high, id .. " range end") end
    end
    eq(inside, 1, id .. " has one signet range")
end
for _, id in ipairs({ 7796, 7801, 7806, 7812 }) do for _, f in ipairs(KIN["alliance-cities"]) do ok(not covered(byId[f], id), id .. " Additional Runecloth stays listed") end end
for _, id in ipairs({ 509, 510, 730, 729, 890, 889 }) do eq(byId[id].notLive, nil, id .. " has no quest marked not live"); ok(byId[id].note, id .. " note") end
eq(ns.Data.RepQuestFixes[97281].startItem, 277661, "A Simmering Storm starts from the Dull Storm Orb")
eq(ns.Data.RepQuestFixes[97183].quest.npc, 14566, "the Ancient Equine Spirit offers Blessed Arcanite Barding")
ok(H[14338] and H[14338].entrance == H[14368].entrance, "Knot Thimblejack is entered through Dire Maul")
eq(H[4508].entrance.mapID, 1413, "Razorfen Kraul is entered in the Barrens")
eq(H[4508].entrance.instanceID, 47, "the Razorfen Kraul entrance leads into Razorfen Kraul")
eq(H[12238].entrance.mapID, 1443, "Maraudon is entered in Desolace")
eq(H[12238].entrance.instanceID, 349, "the Maraudon entrance leads into Maraudon")
