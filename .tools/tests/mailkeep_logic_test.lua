addon("Core/Core.lua")
addon("Features/MailKeep/MailKeepLogic.lua")
local L = ns.MailKeepLogic
ok(L ~= nil, "logic loaded")

eq(ns.Trim("  a b \t"), "a b"); eq(ns.Trim(nil), ""); eq(ns.Trim("   "), "")

ok(L.SenderMatch({ "Alt" }, "alt-Realm"), "bare name matches any realm")
ok(not L.SenderMatch({ "Alt-RealmA" }, "Alt-RealmB"), "other realm")
ok(L.SenderMatch({ "Alt-RealmA" }, "alt-realma"), "case-insensitive full name")
ok(not L.SenderMatch({ "Alt" }, "Altar"), "prefix without dash")
ok(not L.SenderMatch({ "Alt" }, nil), "nil sender")
ok(not L.SenderMatch({ "" }, "x"), "empty entry")
ok(L.SenderMatch({ "Bob-MyRealm" }, "Bob", "MyRealm"), "own-realm mail carries no realm, so Name-OwnRealm still matches")
ok(not L.SenderMatch({ "Bob-Other" }, "Bob", "MyRealm"), "a bare sender is not on another realm")
ok(not L.SenderMatch({ "Bob-MyRealm" }, "Bob"), "without the player's realm a bare sender needs a bare entry")
ok(L.SenderMatch({ "Bob-Argent Dawn" }, "Bob-ArgentDawn"), "spaces in a typed realm are ignored")
ok(L.SenderMatch({ "Bob-Argent Dawn" }, "Bob", "Argent Dawn"), "and in the player's own realm")
eq(L.Lower("\195\132GIR \195\150l"), "\195\164gir \195\182l", "Latin-1 letters fold")
eq(L.Lower("\195\151"), "\195\151", "the multiplication sign stays")
eq(L.Lower("\208\144\208\175\208\129"), "\208\176\209\143\209\145", "Cyrillic folds")
ok(L.SenderMatch({ "\195\164gir" }, "\195\132gir"), "non-ASCII sender ignores case")

local function C(text) return { text = text, exact = false } end
local function X(text) return { text = text, exact = true } end
ok(L.SubjectKeep({ C("stock") }, "STOCK potions"), "contains: substring")
ok(not L.SubjectKeep({ C("a.b") }, "axb"), "contains: plain find")
ok(not L.SubjectKeep({}, "x"), "empty list")
ok(not L.SubjectKeep({ C("") }, "x"), "empty entry")
ok(not L.SubjectKeep({ C("x") }, nil), "nil subject")
ok(L.SubjectKeep({ X("Raid Mats") }, "raid MATS"), "exact ignores case")
ok(L.SubjectKeep({ X("Raid Mats") }, " Raid Mats "), "exact ignores spaces around the subject")
ok(not L.SubjectKeep({ X("Raid Mats") }, "Raid Mats 2"), "exact is not contains")
ok(not L.SubjectKeep({ X("a.b") }, "axb"), "exact is plain")
ok(not L.SubjectKeep({ X("") }, ""), "empty entry and subject match nothing")
ok(not L.SubjectKeep({ X("x") }, nil), "nil subject")
ok(L.SubjectKeep({ X("Mats"), C("stock") }, "more stock"), "a list mixes both modes")
ok(L.SubjectKeep({ C("\195\164rger") }, "Viel \195\132RGER"), "non-ASCII subject ignores case")
local umlaut = {}
ok(L.Add(umlaut, "\195\132rger", false) and not L.Add(umlaut, "\195\164rger", false), "non-ASCII duplicates ignore case")

local t = {}
ok(L.Add(t, "  Mats "), "add trims")
eq(t[#t], "Mats")
ok(not L.Add(t, "mats"), "duplicate")
ok(not L.Add(t, "   "), "empty")
ok(L.Remove(t, " MATS"), "remove trimmed, case-insensitive")
ok(not L.Remove(t, "nope"), "remove missing")
eq(#t, 0)

local s = {}
ok(L.Add(s, " Mats ", false)); eq(s[1].text, "Mats"); eq(s[1].exact, false)
ok(not L.Add(s, "MATS", false), "duplicate in one mode")
ok(L.Add(s, "mats", true), "the same text once per mode"); eq(s[2].exact, true)
ok(not L.SetMode(s, "Mats", true), "refused while the other mode holds the text")
ok(L.Remove(s, "MATS", true)); eq(#s, 1); eq(s[1].exact, false, "remove takes the mode")
local first = s[1]
ok(L.SetMode(s, "mats", true), "flips the mode")
ok(s[1] == first and first.exact == true and #s == 1, "in place")
ok(not L.SetMode(s, "mats", true), "already in that mode")
ok(not L.SetMode(s, "nope", false), "missing text")
