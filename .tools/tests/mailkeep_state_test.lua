local g = setmetatable({}, { __index = _G })
g._G = g
g.GetRealmName = function() return "Realm" end
g.UnitName = function() return "Me" end
g.UnitClass = function() return "Mage", "MAGE" end
g.UnitRace = function() return "Human", "Human" end
g.UnitFactionGroup = function() return "Alliance" end
g.GetLocale = function() return "enUS" end
g.GetCurrentRegion = function() return 1 end
g.CreateFrame = function()
    return { RegisterEvent = function() end, UnregisterEvent = function() end, SetScript = function() end }
end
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
load("Features/MailKeep/MailKeepLogic.lua")
load("Features/MailKeep/MailKeepState.lua")
local K = n.MailKeep
local db = n.GetDB()

ok(K.On(), "on by default")
ok(db.global.MailKeep.senders and db.global.MailKeep.subjects, "created in global")
ok(K.Add("sender", "Alt"), "add sender")
ok(K.Add("subject", "stock"), "add subject")
ok(not K.Add("sender", " ALT "), "duplicate rejected")
eq(#K.List("sender"), 1)
eq(K.List("sender")[1], "Alt")
ok(K.Keep("Alt-Realm", "hi"), "sender kept")
ok(K.Keep("Bob-Realm", "My stock"), "subject kept")
ok(not K.Keep("Bob-Realm", "hi"), "no match")
ok(not K.Keep(nil, nil), "system mail")

local copy = K.List("sender")
copy[#copy + 1] = "Zed"
eq(#K.List("sender"), 1, "List returns a copy")

ok(K.Add("sender", "  Bob  "), "add trims")
eq(db.global.MailKeep.senders[2], "Bob", "stored trimmed")
ok(K.Keep("bob-Realm", "x"), "trimmed entry matches")
ok(K.Remove("sender", " bob"), "remove trims and ignores case")
eq(#K.List("sender"), 1)
ok(K.Add("exact", " Raid Mats "), "add an exact subject")
local subj = db.global.MailKeep.subjects
eq(subj[#subj].text, "Raid Mats"); eq(subj[#subj].exact, true, "stored as one entry with its mode")
eq(K.List("exact")[1], "Raid Mats"); eq(#K.List("subject"), 1, "List splits by mode")
ok(K.Keep("Bob", "raid mats") and not K.Keep("Bob", "Raid Mats 2"), "exact keeps the whole subject only")
ok(K.Remove("exact", "raid mats")); eq(#K.List("exact"), 0)

K.SetOn(false)
db.profile.seed = 1
eq(db.profile.seed, 1, "profile seeded")
db:ResetProfile()
eq(rawget(db.profile, "seed"), nil, "profile reset ran")
eq(rawget(db.profile, "MailKeep"), nil, "nothing in the profile")
eq(K.List("sender")[1], "Alt", "lists survive profile reset")
eq(K.List("subject")[1], "stock")
ok(not K.On(), "switch survives profile reset")
ok(not K.Keep("Alt-Realm", "hi"), "off keeps nothing")
K.SetOn(true)
ok(K.Keep("Alt-Realm", "hi"), "on again")

ok(K.Remove("sender", "alt"), "remove sender")
ok(not K.Remove("sender", "alt"), "already removed")
ok(not pcall(K.Add, "bogus", "x"), "unknown kind errors")
ok(not pcall(K.List, "bogus"), "unknown kind errors on List")

local old = {
    on = false,
    senders = { " Bob ", "", 5, "Alt" },
    subjects = { " stock ", "Mats", { text = " Raid ", exact = true }, "  " },
    exact = { "raid", " MATS ", "Gold " },
}
db.global.MailKeep = old
local store = K.Store()
ok(store == old, "normalised in place of the old table")
eq(store.exact, nil, "the exact list is gone")
eq(#store.senders, 2); eq(store.senders[1], "Bob"); eq(store.senders[2], "Alt")
local want = { { "stock", false }, { "Mats", false }, { "Raid", true }, { "MATS", true }, { "Gold", true } }
eq(#store.subjects, #want, "strings become contains entries, exact strings join, duplicates in one mode drop")
for i, w in ipairs(want) do
    eq(store.subjects[i].text, w[1], "entry " .. i); eq(store.subjects[i].exact, w[2], "mode " .. i)
end
ok(not K.On(), "the switch is kept")
local subjects = store.subjects
store.senders[#store.senders + 1] = "  Raw  "
store.exact = { "late" }
ok(K.Store().subjects == subjects, "a second Store() does not rebuild")
eq(store.senders[3], "  Raw  ", "and does not rewrite")
ok(store.exact ~= nil, "normalisation ran once")
store.exact = nil
table.remove(store.senders)
ok(K.Keep("Bob", "x") == false, "off")
K.SetOn(true)
ok(K.Keep("Bob-Other", "x") and K.Keep("x", "STOCK up") and K.Keep("x", "gold"), "normalised entries match")
