local names = { "CreateFrame", "C_Timer", "UIParent", "IsInInstance", "IsInGroup", "IsInRaid", "GetNumGroupMembers", "GetRaidRosterInfo",
    "UnitExists", "UnitGUID", "UnitName", "UnitClass", "UnitLevel", "UnitIsConnected", "UnitIsVisible", "UnitGroupRolesAssigned",
    "UnitAffectingCombat", "UnitIsDeadOrGhost", "IsEncounterInProgress", "C_UnitAuras", "InCombatLockdown", "GetTime",
    "C_Item", "C_Container", "C_ChatInfo", "SendChatMessage", "PlaySound", "SOUNDKIT", "C_CombatLog",
    "CombatLogGetCurrentEventInfo", "GetPlayerInfoByGUID", "LE_PARTY_CATEGORY_INSTANCE", "LibStub", "GetBuildInfo",
    "C_AddOns", "geterrorhandler", "KLH", "issecretvalue", "GetServerTime" }
local saved = {}
for _, k in ipairs(names) do saved[k] = rawget(_G, k) end

local frames, timers, sent, sounds = {}, {}, {}, 0
local function NewObject()
    local o = { events = {}, scripts = {}, shown = true, texts = {} }
    return setmetatable(o, { __index = function(_, k)
        local fn = ({
            RegisterEvent = function(self, e) self.events[e] = true end,
            UnregisterEvent = function(self, e) self.events[e] = nil end,
            SetScript = function(self, name, fn) self.scripts[name] = fn end,
            Show = function(self) self.shown = true end,
            Hide = function(self) self.shown = false end,
            IsShown = function(self) return self.shown end,
            SetText = function(self, s) self.text = s end,
            GetText = function(self) return self.text end,
            CreateFontString = function(self) local f = NewObject(); self.texts[#self.texts + 1] = f; return f end,
            CreateTexture = function() return NewObject() end,
            GetPoint = function() return "TOP", nil, "TOP", 0, -100 end,
            SetFont = function(self, _, size, flags) self.fontSize, self.fontFlags = size, flags end,
            SetShadowOffset = function(self, x, y) self.shadow = { x, y } end,
            SetHeight = function(self, h) self.height = h end,
            SetSize = function(self, w, h) self.width, self.height = w, h end,
            CreateAnimationGroup = function(self)
                local g = NewObject()
                g.playing, g.anims = false, {}
                g.Play = function(group) group.playing = true end
                g.Stop = function(group) group.playing = false end
                g.IsPlaying = function(group) return group.playing end
                g.SetLooping = function(group, mode) group.looping = mode end
                g.CreateAnimation = function(group, kind)
                    local a = NewObject()
                    a.kind = kind
                    a.SetOffset = function(anim, x, y) anim.offset = { x, y } end
                    a.SetDuration = function(anim, d) anim.duration = d end
                    a.SetSmoothing = function(anim, mode) anim.smoothing = mode end
                    group.anims[#group.anims + 1] = a
                    return a
                end
                self.animGroup = g
                return g
            end,
        })[k]
        return fn or function() end
    end })
end
_G.UIParent = NewObject()
_G.CreateFrame = function(_, _, _, template)
    local f = NewObject()
    f.template = template
    frames[#frames + 1] = f
    return f
end
_G.C_Timer = { After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end }
local function Run(limit)
    local list = timers
    timers = {}
    for _, t in ipairs(list) do
        if t.delay <= (limit or 0) then t.fn() else timers[#timers + 1] = t end
    end
end
local function Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

local instance, now, encounter, dead = "party", 1000, false, false
local raid = false
local roster = {}
local function Party()
    raid = false
    roster = {
        player = { guid = "me", name = "Anduin", class = "PALADIN", level = 60 },
        party1 = { guid = "w1", name = "Gul'dan", surname = "Draenor", class = "WARLOCK", level = 60 },
    }
end
Party()
local auras = {}
local function Count()
    local n = 0
    for unit in pairs(roster) do if unit ~= "player" or not raid then n = n + 1 end end
    return n
end
_G.GetBuildInfo = function() return "1.60.1", "71037", "", 16001 end
_G.C_AddOns = { IsAddOnLoaded = function() return false end }
_G.geterrorhandler = function() return function(e) error(e, 0) end end
_G.IsInInstance = function() return instance ~= "none", instance end
_G.IsInGroup = function(category) return category == nil end
_G.IsInRaid = function() return raid end
_G.GetNumGroupMembers = function() return Count() end
_G.UnitExists = function(u) return roster[u] ~= nil end
_G.UnitGUID = function(u) return roster[u] and roster[u].guid end
_G.UnitName = function(u) return roster[u] and roster[u].name, roster[u] and roster[u].surname end
_G.UnitClass = function(u) return roster[u] and roster[u].class, roster[u] and roster[u].class end
_G.UnitLevel = function(u) return roster[u] and roster[u].level end
_G.UnitIsConnected = function(u) return roster[u] ~= nil and roster[u].offline ~= true end
_G.UnitIsVisible = function(u) return roster[u] ~= nil and roster[u].far ~= true end
_G.GetRaidRosterInfo = function(i)
    local units = {}
    for unit in pairs(roster) do units[#units + 1] = unit end
    table.sort(units)
    local r = roster[units[i - 1]]
    if i == 1 or not r then return nil, 0, 1 end
    return r.name, 0, 1, r.level, r.class, r.class, r.zone or "Blackrock Spire", r.offline ~= true
end
_G.UnitGroupRolesAssigned = function() return "NONE" end
_G.UnitAffectingCombat = function(u) return roster[u] ~= nil and roster[u].combat == true end
_G.UnitIsDeadOrGhost = function() return dead end
_G.IsEncounterInProgress = function() return encounter end
_G.C_UnitAuras = { GetUnitAuraBySpellID = function(u, id) return auras[u] and auras[u][id] end }
_G.InCombatLockdown = function() return roster.player.combat == true end
_G.GetTime = function() return now end
_G.GetServerTime = function() return math.floor(1700000000 + now) end
local bags = {}
_G.C_Item = { GetItemCount = function(id) return bags[id] and 1 or 0 end }
_G.C_Container = { GetItemCooldown = function(id) local b = bags[id]; if b then return b.start, b.duration, 1 end return 0, 0, 1 end }
_G.C_ChatInfo = { SendChatMessage = function(text, kind, _, target) sent[#sent + 1] = { text = text, kind = kind, target = target } end }
_G.SendChatMessage = nil
_G.PlaySound = function() sounds = sounds + 1 end
_G.SOUNDKIT = { RAID_WARNING = 8959 }
_G.C_CombatLog = nil
local fakeDB = { char = {}, profile = { features = {} } }
_G.LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return fakeDB end } end end

local good, problem = pcall(function()
    addon("Core/Core.lua")
    ns.UI = {
        Accent = function() return 0, 1, 0 end,
        Font = function() return NewObject() end,
        Solid = function() return NewObject() end,
        Border = function() return { SetColor = function() end } end,
        Defer = function(_, fn) fn() end,
    }
    addon("Features/Soulstone/SoulstoneLogic.lua")
    for _, name in ipairs({ "SoulstoneGame", "SoulstoneBanner", "SoulstoneOptions", "SoulstoneReminder" }) do addon("Features/Soulstone/" .. name .. ".lua") end
    local spec = ns.features.SoulstoneReminder
    ok(spec ~= nil, "registers on Forever")
    eq(spec.title, "Soulstone Reminder"); eq(spec.page, "qol"); eq(spec.pageOrder, 1)
    ok(not spec.alwaysOn, "switchable")
    local loader = frames[1]
    eq(#frames, 1, "only the core loader frame exists")
    loader.scripts.OnEvent(loader, "PLAYER_LOGIN")
    eq(#frames, 1, "disabled feature creates no frames at login")
    eq(ns.WasEnabledAtLoad("SoulstoneReminder"), false)

    eq(spec.defaults.instances, "both"); eq(spec.defaults.banner, true)
    eq(spec.defaults.announce, false); eq(spec.defaults.whisper, false); eq(spec.defaults.sound, false)
    local args = spec.options(ns.GetSettings("SoulstoneReminder"))
    eq(args.instances.type, "select"); eq(args.instances.name, "Active in"); eq(args.instances.order, 1)
    eq(args.instances.values.party, "Dungeons"); eq(args.instances.values.raid, "Raids")
    eq(args.instances.values.both, "Dungeons and raids")
    eq(args.banner.name, "Show banner"); eq(args.banner.order, 2); eq(args.banner.width, "normal")
    eq(args.announce.name, "Announce to group"); eq(args.announce.order, 4); eq(args.announce.width, "normal")
    eq(args.whisper.name, "Whisper warlock"); eq(args.whisper.order, 5); eq(args.whisper.width, "normal")
    eq(args.sound.name, "Play a sound"); eq(args.sound.order, 3)
    eq(args.test.type, "execute"); eq(args.test.name(), "Show test banner"); eq(args.test.order, 6)
    eq(args.resetPosition.type, "execute"); eq(args.resetPosition.name, "Reset position"); eq(args.resetPosition.order, 7)
    eq(spec.defaults.placed, "off")
    eq(args.placed.type, "select"); eq(args.placed.name, "Announce soulstone on healer"); eq(args.placed.order, 1.5)
    eq(args.placed.values.own, "My soulstones"); eq(args.placed.values.any, "Any warlock's soulstone")
    eq(args.placed.get(), "off")
    eq(args.instances.get(), "both")
    for _, k in ipairs({ "banner", "announce", "whisper", "sound" }) do eq(args[k].get(), spec.defaults[k], k) end
    eq(args.test.disabled(), true, "test banner greyed while not running")
    eq(#frames, 1, "building options creates nothing")

    fakeDB.profile.features.SoulstoneReminder.enabled = true
    loader.scripts.OnEvent(loader, "PLAYER_LOGIN")
    eq(args.test.disabled(), false, "test banner available once running")
    local events = frames[2] and frames[2].events or {}
    for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "UNIT_AURA", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
        "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "READY_CHECK", "BAG_UPDATE_COOLDOWN",
        "UNIT_SPELLCAST_SUCCEEDED" }) do
        ok(events[e], e .. " registered")
    end
    eq(events.COMBAT_LOG_EVENT_UNFILTERED, nil, "combat log is protected on Forever")

    local function Banner()
        for _, f in ipairs(frames) do if rawget(f, "isSoulstoneBanner") then return f end end
    end
    local function CloseButton()
        for _, f in ipairs(frames) do if f.template == "UIPanelCloseButton" then return f end end
    end
    local function ShownRows(b)
        local out = {}
        for _, row in ipairs(b.rows) do if row.shown then out[#out + 1] = row:GetText() end end
        return out
    end
    local function Settle(seconds)
        now = now + (seconds or 0)
        Run(seconds or 0)
    end
    local store = fakeDB.profile.features.SoulstoneReminder

    store.announce, store.whisper, store.sound = true, true, true
    fakeDB.char.soulstone.cooldowns.w1 = 1
    Fire("READY_CHECK")
    Settle()
    local banner = Banner()
    ok(banner and banner.shown, "ready check shows banner")
    eq(CloseButton(), nil, "no close button")
    local rows = ShownRows(banner)
    eq(#rows, 2, "headline plus one Ready row")
    eq(rows[1], "No Soulstone on healer")
    eq(rows[2], "Ready: Gul'dan", "rows show the first name only")
    eq(banner.rows[1].fontFlags, "OUTLINE", "outlined text")
    ok(banner.rows[1].shadow ~= nil, "shadowed text")
    ok(banner.icon ~= nil and banner.icon.width == 40, "40 px icon row")
    local twoRowHeight = banner.height
    ok(type(twoRowHeight) == "number" and twoRowHeight > 40, "height set from rows")
    ok(banner.scripts.OnUpdate, "bounce runs while shown")
    local lastY
    banner.icon.SetPoint = function(_, _, _, _, _, y) lastY = y end
    local top = 0
    for _ = 1, 100 do
        banner.scripts.OnUpdate(banner, 0.01)
        ok(lastY >= 0 and lastY <= 8.0001, "bounce stays within 0..8 px")
        if lastY > top then top = lastY end
    end
    ok(top > 7.9, "bounce reaches 8 px")
    ok(lastY < 0.01, "a full 1 s cycle ends back at rest, no jump")
    eq(#sent, 2, "announce and whisper")
    eq(sent[1].kind, "PARTY", "announce uses party chat in a party")
    eq(sent[1].text, "Soulstone ready (Gul'dan Draenor), no healer has one.")
    eq(sent[2].kind, "WHISPER"); eq(sent[2].target, "Gul'dan Draenor", "whispers go to name and surname, as the client addresses them")
    eq(sounds, 1)

    Fire("READY_CHECK")
    Settle(10)
    eq(#sent, 2, "throttled within 60 s")

    roster.player.combat = true
    Fire("PLAYER_REGEN_DISABLED")
    Settle()
    eq(banner.shown, false, "combat hides")
    Fire("READY_CHECK")
    Settle()
    eq(banner.shown, false, "ready check in combat does not show")

    roster.player.combat, roster.party1.combat = nil, true
    Fire("PLAYER_REGEN_ENABLED")
    Settle(120)
    eq(banner.shown, false, "group still fighting keeps it hidden")
    eq(#sent, 2, "trigger held while a member is in combat")
    roster.party1.combat = nil
    encounter = true
    Settle(1)
    eq(banner.shown, false, "encounter in progress keeps it hidden")
    eq(#sent, 2)
    encounter, dead = false, true
    Settle(1)
    eq(banner.shown, false, "dead player keeps it hidden")
    eq(#sent, 2)
    dead = false
    Settle(1)
    ok(banner.shown, "held trigger fires once the group is out of combat")
    eq(#sent, 4, "held trigger sends chat once")
    Settle(1)
    eq(#sent, 4, "held trigger fires only once")

    auras.player = { [20765] = { spellId = 20765 } }
    Fire("UNIT_AURA", "player")
    Settle()
    eq(banner.shown, false, "buff appearing hides")
    local level, reads = _G.UnitLevel, 0
    _G.UnitLevel = function(...) reads = reads + 1; return level(...) end
    Fire("UNIT_AURA", "player")
    Settle()
    eq(reads, 0, "an aura change that keeps the soulstone does not re-read the group")
    _G.UnitLevel = level
    auras.player = nil

    store.announce, store.whisper = false, false
    Fire("READY_CHECK")
    Settle(120)
    ok(banner.shown)
    eq(#sent, 4, "no chat with toggles off")
    auras.player = { [20765] = { spellId = 20765 } }
    Fire("UNIT_AURA", "player")
    Settle()
    eq(banner.shown, false, "a soulstone placed out of combat refreshes at once")
    auras.player = nil
    Fire("UNIT_AURA", "player")
    Settle()
    ok(banner.shown, "and so does its removal")
    roster.player.combat = true
    Fire("PLAYER_REGEN_DISABLED")
    Settle()
    auras.player = { [20765] = { spellId = 20765 } }
    Fire("UNIT_AURA", "player")
    Settle()
    roster.player.combat = nil
    Fire("PLAYER_REGEN_ENABLED")
    Settle(1)
    eq(banner.shown, false, "a soulstone placed in combat is seen by the refresh after combat")
    auras.player = nil
    Fire("UNIT_AURA", "player")
    Settle()
    ok(banner.shown, "and its removal after combat is still a change")


    roster.party1.level = 17
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    eq(banner.shown, false, "warlock under 18 not ready")
    roster.party1.level = 60
    roster.player.level = 9
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    eq(banner.shown, false, "paladin under 12 does not count")
    roster.player.level = 60

    roster.party1.offline = true
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    eq(banner.shown, false, "offline warlock skipped")
    roster.party1.offline = nil
    roster.party2 = { guid = "p2", name = "Uther", class = "PALADIN", level = 60, far = true }
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    eq(banner.shown, false, "unseen rez member: unknown, show nothing")
    store.whisper = true
    local held = #sent
    Fire("READY_CHECK")
    Settle(61)
    eq(#sent, held, "too far away: the whisper waits")
    roster.party2.far = nil
    Settle(5)
    ok(banner.shown, "in sight again: shown without another event")
    eq(#sent, held + 1, "and the held whisper goes out"); eq(sent[#sent].kind, "WHISPER")
    Settle(5)
    eq(#sent, held + 1, "once")
    store.whisper = false
    roster.party2.far = true
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    roster.party2.zone = "Orgrimmar"
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    ok(banner.shown, "rez member outside the instance: assumed without a soulstone")
    roster.party2 = nil
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    ok(banner.shown, "back to normal")

    _G.GetPlayerInfoByGUID = function(guid) if guid == "w1" then return "Warlock", "WARLOCK" end end
    Settle(1800)
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    ok(banner.shown, "ready again after 30 min")

    roster.party1.combat = true
    Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast-1", 20765)
    Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "cast-2", 20765)
    Settle()
    roster.party1.combat = nil
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    eq(banner.shown, false, "spellcast event starts the cooldown")
    Settle(1800)
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    ok(banner.shown)

    raid = true
    roster = {
        raid1 = { guid = "me", name = "Anduin", class = "PALADIN", level = 60 },
        raid2 = { guid = "w1", name = "Gul'dan", class = "WARLOCK", level = 60 },
        raid3 = { guid = "x", name = "Garrosh", class = "WARRIOR", level = 60, combat = true },
        player = { guid = "me", name = "Anduin", class = "PALADIN", level = 60, combat = true },
    }
    instance = "raid"
    Fire("PLAYER_REGEN_DISABLED")
    local appliedAt = now - 100
    auras.raid3 = { [20765] = { spellId = 20765, sourceUnit = "raid2", duration = 1800, expirationTime = appliedAt + 1800 } }
    Fire("UNIT_AURA", "raid3")
    Settle()
    eq(banner.shown, false, "nothing drawn in combat")
    auras.raid3 = nil
    roster.player.combat, roster.raid3.combat = nil, nil
    Fire("PLAYER_REGEN_ENABLED")
    Settle()
    eq(banner.shown, false, "aura seen in combat on a warrior started the caster's cooldown")
    local stored = fakeDB.char.soulstone and fakeDB.char.soulstone.cooldowns
    ok(stored and type(stored.w1) == "number" and math.abs(stored.w1 - (1700000000 + appliedAt)) <= 1,
        "the caster's cooldown is saved per character on the server clock, so it survives a reload")
    now = appliedAt + 1799
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    eq(banner.shown, false, "cooldown counted from the aura's applied time")
    now = appliedAt + 1800
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    ok(banner.shown, "ready 30 min after the aura was applied")

    Party()
    roster.player.class = "WARLOCK"
    roster.party1 = { guid = "p1", name = "Uther", class = "PALADIN", level = 60 }
    instance = "party"
    bags[16896] = { start = now - 0.5, duration = 1.5 }
    Fire("BAG_UPDATE_COOLDOWN")
    Settle()
    ok(banner.shown, "global cooldown counts as ready")
    eq(ShownRows(banner)[2], "Put your soulstone on Uther")
    eq(#ShownRows(banner), 2, "no Ready row for yourself")
    bags[16896] = { start = now - 10, duration = 1800 }
    Fire("BAG_UPDATE_COOLDOWN")
    Settle()
    eq(banner.shown, false, "real item cooldown is not ready")
    local running = bags[16896]
    bags[16896] = { start = 0, duration = 0 }
    Fire("PLAYER_ENTERING_WORLD")
    Settle()
    eq(banner.shown, false, "right after a zone change the empty cooldown is not trusted")
    bags[16896] = running
    Settle(3)
    eq(banner.shown, false, "the real cooldown is read once it is back")
    bags[16896] = { start = 0, duration = 0 }
    Fire("PLAYER_ENTERING_WORLD")
    Settle()
    Settle(3)
    ok(banner.shown, "a stone that is really ready shows after the wait")
    bags[16896] = nil

    instance = "none"
    Fire("ZONE_CHANGED_NEW_AREA")
    Settle()
    eq(banner.shown, false, "leaving the instance hides")

    ok(args.test.desc:find("drag it to move it", 1, true), "test button explains dragging")
    local moves = 0
    banner.StartMoving = function() moves = moves + 1 end
    banner.scripts.OnDragStart(banner)
    eq(moves, 0, "real banner cannot be dragged")
    args.test.func()
    ok(banner.shown, "test banner shows")
    banner.scripts.OnDragStart(banner)
    eq(moves, 1, "test banner can be dragged")
    local testRows = ShownRows(banner)
    eq(#testRows, 3, "test banner: headline and two Ready rows")
    eq(testRows[1], "No Soulstone on healer"); ok(testRows[2]:find("^Ready: ") and testRows[3]:find("^Ready: "))
    ok(banner.height > twoRowHeight, "height grows with rows")
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    ok(banner.shown, "refresh keeps the test banner")
    Settle(30)
    eq(banner.shown, false, "test banner clears after 30 s")
    eq(args.test.name(), "Show test banner", "label back after the timeout")
    args.test.func()
    ok(banner.shown)
    eq(args.test.name(), "Hide test banner", "label flips while shown")
    args.test.func()
    eq(banner.shown, false, "second click hides the test banner")
    eq(args.test.name(), "Show test banner")
    args.test.func()
    ok(banner.shown)
    banner.scripts.OnMouseUp(banner, "LeftButton")
    ok(banner.shown, "left click does not dismiss")
    banner.scripts.OnMouseUp(banner, "RightButton")
    eq(banner.shown, false, "right-click clears the test banner")
    eq(args.test.name(), "Show test banner", "label back after right-click")
    eq(banner.scripts.OnUpdate, nil, "bounce stops on hide")
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    eq(banner.shown, false, "stays hidden after right-click")

    instance = "party"
    Party()
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    ok(banner.shown, "real banner back")
    banner.scripts.OnMouseUp(banner, "RightButton")
    eq(banner.shown, false, "right-click dismisses the real banner")
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    eq(banner.shown, false, "dismissed until the next trigger")
    Fire("READY_CHECK")
    Settle(120)
    ok(banner.shown, "next trigger shows it again")
    ok(banner.scripts.OnUpdate, "bounce plays again")
    instance = "none"
    Fire("ZONE_CHANGED_NEW_AREA")
    Settle()

    ok(type(spec.disable) == "function", "switches live")
    instance = "party"
    Party()
    store.announce, store.whisper = true, false
    local frameCount = #frames
    Fire("READY_CHECK")
    args.test.func()
    store.enabled = nil
    ns.ApplyFeature("SoulstoneReminder")
    eq(ns.IsRunning("SoulstoneReminder"), false, "stopped")
    eq(banner.shown, false, "disable hides the banner and ends test mode")
    eq(next(frames[2].events), nil, "disable unregisters every event")
    local sentBefore = #sent
    Settle(120)
    eq(banner.shown, false, "a pending timer after disable does nothing")
    eq(#sent, sentBefore, "no chat after disable")
    eq(args.test.disabled(), true, "test banner greyed while stopped")
    args.test.func()
    eq(banner.shown, false, "test banner does nothing while stopped")

    store.enabled = true
    ns.ApplyFeature("SoulstoneReminder")
    eq(ns.IsRunning("SoulstoneReminder"), true)
    eq(#frames, frameCount, "re-enable reuses the frames")
    ok(frames[2].events.READY_CHECK and frames[2].events.UNIT_AURA, "events registered again")
    eq(args.test.disabled(), false)
    Fire("READY_CHECK")
    Settle(120)
    ok(banner.shown, "works again after re-enable")
    eq(#sent, sentBefore + 1, "announces again after re-enable")

    store.announce, store.whisper, store.placed = false, false, "any"
    auras.player = nil
    Fire("GROUP_ROSTER_UPDATE")
    Settle(120)
    local before = #sent
    auras.player = { [20765] = { spellId = 20765, sourceUnit = "party1", duration = 1800, expirationTime = now + 1800 } }
    Fire("UNIT_AURA", "player")
    Settle()
    eq(#sent, before + 1, "a new stone on the healer is announced")
    eq(sent[#sent].kind, "PARTY", "in party chat")
    eq(sent[#sent].text, "Soulstone on Anduin (from Gul'dan).", "names healer and caster")
    Fire("UNIT_AURA", "player")
    Settle()
    eq(#sent, before + 1, "the same stone is announced once")
    roster.party2 = { guid = "w2", name = "Kanrethad", class = "WARLOCK", level = 60 }
    auras.player = { [20765] = { spellId = 20765, sourceUnit = "party2", duration = 1800, expirationTime = now + 1800 } }
    Fire("UNIT_AURA", "player")
    Settle()
    eq(#sent, before + 2, "a re-stone by another warlock refreshes and is announced")
    eq(sent[#sent].text, "Soulstone on Anduin (from Kanrethad).", "naming the new caster")
    roster.party2 = nil
    auras.player = { [20765] = { spellId = 20765, sourceUnit = "party1", duration = 1800, expirationTime = now + 1800 } }
    Fire("UNIT_AURA", "player")
    Settle()
    eq(sent[#sent].text, "Soulstone on Anduin (from Gul'dan).", "and back again")
    before = #sent - 1
    store.placed = "own"
    auras.player = nil
    Fire("UNIT_AURA", "player")
    Settle()
    auras.player = { [20765] = { spellId = 20765, sourceUnit = "party1", duration = 1800, expirationTime = now + 1800 } }
    Fire("UNIT_AURA", "player")
    Settle()
    eq(#sent, before + 1, "own: another warlock's stone is not announced")
    store.placed = "any"
    local inGroup = _G.IsInGroup
    _G.IsInGroup = function(category) return true end
    _G.LE_PARTY_CATEGORY_INSTANCE = 2
    auras.player = nil
    Fire("UNIT_AURA", "player")
    Settle()
    auras.player = { [20765] = { spellId = 20765, sourceUnit = "party1", duration = 1800, expirationTime = now + 1800 } }
    Fire("UNIT_AURA", "player")
    Settle()
    eq(sent[#sent].kind, "INSTANCE_CHAT", "a group the game formed gets instance chat")
    _G.IsInGroup, _G.LE_PARTY_CATEGORY_INSTANCE = inGroup, nil
    raid = true
    roster = {
        raid1 = { guid = "me", name = "Anduin", class = "PALADIN", level = 60 },
        raid2 = { guid = "w1", name = "Gul'dan", class = "WARLOCK", level = 60 },
        player = { guid = "me", name = "Anduin", class = "PALADIN", level = 60 },
    }
    auras.player, auras.raid1 = nil, nil
    Fire("GROUP_ROSTER_UPDATE")
    Settle()
    local raidBefore = #sent
    auras.raid1 = { [20765] = { spellId = 20765, sourceUnit = "raid2", duration = 1800, expirationTime = now + 1800 } }
    Fire("UNIT_AURA", "raid1")
    Settle()
    eq(#sent, raidBefore + 1, "a stone in a raid is announced")
    eq(sent[#sent].kind, "RAID", "in raid chat")
    auras.raid1 = nil
    Party()
    auras.player = nil
    store.placed = "off"

    ns.features.SoulstoneReminder.disable()
    ns.IS_FOREVER = false
    for i = #frames, 1, -1 do frames[i] = nil end
    for _, name in ipairs({ "SoulstoneLogic", "SoulstoneGame", "SoulstoneBanner", "SoulstoneOptions" }) do addon("Features/Soulstone/" .. name .. ".lua") end
    local register, retail, print = ns.RegisterFeature, nil, ns.Print
    ns.RegisterFeature = function(live) retail = live end
    addon("Features/Soulstone/SoulstoneReminder.lua")
    ns.RegisterFeature = register
    local shown = retail.options()
    eq(shown.instances, nil, "retail: raids only, no choice"); eq(shown.whisper, nil, "retail: no readiness to whisper about")
    ok(shown.announce and shown.banner and shown.placed, "the rest stays")
    local lines = {}
    ns.Print = function(text) lines[#lines + 1] = text end
    local role, hidden, locked = _G.UnitGroupRolesAssigned, false, false
    _G.UnitGroupRolesAssigned = function(u) return roster[u] and roster[u].role or "DAMAGER" end
    _G.C_Secrets = { ShouldSpellAuraBeSecret = function(id) eq(id, 20707); return hidden end }
    _G.C_ChatInfo.InChatMessagingLockdown = function() return locked end
    raid = true
    roster = {
        player = { guid = "me", name = "Anduin", class = "PRIEST", level = 90, role = "HEALER" },
        raid1 = { guid = "me", name = "Anduin", class = "PRIEST", level = 90, role = "HEALER" },
        raid2 = { guid = "w1", name = "Gul'dan", class = "WARLOCK", level = 90 },
    }
    for k in pairs(auras) do auras[k] = nil end
    encounter, dead, now = false, false, now + 1000
    store.announce, store.whisper, store.sound, store.instances = true, false, false, "party"
    local command = ns.RegisterSlashCommand
    ns.RegisterSlashCommand = function(_, fn) retail.explain = fn end
    retail.enable()
    local function Shown()
        for _, f in ipairs(frames) do if f.isSoulstoneBanner == true then return f.shown end end
        return false
    end
    instance = "party"
    Fire("READY_CHECK"); Settle()
    eq(Shown(), false, "retail: quiet in a dungeon")
    instance = "raid"
    local chatBefore = #sent
    Fire("READY_CHECK"); Settle()
    eq(Shown(), true, "retail: no healer has one, the Forever instance choice is ignored")
    eq(#sent, chatBefore + 1); eq(sent[#sent].text, "No healer has a soulstone."); eq(sent[#sent].kind, "RAID")
    auras.raid1 = { [20707] = { spellId = 20707, sourceUnit = "raid2", duration = 900, expirationTime = now + 900 } }
    Fire("UNIT_AURA", "raid1"); Settle()
    eq(Shown(), false, "retail: a stone on the healer ends it")
    auras.raid1 = nil
    Fire("UNIT_AURA", "raid1"); Settle()
    eq(Shown(), true, "retail: back when the stone is gone")
    hidden = true
    Fire("GROUP_ROSTER_UPDATE"); Settle()
    eq(Shown(), false, "retail: hidden buffs are not read as missing")
    hidden = false
    Settle(5)
    eq(Shown(), true, "retail: asked again once buffs can be read")

    roster.raid1.far, now, chatBefore = true, now + 1000, #sent
    Fire("READY_CHECK"); Settle()
    eq(Shown(), false, "retail: a healer out of sight is unknown"); eq(#sent, chatBefore)
    roster.raid1.far = nil
    Settle(5)
    eq(Shown(), true, "retail: shown once the healer is back"); eq(#sent, chatBefore + 1, "with the held chat line")

    roster.raid2.combat = true
    Fire("GROUP_ROSTER_UPDATE"); Settle()
    eq(Shown(), false, "someone else fights")
    roster.raid2.combat = nil
    Settle(1)
    eq(Shown(), true, "it returns after their fight"); eq(#sent, chatBefore + 1, "without another chat line")

    roster.raid1.role, roster.player.role = "DAMAGER", "DAMAGER"
    Fire("PLAYER_ROLES_ASSIGNED"); Settle()
    eq(Shown(), false, "retail: a role change is noticed")
    roster.raid1.role, roster.player.role = "HEALER", "HEALER"
    Fire("PLAYER_ROLES_ASSIGNED"); Settle()

    hidden, locked, now, chatBefore = false, true, now + 1000, #sent
    Fire("READY_CHECK"); Settle()
    eq(Shown(), true); eq(#sent, chatBefore, "retail: nothing is sent while the game locks chat")
    lines = {}
    retail.explain()
    ok(lines[1]:find("No healer has a soulstone.", 1, true), "explains the retail rule")
    eq(#lines, 2, "and lists healers only")
    retail.disable()
    ns.RegisterSlashCommand = command
    _G.UnitGroupRolesAssigned, _G.C_Secrets, ns.Print = role, nil, print
end)
for _, k in ipairs(names) do _G[k] = saved[k] end
ok(good, tostring(problem))
