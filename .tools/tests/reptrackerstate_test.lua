addon("Core/Reputation.lua")
addon("Features/RepTracker/RepTrackerLogic.lua")
addon("Features/RepTracker/RepTrackerState.lua")
local S = ns.RepTrackerState

local function rtNew() return { window = {}, recentGains = {} } end

local st, rt = {}, rtNew()
S.Start(st, 100); eq(st.session.manual, false); eq(st.session.faction, nil)
eq(S.Gain(st, rt, 576, 50, 110, true), true); eq(st.session.faction, 576)
eq(S.Gain(st, rt, 609, 25, 111, true), false); eq(st.session.faction, 576, "the first readable kill gain stays")
eq(st.session.factions[609].gain, 25, "others are recorded")
eq(#st.session.samples[576], 1); eq(st.session.samples[576][1][1], 10); eq(st.session.samples[576][1][2], 50)
S.Pause(st, 120); S.Gain(st, rt, 576, 50, 125, true); eq(st.session.factions[576].gain, 50, "no gain while paused")
eq(S.Elapsed(st, 190), 20, "paused time does not count")
S.Resume(st, 200); eq(S.Elapsed(st, 210), 30)
eq(st.session.factions[576].gain, 50, "rep earned during the pause is not counted after resume")
S.Logout(st, 220); S.Login(st, 5000); eq(S.Elapsed(st, 5010), 50, "offline time not counted")
eq(st.session.factions[576].gain, 50, "relog adds no offline delta"); eq(st.session.lastActivity, 5000)
eq(S.Idle(st, 5010, 300), false, "a relog does not count as idle time")

eq(S.MAX_RECENT_MINUTES, 60)
local stS, rtS = {}, rtNew()
S.Start(stS, 0)
S.Gain(stS, rtS, 576, 10, 100, true); S.Gain(stS, rtS, 576, 20, 2000, true)
eq(#stS.session.samples[576], 2, "samples inside the hour stay")
S.Gain(stS, rtS, 576, 30, 3700, true)
eq(#stS.session.samples[576], 2, "a gain drops samples older than the longest rate window")
eq(stS.session.samples[576][1][1], 2000); eq(stS.session.samples[576][2][1], 3700)
eq(ns.RepTrackerLogic.RecentGain(stS.session.samples[576], 3700, 3600), 50, "the longest window sees every kept sample")
eq(stS.session.factions[576].gain, 60, "the session total keeps every gain")

local stR, rtR = {}, rtNew()
S.Start(stR, 0); S.Pause(stR, 10); S.Resume(stR, 20); S.Gain(stR, rtR, 576, 5, 25, true)
eq(stR.session.factions[576].gain, 5, "gains after resume count")

local stP = {}
S.Start(stP, 0); S.Pause(stP, 10); S.Logout(stP, 20); S.Login(stP, 900)
eq(stP.session.paused, true, "a paused session stays paused after relog"); eq(S.Elapsed(stP, 1000), 10)
local stC = {}
S.Start(stC, 0); S.Login(stC, 500); eq(S.Elapsed(stC, 510), 10, "a missed logout never counts the gap")

local st2, rt2 = {}, rtNew()
S.Start(st2, 0); S.Gain(st2, rt2, 576, 5, 1, false); eq(st2.session.faction, nil)
S.Gain(st2, rt2, 609, 5, 2, true); eq(st2.session.faction, 609)
eq(st2.session.factions[576].gain, 5, "an unreadable gain is still recorded")
local stL, rtL = {}, rtNew()
S.Start(stL, 0); S.Gain(stL, rtL, 92, -3750, 1, true); eq(stL.session.faction, nil, "a loss never sets the faction")
eq(stL.session.factions[92].gain, -3750)
eq(S.Gain({}, rtNew(), 576, 5, 1, true), false, "no session ignores gains")
eq(S.Gain(stL, rtL, "Timbermaw Hold", 5, 2, true), false); eq(stL.session.factions["Timbermaw Hold"], nil, "a non-number faction id is ignored")
eq(stL.session.faction, nil)
S.Gain(stL, rtL, 576, "x", 2, true); eq(stL.session.factions[576], nil, "a non-number delta is ignored")

local st3, rt3 = {}, rtNew()
S.Start(st3, 0); S.QuestDialog(rt3, 10); S.Gain(st3, rt3, 576, 100, 10.5, true)
eq(st3.session.faction, nil, "a quest gain never sets the faction")
S.TurnedIn(st3, rt3, 96246, 576, 100, 22000, 11); S.Settle(st3, rt3, 14)
eq(st3.session.factions[576].turnInGain, 100); eq(st3.observed[96246].rep, 100); eq(st3.observed[96246].bonus, 0, "the bonus at the time is kept")
do
    local percent, unread, seen = ns.Reputation.BonusPercent, {}, {}
    ns.Reputation.BonusPercent = function() return 0, false end
    S.Start(unread, 0); S.QuestDialog(seen, 10); S.TurnedIn(unread, seen, 96246, 576, 100, 22000, 11)
    S.Gain(unread, seen, 576, 110, 11.5, true); S.Settle(unread, seen, 14)
    eq(unread.observed[96246].rep, 110); eq(unread.observed[96246].bonus, nil, "an unread bonus is not saved as none")
    ns.Reputation.BonusPercent = percent
end
eq(st3.session.factions[576].gain, 100, "turn-in gains are part of the gain")
S.QuestDialog(rt3, 20); S.TurnedIn(st3, rt3, 8466, 576, 50, 41500, 21); S.Settle(st3, rt3, 24)
eq(st3.observed[8466].rep, 0); eq(st3.observed[8466].standing, 41500, "a zero hand-in records the cap")
S.Gain(st3, rt3, 576, 5, 30, true); eq(st3.session.faction, 576, "a kill after the window sets the faction")
local sm3 = st3.session.samples[576]
eq(sm3[1][3], true, "a gain before its turn-in event is flagged as hand-in rep"); eq(sm3[2][3], nil, "a kill is not")
eq(ns.RepTrackerLogic.RecentGain(sm3, 30, 600), 5, "the recent gain leaves hand-ins out")

local st4, rt4 = {}, rtNew()
S.Start(st4, 0); S.QuestDialog(rt4, 10); S.TurnedIn(st4, rt4, 96246, 576, 100, 22000, 11)
S.Gain(st4, rt4, 576, 110, 11.5, true); eq(st4.session.faction, nil, "a gain after the turn-in is a quest gain")
S.Settle(st4, rt4, 12); eq(st4.observed[96246], nil, "pending until 2 s have passed")
S.Settle(st4, rt4, 13); eq(st4.observed[96246].rep, 110, "the turn-in event before the gain")
eq(st4.session.factions[576].turnInGain, 110)
S.QuestDialog(rt4, 20); S.TurnedIn(st4, rt4, 96246, 576, 100, 22000, 21); S.Gain(st4, rt4, 576, 40, 21.5, true)
S.Settle(st4, rt4, 24); eq(st4.observed[96246].rep, 110, "an implausible value (40 against 100) is rejected")
eq(st4.session.factions[576].turnInGain, 150, "a rejected value still counts as turn-in gain")
eq(st4.session.samples[576][1][3], true, "a gain after the turn-in event is flagged"); eq(st4.session.samples[576][2][3], true)

local st5, rt5 = {}, rtNew()
S.Start(st5, 0)
S.QuestDialog(rt5, 10); S.Gain(st5, rt5, 576, 100, 10.2, true); S.TurnedIn(st5, rt5, 96246, 576, 100, 22000, 10.3)
S.QuestDialog(rt5, 11); S.Gain(st5, rt5, 576, 100, 11.2, true); S.Gain(st5, rt5, 93, -50, 11.2, true); S.TurnedIn(st5, rt5, 86747, 576, 100, 22100, 11.3)
S.Settle(st5, rt5, 14); eq(st5.observed[96246].rep, 100); eq(st5.observed[86747].rep, 100, "back-to-back turn-ins never share a gain")
eq(st5.session.factions[576].turnInGain, 200)
S.Gain(st5, rt5, 609, 25, 30, true); eq(st5.session.faction, 609); eq(#rt5.recentGains, 0, "old quest gains are dropped")

local st6, rt6 = {}, rtNew()
S.QuestDialog(rt6, 0); S.TurnedIn(st6, rt6, 8466, 576, 50, 9000, 1); S.Settle(st6, rt6, 5)
eq(st6.observed, nil, "a turn-in without a session records nothing")
S.Start(st6, 10); S.Pause(st6, 11); S.QuestDialog(rt6, 12); S.Gain(st6, rt6, 576, 50, 12.5, true)
S.TurnedIn(st6, rt6, 8466, 576, 50, 9000, 13); S.Settle(st6, rt6, 20)
eq(st6.observed and st6.observed[8466], nil, "a paused turn-in never records a false cap")

local stF, rtF = {}, rtNew()
S.Start(stF, 0); S.Gain(stF, rtF, 576, 5, 1, true)
S.SetFaction(stF, 609); eq(stF.session.faction, 609); eq(stF.session.manual, true)
S.Gain(stF, rtF, 576, 5, 2, true); eq(stF.session.faction, 609, "a manual faction holds")
S.SetFaction(stF, nil); eq(stF.session.faction, nil); eq(stF.session.manual, false)
S.Gain(stF, rtF, 576, 5, 3, true); eq(stF.session.faction, 576, "Automatic waits for the next kill gain")
local stM = {}
S.Start(stM, 0, 609); eq(stM.session.faction, 609); eq(stM.session.manual, true)
local stNone = {}
S.SetFaction(stNone, 576); eq(stNone.session, nil)

local stIdle = {}
S.Start(stIdle, 100)
eq(S.Idle(stIdle, 399, 300), false); eq(S.Idle(stIdle, 400, 0), false, "0 disables the idle pause")
ok(S.Idle(stIdle, 400, 300), "pauses after 5 idle minutes"); eq(stIdle.session.paused, true)
eq(S.Elapsed(stIdle, 400), 0, "the idle span is not session time")
eq(S.Idle(stIdle, 800, 300), false, "an already paused session reports no change")
S.Resume(stIdle, 900); eq(S.Idle(stIdle, 1000, 300), false, "resume resets the idle clock")
S.Loot(stIdle, 21377, 5, function() return 576 end, 1150); eq(stIdle.session.factions[576].looted[21377], 5)
eq(S.Idle(stIdle, 1300, 300), false, "loot counts as activity")
eq(pcall(S.Loot, stIdle, 21377, 1, function() return 576 end), false, "Loot needs now")
S.Pause(stIdle, 1310); S.Loot(stIdle, 21377, 5, function() return 576 end, 1320)
eq(stIdle.session.factions[576].looted[21377], 5, "no loot while paused")
S.Resume(stIdle, 1330); S.Loot(stIdle, 1, 1, function() return nil end, 1340); eq(stIdle.session.factions[1], nil)

local stH, rtH = {}, rtNew()
S.Start(stH, 0); S.Gain(stH, rtH, 576, 50, 10, true); S.Gain(stH, rtH, 609, 25, 11, true); S.Stop(stH, 100)
eq(stH.session, nil); eq(stH.history[576].gain, 50); eq(stH.history[609].gain, 25)
eq(stH.history[576].seconds, 100, "the tracked faction gets the session time")
eq(stH.history[609].seconds, 0, "a side faction records its gain without time")
S.Start(stH, 200); S.Gain(stH, rtH, 576, 10, 210, true); S.Stop(stH, 300)
eq(stH.history[576].gain, 60, "history accumulates"); eq(stH.history[576].seconds, 200)
S.Stop(stIdle, 1400); eq(stIdle.history[576].looted[21377], 5); eq(stIdle.history[576].turnInGain, 0)
eq(stIdle.history[576].seconds, 0, "no tracked faction, no time")
local stNoSession = {}
S.Stop(stNoSession, 10); eq(stNoSession.history, nil)

local rtB = rtNew()
local stB = {}
local counts = { [21377] = 12 }
S.Bank(stB, rtB, counts, 1700000000)
eq(stB.bank.counts[21377], 12); eq(stB.bank.seen, 1700000000); eq(rtB.seenThisLogin, true)
counts[21377] = 3; counts[21383] = 1
eq(stB.bank.counts[21377], 12, "the snapshot is a copy"); eq(stB.bank.counts[21383], nil)
