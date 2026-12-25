local g = setmetatable({}, { __index = _G })
g._G = g
g.GetRealmName = function() return "Realm" end
g.UnitName = function() return "Me" end
g.UnitClass = function() return "Mage", "MAGE" end
g.UnitRace = function() return "Human", "Human" end
g.UnitFactionGroup = function() return "Alliance" end
g.GetLocale = function() return "enUS" end
g.GetCurrentRegion = function() return 1 end

local frames = {}
g.CreateFrame = function()
    local f = { events = {}, scripts = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    frames[#frames + 1] = f
    return f
end

local loaded = {}
g.C_AddOns = { IsAddOnLoaded = function(name) return loaded[name] == true end }

local now = 100
g.GetTime = function() return now end
local timers = {}
g.C_Timer = { After = function(sec, fn) timers[#timers + 1] = { sec = sec, at = now + sec, fn = fn } end }
local function FireTimer(i)
    local t = table.remove(timers, i or 1)
    now = math.max(now, t.at)
    t.fn()
    return t
end
local function DrainTimers()
    for _ = 1, 50 do
        if #timers == 0 then return end
        FireTimer()
    end
    error("timers keep scheduling")
end

local printed = {}
g.print = function(msg) printed[#printed + 1] = msg end

local stack = ""
local stackCalls = 0
g.debugstack = function()
    stackCalls = stackCalls + 1
    return stack
end

local errors = 0
g.geterrorhandler = function() return function() errors = errors + 1 end end

local mails = {}
local function Header(i)
    local m = mails[i] or {}
    return "icon", "stationery", m.sender, m.subject, 0, m.cod or 0, 30, 1, false, false, true, true, nil
end
g.GetInboxHeaderInfo = Header
g.GetInboxNumItems = function() return #mails end

local n = {}
local function load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, g)
    return chunk("KlausisLittleHelpers", n)
end
load("Libs/LibStub/LibStub.lua")
load("Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua")
load("Libs/AceDB-3.0/AceDB-3.0.lua")
load("Core/Schema.lua")
load("Core/Core.lua")
load("Core/Plain.lua")
load("Core/Numbers.lua")
load("Features/MailKeep/MailKeepLogic.lua")
load("Features/MailKeep/MailKeepState.lua")
load("Features/MailKeep/MailKeepCount.lua")
load("Features/MailKeep/MailKeepBlizzard.lua")
load("Features/MailKeep/MailKeepTsm.lua")

local K = n.MailKeep
eq(K.TSM_MARKER, "Mailing/Internal/Open.lua")
local before = #frames
K.Hook()
eq(#frames, before, "empty lists hook nothing")
K.Add("sender", "Alt")
local own = frames[before + 1]
ok(own and own.events.MAIL_CLOSED, "the first entry starts the watch")
K.Add("subject", "stock")

local function Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

local function NewButton()
    local b = { mailIndex = 1, result = false }
    function b:ShouldSkipCurrentMail()
        if g.GetInboxHeaderInfo then g.GetInboxHeaderInfo(self.mailIndex) end
        return self.result
    end
    return b
end

local function Reset()
    DrainTimers()
    Fire("MAIL_CLOSED")
    for i = #printed, 1, -1 do printed[i] = nil end
end

ok(pcall(K.Hook), "Hook with nothing loaded")
eq(#frames, before + 1, "one event frame")
eq(g.GetInboxHeaderInfo, Header, "TSM not loaded: global kept")
ok(pcall(K.Hook), "Hook twice with nothing loaded")

local button = NewButton()
local plain = button.ShouldSkipCurrentMail
g.OpenAllMail = button
loaded.Blizzard_MailFrame = true
Fire("ADDON_LOADED", "Blizzard_MailFrame")
ok(button.ShouldSkipCurrentMail ~= plain, "Blizzard hooked on ADDON_LOADED")
local wrapped = button.ShouldSkipCurrentMail
K.Hook()
K.Hook()
eq(button.ShouldSkipCurrentMail, wrapped, "Hook twice wraps once")
eq(g.GetInboxHeaderInfo, Header, "TSM still not loaded")

mails = { { sender = "Alt-Realm", subject = "hi" }, { sender = "Bob", subject = "hi" }, { sender = "Bob", subject = "My Stock" } }
button.mailIndex = 1
eq(button:ShouldSkipCurrentMail(), true, "sender match skipped")
button.mailIndex = 3
eq(button:ShouldSkipCurrentMail(), true, "subject match skipped")
button.mailIndex = 2
eq(button:ShouldSkipCurrentMail(), false, "no match: original")
button.result = true
eq(button:ShouldSkipCurrentMail(), true, "original true stays true")
button.result = false
K.SetOn(false)
button.mailIndex = 1
eq(button:ShouldSkipCurrentMail(), false, "off: original")
K.SetOn(true)
Reset()

g.OpenAllMail = nil
ok(pcall(K.Hook), "OpenAllMail missing: no error")
g.OpenAllMail = { mailIndex = 1 }
ok(pcall(K.Hook), "ShouldSkipCurrentMail missing: no error")
eq(g.OpenAllMail.ShouldSkipCurrentMail, nil, "nothing added")
g.OpenAllMail = button

local TSM_STACK = "[string \"@Interface\\AddOns\\TradeSkillMaster\\LibTSMApp\\Source\\Mailing\\Internal\\Open.lua\"]:136: in function <...>"
local TSM_STACK_FWD = "[string \"@Interface/AddOns/TradeSkillMaster/LibTSMApp/Source/Mailing/Internal/Open.lua\"]:136: in function <...>"
loaded.TradeSkillMaster = true
Fire("ADDON_LOADED", "TradeSkillMaster")
ok(g.GetInboxHeaderInfo ~= Header, "TSM hooked on ADDON_LOADED")
local wrapper = g.GetInboxHeaderInfo
K.Hook()
eq(g.GetInboxHeaderInfo, wrapper, "TSM wrapped once")

local function Same(a, b, faked)
    eq(a.n, 13, "13 values")
    for i = 1, 13 do
        if i == 6 and faked then eq(a[i], 1, "fake COD") else eq(a[i], b[i], "value " .. i) end
    end
end
local function Pack(...) return { n = select("#", ...), ... } end

stack = TSM_STACK
Same(Pack(g.GetInboxHeaderInfo(1)), Pack(Header(1)), true)
stack = TSM_STACK_FWD
Same(Pack(g.GetInboxHeaderInfo(3)), Pack(Header(3)), true)
stack = "[string \"@Interface/AddOns/Other/Other.lua\"]:1: in function <...>"
Same(Pack(g.GetInboxHeaderInfo(1)), Pack(Header(1)), false)
stack = TSM_STACK
stackCalls = 0
Same(Pack(g.GetInboxHeaderInfo(2)), Pack(Header(2)), false)
eq(stackCalls, 0, "no match: debugstack not called")
local keepCalls = 0
local realKeep = K.Keep
K.Keep = function(...)
    keepCalls = keepCalls + 1
    return realKeep(...)
end
K.SetOn(false)
stackCalls = 0
Same(Pack(g.GetInboxHeaderInfo(1)), Pack(Header(1)), false)
eq(keepCalls, 1, "off: the matcher declines")
eq(stackCalls, 0, "off: debugstack not called")
K.SetOn(true)
stackCalls, keepCalls = 0, 0
local realSelect = g.select
local packs = 0
g.select = function(i, ...)
    if i == "#" then packs = packs + 1 end
    return realSelect(i, ...)
end
local a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13 = g.GetInboxHeaderInfo(2)
g.select = realSelect
eq(keepCalls, 1, "a non-matching call runs the matcher")
eq(stackCalls, 0, "but never reads the stack")
eq(packs, 0, "and packs no table")
Same({ n = 13, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13 }, Pack(Header(2)), false)
keepCalls = 0
stack = ""
now = now + K.RECOUNT
button.mailIndex = 1
eq(button:ShouldSkipCurrentMail(), true, "Blizzard match with TSM hooked")
eq(keepCalls, 2 + #mails, "Blizzard's own header read goes through the TSM wrapper, then the adapter, then the count pass")
stack = TSM_STACK
K.Keep = realKeep
Same(Pack(g.GetInboxHeaderInfo(9)), Pack(Header(9)), false)
Reset()

local keep = K.Keep
K.Keep = function() error("boom") end
errors = 0
button.mailIndex = 1
eq(button:ShouldSkipCurrentMail(), false, "matcher error: Blizzard original")
Same(Pack(g.GetInboxHeaderInfo(1)), Pack(Header(1)), false)
eq(errors, 1, "error reported once")
K.Keep = keep
eq(#timers, 0, "no run on errors")
Reset()

stack = ""
mails = { { sender = "Alt", subject = "a" }, { sender = "Bob", subject = "b" }, { sender = "Cid", subject = "stock up" } }
button.mailIndex = 1
button:ShouldSkipCurrentMail()
button:ShouldSkipCurrentMail()
button.mailIndex = 3
button:ShouldSkipCurrentMail()
eq(#timers, 1, "one pending timer per run")
eq(timers[1].sec, 2, "2 s window")
ok(own.events.MAIL_CLOSED and not own.events.MAIL_SHOW, "mailbox close watched, open not")
FireTimer()
eq(#printed, 1, "one line per run")
ok(printed[1] and printed[1]:find("Mail Keep: kept 2 mails.", 1, true), "kept 2 mails")
Reset()

button.mailIndex = 1
button:ShouldSkipCurrentMail()
Fire("MAIL_CLOSED")
eq(#printed, 1, "MAIL_CLOSED ends the run")
DrainTimers()
eq(#printed, 1, "timer after close does nothing")
Reset()

button:ShouldSkipCurrentMail()
FireTimer()
eq(#printed, 1, "run ended by timer")
eq(#timers, 0, "no timer left after the run")
Reset()

button:ShouldSkipCurrentMail()
now = now + 1
button:ShouldSkipCurrentMail()
eq(#timers, 1, "a later skip arms no second timer")
FireTimer()
eq(#printed, 0, "a skip inside the window extends the run")
eq(#timers, 1, "the timer re-arms for the rest of the window"); eq(timers[1].sec, 1)
FireTimer()
eq(#printed, 1)
Reset()

Fire("MAIL_CLOSED")
DrainTimers()
eq(#printed, 0, "no skip: no line")

Fire("MAIL_SHOW")
mails = { { sender = "Alt", subject = "a" }, { sender = "Alt", subject = "b" }, { sender = "Bob", subject = "c" } }
button.mailIndex = 1
button:ShouldSkipCurrentMail()
DrainTimers()
eq(#printed, 1, "first run of a session prints")
button:ShouldSkipCurrentMail()
DrainTimers()
eq(#printed, 1, "same N in one session prints once")
table.remove(mails, 2)
button:ShouldSkipCurrentMail()
DrainTimers()
eq(#printed, 2, "a different N prints again")
ok(printed[2] and printed[2]:find("kept 1 mail.", 1, true))
Fire("MAIL_CLOSED")
Fire("MAIL_SHOW")
button:ShouldSkipCurrentMail()
DrainTimers()
eq(#printed, 3, "a new session prints again")
Reset()

mails = { { sender = "Alt", subject = "a" }, { sender = "Cid", subject = "stock" } }
button.mailIndex = 1
button:ShouldSkipCurrentMail()
mails = {}
Fire("MAIL_CLOSED")
eq(#printed, 1, "close ends the run")
ok(printed[1] and printed[1]:find("kept 2 mails.", 1, true), "N from the last skip, not the closed inbox")
Reset()

stack = TSM_STACK
mails = { { sender = "Bob", subject = "STOCK" }, { sender = "Bob", subject = "b" } }
g.GetInboxHeaderInfo(1)
DrainTimers()
eq(#printed, 1)
ok(printed[1] and printed[1]:find("Mail Keep: kept 1 mail.", 1, true), "kept 1 mail")

stack = ""
Reset()
mails = {}
for i = 1, 50 do mails[i] = { sender = "Alt", subject = "s" .. i } end
local calls = 0
K.Keep = function(...)
    calls = calls + 1
    return realKeep(...)
end
button.mailIndex = 1
for _ = 1, 50 do button:ShouldSkipCurrentMail() end
eq(calls, 2 * 50 + 50, "50 skips inside 0.25 s (each also read through the TSM wrapper) count the inbox once")
now = now + K.RECOUNT
button:ShouldSkipCurrentMail()
eq(calls, 2 * 50 + 50 + 2 + 50, "a skip after 0.25 s counts again")
calls = 0
DrainTimers()
eq(calls, 50, "the run end counts once more while the mailbox is open")
ok(printed[1] and printed[1]:find("kept 50 mails.", 1, true))
button:ShouldSkipCurrentMail()
calls = 0
Fire("MAIL_CLOSED")
DrainTimers()
eq(calls, 0, "never after MAIL_CLOSED")
K.Keep = realKeep
