addon("Features/Soulstone/SoulstoneLogic.lua")
local S = ns.Soulstone
ok(S ~= nil, "module loaded")

eq(S.COOLDOWN, 1800); eq(S.CHAT_GAP, 60)
for _, c in ipairs({ "PRIEST", "PALADIN", "SHAMAN", "DRUID" }) do ok(S.REZ_CLASSES[c], c .. " resurrects") end
eq(S.REZ_CLASSES.WARLOCK, nil); eq(S.REZ_CLASSES.MAGE, nil); eq(S.REZ_CLASSES.WARRIOR, nil)

local function Member(guid, name, class, extra)
    local m = { guid = guid, name = name, class = class }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
end

local function Known()
    local tracker = S.NewTracker()
    for _, guid in ipairs({ "w1", "w2" }) do tracker:OnUsed(guid, -5000) end
    return tracker
end

local function Snap(over)
    local s = {
        instance = "party", allowed = "both", inCombat = false, now = 1000, player = "me",
        members = {
            Member("me", "Anduin", "PALADIN"),
            Member("w1", "Gul'dan", "WARLOCK"),
        },
        tracker = Known(),
    }
    for k, v in pairs(over or {}) do s[k] = v end
    return s
end

local r = S.Evaluate(Snap())
ok(r ~= nil, "shows in party")
eq(r.lines, nil, "rows replace lines")
eq(#r.rows, 2)
eq(r.rows[1], "No Soulstone on healer")
eq(r.rows[2], "Ready: Gul'dan")
eq(r.suggest, "Anduin"); eq(r.selfWarlock, false)
eq(#r.readyWarlocks, 1); eq(r.readyWarlocks[1], "Gul'dan")
eq(r.announce, "Soulstone ready (Gul'dan), no healer has one.")
eq(#r.whispers, 1)
eq(r.whispers[1].target, "Gul'dan")
eq(r.whispers[1].text, "Your soulstone is ready; no healer has one. Suggest: Anduin.")

do
    local priest = Member("h", "Benedictus", "PRIEST", { isHealer = true })
    local lock = Member("w1", "Gul'dan", "WARLOCK")
    local mixed = S.Evaluate(Snap({ members = { priest, Member("d", "Malfurion", "DRUID"), lock } }))
    eq(mixed and mixed.suggest, "Malfurion", "a priest healer is never suggested")
    local none, reason = S.Evaluate(Snap({ members = { priest, lock } }))
    eq(none, nil, "a priest alone gives no reminder")
    ok(reason and reason:find("priests are not suggested", 1, true), "reason names the priest rule")
    eq(S.Evaluate(Snap({ members = { Member("h", "Benedictus", "PRIEST", { hasStone = true }), Member("d", "Malfurion", "DRUID"), lock } })), nil,
        "a stone already on a priest still covers")
end

do
    local druid = Member("d", "Malfurion", "DRUID")
    local w1, w2 = Member("w1", "Gul'dan Draenor", "WARLOCK"), Member("w3", "Kanrethad", "WARLOCK")
    local both = S.Evaluate(Snap({ members = { druid, w2, w1 } }))
    eq(table.concat(both.rows, "|"), "No Soulstone on healer|Ready: Gul'dan|Not seen: Kanrethad", "known ones first")
    eq(#both.whispers, 2); eq(both.whispers[1].target, "Gul'dan Draenor")
    eq(both.whispers[1].text, "Your soulstone is ready; no healer has one. Suggest: Malfurion.")
    eq(both.whispers[2].target, "Kanrethad")
    eq(both.whispers[2].text, "No healer has a soulstone. If yours is ready, suggest: Malfurion.", "a guess is not called ready")
    eq(both.announce, "Soulstone ready (Gul'dan Draenor), no healer has one.")
    local unseen = S.Evaluate(Snap({ members = { druid, w2 } }))
    eq(table.concat(unseen.rows, "|"), "No Soulstone on healer|Not seen: Kanrethad")
    eq(#unseen.whispers, 1); eq(unseen.announce, "No healer has a soulstone.", "chat claims no ready stone")

    local far = Member("p", "Uther", "PALADIN", { visible = false })
    local shown, reason, unsure = S.Evaluate(Snap({ members = { druid, far, w1 } }))
    eq(shown, nil); eq(unsure, true, "too far away: ask again"); ok(reason:find("too far away", 1, true))
    unsure = select(3, S.Evaluate(Snap({ members = { far, Member("s", "Thrall", "SHAMAN", { hasStone = true }), w1 } })))
    eq(unsure, nil, "a stone in sight settles it")
    unsure = select(3, S.Evaluate(Snap({ members = { druid, far } })))
    eq(unsure, nil, "no warlock: nothing to wait for")
end

ok(S.Evaluate(Snap({ instance = "raid" })) ~= nil, "shows in raid")
eq(S.Evaluate(Snap({ instance = "raid", allowed = "party" })), nil, "raid off when dungeons only")
eq(S.Evaluate(Snap({ instance = "party", allowed = "raid" })), nil, "party off when raids only")
ok(S.Evaluate(Snap({ instance = "party", allowed = "party" })) ~= nil)
ok(S.Evaluate(Snap({ instance = "raid", allowed = "raid" })) ~= nil)
for _, t in ipairs({ "none", "pvp", "arena", "scenario" }) do
    eq(S.Evaluate(Snap({ instance = t })), nil, "hidden in " .. t)
end
eq(S.Evaluate(Snap({ inCombat = true })), nil, "hidden in combat")
eq(S.Evaluate(Snap({ instance = "raid", inCombat = true })), nil, "ready check in combat shows nothing")

eq(S.Evaluate(Snap({ members = { Member("me", "Anduin", "PALADIN"), Member("x", "Garrosh", "WARRIOR") } })), nil, "no warlock")
eq(S.Evaluate(Snap({ player = "w1", members = {
    Member("w1", "Gul'dan", "WARLOCK", { ownReady = true }), Member("m", "Jaina", "MAGE") } })), nil, "warlock + mage: no rez class")
eq(S.Evaluate(Snap({ members = { Member("me", "Anduin", "PALADIN", { hasStone = true }), Member("w1", "Gul'dan", "WARLOCK") } })), nil, "covered")
eq(S.Evaluate(Snap({ members = {
    Member("me", "Anduin", "PALADIN"), Member("d", "Malfurion", "DRUID", { hasStone = true }), Member("w1", "Gul'dan", "WARLOCK") } })), nil,
    "any rez member with a stone covers")
ok(S.Evaluate(Snap({ members = {
    Member("me", "Anduin", "PALADIN"), Member("x", "Garrosh", "WARRIOR", { hasStone = true }), Member("w1", "Gul'dan", "WARLOCK") } })) ~= nil,
    "stone on a warrior does not cover")

local tr = S.NewTracker()
eq(tr:State("unknown", 0), "unknown", "a use never seen is not called ready")
tr:OnUsed("w1", 100)
eq(tr:State("w1", 100), "cooldown")
eq(tr:State("w1", 100 + 1799), "cooldown")
eq(tr:State("w1", 100 + 1800), "ready", "ready after 30 min")
eq(tr:State("w2", 200), "unknown", "other guids unaffected")
tr:OnUsed("w1", 100)
eq(tr:State("w1", 1899), "cooldown", "same time is harmless")
tr:OnUsed("w1", 50)
eq(tr:State("w1", 1899), "cooldown", "older time does not move the cooldown back")
eq(tr:State("w1", 1900), "ready")
tr:OnUsed("w1", 500)
eq(tr:State("w1", 2299), "cooldown", "newer time moves it forward")

local used = S.NewTracker()
used:OnUsed("w1", 900)
eq(S.Evaluate(Snap({ tracker = used })), nil, "other warlock on cooldown")
eq(S.Evaluate(Snap({ tracker = used, members = { Member("me", "Anduin", "PALADIN") } })), nil, "warlock left")
eq(S.Evaluate(Snap({ tracker = used })), nil, "rejoined warlock keeps its cooldown")
ok(S.Evaluate(Snap({ tracker = used, now = 900 + 1800 })) ~= nil, "ready again after cooldown")

local selfSnap = function(ownReady, tracker)
    return Snap({ player = "me", tracker = tracker, members = {
        Member("me", "Gul'dan", "WARLOCK", { ownReady = ownReady }),
        Member("p", "Uther", "PALADIN"),
        Member("s", "Thrall", "SHAMAN", { isHealer = true }),
    } })
end
local own = S.NewTracker()
own:OnUsed("me", 1000)
local rs = S.Evaluate(selfSnap(true, own))
ok(rs ~= nil, "own warlock uses ownReady, not the tracker")
eq(rs.selfWarlock, true)
eq(rs.suggest, "Thrall", "healer first")
eq(#rs.rows, 2, "no Ready row for yourself")
eq(rs.rows[1], "No Soulstone on healer")
eq(rs.rows[2], "Put your soulstone on Thrall")
eq(#rs.whispers, 0, "never whispers yourself")
eq(rs.announce, "Soulstone ready (Gul'dan), no healer has one.")
eq(S.Evaluate(selfSnap(false, S.NewTracker())), nil, "own stone not ready")
eq(S.Evaluate(selfSnap(nil, S.NewTracker())), nil, "own row without ownReady is not ready")

local rn = S.Evaluate(Snap({ members = {
    Member("me", "Anduin", "PALADIN"),
    Member("p", "Uther", "PALADIN"),
    Member("w1", "Gul'dan-Draenor", "WARLOCK"),
    Member("w2", "Kanrethad", "WARLOCK"),
} }))
eq(rn.suggest, "Anduin", "first rez member without roles")
eq(#rn.rows, 3, "one row per ready warlock")
eq(rn.rows[2], "Ready: Gul'dan", "rows show the first name only")
eq(rn.rows[3], "Ready: Kanrethad")
eq(rn.announce, "Soulstone ready (Gul'dan-Draenor, Kanrethad), no healer has one.")
eq(#rn.whispers, 2)
eq(rn.whispers[1].target, "Gul'dan-Draenor", "realm kept in whisper target")
eq(rn.whispers[2].target, "Kanrethad")

local mixed = Snap({ player = "me", members = {
    Member("me", "Gul'dan", "WARLOCK", { ownReady = true }),
    Member("w2", "Kanrethad", "WARLOCK"),
    Member("p", "Uther", "PALADIN", { isHealer = true }),
} })
local rm = S.Evaluate(mixed)
eq(rm.selfWarlock, true)
eq(#rm.rows, 3); eq(rm.rows[2], "Put your soulstone on Uther"); eq(rm.rows[3], "Ready: Kanrethad", "other ready warlocks follow")
eq(#rm.whispers, 1); eq(rm.whispers[1].target, "Kanrethad")
eq(rm.whispers[1].text, "Your soulstone is ready; no healer has one. Suggest: Uther.")

local th = S.NewThrottle()
ok(th:Allow("combat1", 0), "first trigger")
eq(th:Allow("combat1", 100), false, "once per trigger")
eq(th:Allow("ready1", 30), false, "60 s gap")
ok(th:Allow("ready1", 60), "after the gap")
eq(th:Allow("ready2", 119), false)
ok(th:Allow("ready2", 120))

eq(S.WARLOCK_LEVEL, 18)
eq(S.REZ_LEVEL.PRIEST, 10); eq(S.REZ_LEVEL.PALADIN, 12); eq(S.REZ_LEVEL.SHAMAN, 12); eq(S.REZ_LEVEL.DRUID, 20)
local function Lv(rezClass, rezLevel, lockLevel)
    return S.Evaluate(Snap({ members = {
        Member("me", "Anduin", rezClass, { level = rezLevel }),
        Member("w1", "Gul'dan", "WARLOCK", { level = lockLevel }),
    } }))
end
eq(Lv("PALADIN", 60, 17), nil, "warlock under 18 has no stone")
ok(Lv("PALADIN", 60, 18) ~= nil, "warlock at 18")
eq(S.REZ_LEVEL.PRIEST, 10)
eq(Lv("PALADIN", 11, 60), nil); ok(Lv("PALADIN", 12, 60) ~= nil)
eq(Lv("SHAMAN", 11, 60), nil); ok(Lv("SHAMAN", 12, 60) ~= nil)
eq(Lv("DRUID", 19, 60), nil, "druid needs Rebirth at 20"); ok(Lv("DRUID", 20, 60) ~= nil)
local low = S.Evaluate(Snap({ members = {
    Member("d", "Lowbie", "DRUID", { level = 15, isHealer = true }),
    Member("me", "Anduin", "PALADIN", { level = 60 }),
    Member("w1", "Gul'dan", "WARLOCK", { level = 60 }),
} }))
eq(low.suggest, "Anduin", "a rez class under its level is never suggested")
eq(S.Evaluate(Snap({ members = {
    Member("d", "Lowbie", "DRUID", { level = 15, hasStone = true }),
    Member("me", "Anduin", "PALADIN", { level = 60 }),
    Member("w1", "Gul'dan", "WARLOCK"),
} })) ~= nil, true, "a stone on a rez class under its level does not cover")

eq(S.Evaluate(Snap({ members = {
    Member("me", "Anduin", "PALADIN"), Member("w1", "Gul'dan", "WARLOCK", { connected = false }) } })), nil, "offline warlock skipped")
eq(S.Evaluate(Snap({ members = {
    Member("me", "Anduin", "PALADIN", { connected = false }), Member("w1", "Gul'dan", "WARLOCK") } })), nil, "offline healer skipped")
local off = S.Evaluate(Snap({ members = {
    Member("h", "Offline", "DRUID", { connected = false, isHealer = true }),
    Member("me", "Anduin", "PALADIN"),
    Member("w1", "Gul'dan", "WARLOCK"),
    Member("w2", "Gone", "WARLOCK", { connected = false }),
} }))
eq(off.suggest, "Anduin", "never suggest an offline player")
eq(#off.whispers, 1); eq(off.whispers[1].target, "Gul'dan", "never whisper an offline player")
eq(S.Evaluate(Snap({ members = {
    Member("me", "Anduin", "PALADIN"), Member("p", "Far", "PALADIN", { visible = false }), Member("w1", "Gul'dan", "WARLOCK") } })), nil,
    "an unseen rez member makes the buff state unknown")
ok(S.Evaluate(Snap({ members = {
    Member("me", "Anduin", "PALADIN"), Member("x", "Far", "WARRIOR", { visible = false }), Member("w1", "Gul'dan", "WARLOCK") } })) ~= nil,
    "an unseen non-rez member does not matter")

eq(S.PEER_TTL, 300)
local peers = S.NewPeers()
ok(peers:Elected("Player-1-B", 0), "alone you are elected")
peers:Seen("Player-1-C", 10)
ok(peers:Elected("Player-1-B", 10), "lower than every peer")
peers:Seen("Player-1-A", 10)
eq(peers:Elected("Player-1-B", 10), false, "a lower peer wins")
ok(peers:Elected("Player-1-A", 10), "the lowest guid wins")
peers:Prune({ ["Player-1-B"] = true, ["Player-1-C"] = true }, 20)
ok(peers:Elected("Player-1-B", 20), "peer left the group")
peers:Seen("Player-1-A", 100)
eq(peers:Elected("Player-1-B", 400), false, "seen 300 s ago still counts")
ok(peers:Elected("Player-1-B", 401), "stale peer ignored")
peers:Prune({ ["Player-1-A"] = true, ["Player-1-B"] = true }, 401)
peers:Seen("Player-1-A", 50)
ok(peers:Elected("Player-1-B", 401), "stale peer pruned, older sighting does not revive it")
peers:Seen(nil, 500)
ok(peers:Elected("Player-1-B", 500), "nil id ignored")

do
    local function why(over)
        local result, reason = S.Evaluate(Snap(over))
        return result, reason
    end
    local _, reason = why({ instance = "none" })
    ok(reason and reason:find("not in a dungeon or raid", 1, true), "reason: outside: " .. tostring(reason))
    _, reason = why({ instance = "raid", allowed = "party" })
    ok(reason and reason:find("raids are switched off", 1, true), "reason: raid not allowed: " .. tostring(reason))
    _, reason = why({ inCombat = true })
    ok(reason and reason:find("combat", 1, true), "reason: combat: " .. tostring(reason))
    _, reason = why({ members = { Member("me", "Anduin", "PALADIN", { visible = false }), Member("w1", "Gul'dan", "WARLOCK") } })
    ok(reason and reason:find("Anduin is too far away", 1, true), "reason: out of range: " .. tostring(reason))
    _, reason = why({ members = { Member("me", "Anduin", "PALADIN", { hasStone = true }), Member("w1", "Gul'dan", "WARLOCK") } })
    ok(reason and reason:find("Anduin already has a soulstone", 1, true), "reason: has stone: " .. tostring(reason))
    _, reason = why({ members = { Member("w1", "Gul'dan", "WARLOCK") } })
    ok(reason and reason:find("no paladin, shaman or druid", 1, true), "reason: no healer class: " .. tostring(reason))
    _, reason = why({ members = { Member("me", "Anduin", "PALADIN") } })
    ok(reason and reason:find("no warlock with a ready soulstone", 1, true), "reason: no ready warlock: " .. tostring(reason))
    local shown, none = why()
    ok(shown ~= nil and none == nil, "no reason when it shows")
end

do
    local result = S.Evaluate(Snap({ members = {
        Member("me", "Anduin", "PALADIN"),
        Member("p2", "Uther", "PALADIN", { visible = false, elsewhere = true, hasStone = false }),
        Member("w1", "Gul'dan", "WARLOCK"),
    } }))
    ok(result ~= nil, "a healer outside the instance does not block the reminder")
    eq(result and result.suggest, "Anduin", "and is not suggested")
    local _, reason = S.Evaluate(Snap({ members = {
        Member("p2", "Uther", "PALADIN", { visible = false, elsewhere = true }),
        Member("w1", "Gul'dan", "WARLOCK"),
    } }))
    ok(reason and reason:find("no paladin, shaman or druid", 1, true), "only healer outside: no one to stone: " .. tostring(reason))
end

do
    local watch = S.NewPlacedWatch()
    local function H(stone, extra)
        local m = { guid = "h1", name = "Anduin-Realm", isHealer = true, hasStone = stone }
        for k, v in pairs(extra or {}) do m[k] = v end
        return m
    end
    eq(#watch:Check({ H(true) }), 0, "a stone already up at first sight is not announced")
    eq(#watch:Check({ H(false) }), 0, "losing the stone announces nothing")
    local placed = watch:Check({ H(true, { stoneBy = "w1", stoneByName = "Gul'dan-Realm" }) })
    eq(#placed, 1, "a new stone on a healer is found")
    eq(#watch:Check({ H(true, { stoneBy = "w1" }) }), 0, "and only once")
    placed = watch:Check({ H(true, { stoneBy = "w2", stoneByName = "Kanrethad-Realm" }) })
    eq(#placed, 1, "a re-stone by another warlock is a new stone"); eq(placed[1].stoneBy, "w2")
    eq(#watch:Check({ H(true) }), 0, "a stone whose caster is unknown is not a re-stone")
    eq(#watch:Check({ H(true, { stoneBy = "w2" }) }), 0, "nor is the caster turning known again")
    eq(#watch:Check({}), 0, "a member who leaves is forgotten")
    eq(#watch:Check({ H(true) }), 0, "so a rejoin with a stone is not announced")
    watch:Check({ { guid = "d1", name = "Garrosh", class = "WARRIOR", hasStone = false } })
    eq(#watch:Check({ { guid = "d1", name = "Garrosh", class = "WARRIOR", hasStone = true } }), 0, "a stone on a non-healer is not announced")
    watch:Check({ { guid = "p1", name = "Moira", class = "PRIEST", role = "NONE", hasStone = false } })
    eq(#watch:Check({ { guid = "p1", name = "Moira", class = "PRIEST", role = "NONE", hasStone = true } }), 1, "with no role set, a healing class counts")
    watch:Check({ { guid = "p2", name = "Tyrande", class = "PRIEST", role = "DAMAGER", hasStone = false } })
    eq(#watch:Check({ { guid = "p2", name = "Tyrande", class = "PRIEST", role = "DAMAGER", hasStone = true } }), 0, "a healing class set to damage does not")
    watch:Check({ H(false) })
    watch:Reset()
    eq(#watch:Check({ H(true) }), 0, "after a reset the first sight is a baseline again")

    local mine = { name = "Anduin-Realm", stoneBy = "me", stoneByName = "Me-Realm" }
    local theirs = { name = "Uther", stoneBy = "w1", stoneByName = "Gul'dan-Realm" }
    local unknown = { name = "Jaina" }
    eq(#S.PlacedLines({ mine, theirs }, "off", "me"), 0, "off posts nothing")
    local ownLines = S.PlacedLines({ mine, theirs, unknown }, "own", "me")
    eq(#ownLines, 1, "own: only my stone")
    eq(ownLines[1].text, "Soulstone on Anduin.", "own line drops the realm and names no caster")
    eq(ownLines[1].mine, true, "own line is mine")
    local any = S.PlacedLines({ mine, theirs, unknown }, "any", "me")
    eq(#any, 3, "any: every stone")
    eq(any[1].text, "Soulstone on Anduin.", "my stone names no caster")
    eq(any[2].text, "Soulstone on Uther (from Gul'dan).", "another warlock's stone names the caster")
    eq(any[2].mine, false, "and is not mine")
    eq(any[3].text, "Soulstone on Jaina.", "an unknown caster is left out")
end

do
    local store, shift = {}, 1000000
    local first = S.NewTracker(store, function() return shift end)
    first:OnUsed("w1", 50)
    eq(store.w1, 1000050, "a use is stored on the offset clock")
    shift = 2000000
    local again = S.NewTracker(store, function() return shift end)
    eq(again:State("w1", -999900), "cooldown", "a new tracker on the same store still knows the cooldown")
    eq(again:State("w1", -999900 + S.COOLDOWN), "ready", "and frees it after the cooldown")
    store.bad = "x"
    store.old = 1000100 - 2 * S.COOLDOWN
    store.fresh = 1000100 - S.COOLDOWN - 1
    again:Prune(-999900)
    eq(store.bad, nil, "prune drops a broken entry")
    eq(store.old, nil, "prune drops an entry too old to trust")
    eq(again:State("fresh", -999900), "ready", "a warlock known to be ready stays known after a reload")
    ok(store.w1 ~= nil, "prune keeps a running cooldown")
    eq(S.NewTracker(nil, function() return nil end):State("w1", 0), "unknown", "no clock: unknown")
end

do
    local function Raid(over)
        local s = {
            instance = "raid", inCombat = false, now = 1000, player = "me",
            members = {
                Member("me", "Anduin", "PALADIN", { isHealer = true }),
                Member("h2", "Chi-Ji", "MONK", { isHealer = true }),
                Member("w1", "Gul'dan", "WARLOCK"),
            },
        }
        for k, v in pairs(over or {}) do s[k] = v end
        return s
    end
    local function Why(change)
        local s = Raid()
        change(s)
        local result, reason = S.EvaluateRaid(s)
        eq(result, nil, "quiet: " .. tostring(reason))
        return reason
    end
    local all = S.EvaluateRaid(Raid())
    eq(table.concat(all.rows, " | "), S.HEADLINE); eq(all.announce, "No healer has a soulstone."); eq(#all.whispers, 0)
    eq(table.concat(S.EvaluateRaid(Raid({ player = "w1" })).rows, " | "), S.HEADLINE .. " | Put your soulstone on Anduin")
    eq(Why(function(s) s.members[2].hasStone = true end), "Chi-Ji already has a soulstone", "any healer class counts")
    eq(Why(function(s) s.members[1].visible, s.members[2].hasStone = false, true end), "Chi-Ji already has a soulstone", "a stone in sight settles it")
    eq(Why(function(s) s.members[2].visible = false end), "Chi-Ji is too far away to check for a soulstone")
    eq(Why(function(s) s.instance = "party" end), "not in a raid")
    eq(Why(function(s) s.inCombat = true end), "in combat")
    eq(Why(function(s) s.aurasHidden = true end), "the game hides buffs right now")
    eq(Why(function(s) s.members[3] = nil end), "no warlock in the raid")
    eq(Why(function(s) s.members[1].isHealer, s.members[2].connected = nil, false end), "no healer in the raid")
    local s = Raid()
    s.members[3].hasStone = true
    ok(S.EvaluateRaid(s), "a stone on someone who does not heal does not count")
end

do
    local watch = S.NewPlacedWatch()
    local healer = Member("h1", "Anna", "PRIEST", { role = "HEALER", isHealer = true })
    local function Check(stone, visible) healer.hasStone, healer.visible = stone, visible; return #watch:Check({ healer }) end
    eq(Check(false, true), 0); eq(Check(true, true), 1, "a new stone is announced")
    eq(Check(false, false), 0); eq(Check(true, true), 0, "coming back into sight with the same stone is not")
    eq(Check(false, true), 0); eq(Check(true, true), 1, "a stone used and placed again is")
    watch:Reset()
    eq(Check(false, false), 0); eq(Check(true, true), 0, "first seen out of sight: nothing to compare with")
end
