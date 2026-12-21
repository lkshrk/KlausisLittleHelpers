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
n.IS_FOREVER = true
load("Features/MailKeep/MailKeep.lua")
local K = n.MailKeep
local spec = n.features.MailKeep

ok(spec ~= nil, "the feature registers")
eq(spec.title, "Mail Keep"); eq(n.FEATURE_CLIENTS.MailKeep, "all"); eq(n.CLIENT_COMMANDS.mailkeep, nil, "runs on retail, so no stand-in reply")
ok(spec.alwaysOn == true, "always on")
ok(spec.page == nil and spec.pageTitle == "Mail", "a page of its own named Mail")
eq(spec.optional[1], "TradeSkillMaster")
eq(spec.commands[1], "mailkeep")

local said, notified = {}, 0
n.Print = function(msg) said[#said + 1] = msg end
n.NotifyOptionsChanged = function() notified = notified + 1 end
local commands, registered = {}, 0
n.RegisterSlashCommand = function(name, fn)
    assert(not commands[name], "duplicate slash command " .. name)
    commands[name] = fn
    registered = registered + 1
end
local hooks = 0
K.Hook = function() hooks = hooks + 1 end
spec.enable()
eq(hooks, 1, "enable installs the adapters")
ok(type(commands.mailkeep) == "function", "enable registers the command")
ok(pcall(spec.enable), "a second enable does not error")
eq(registered, 1, "the command registers once")
eq(hooks, 2, "Hook runs again and stays idempotent itself")

local function Run(text)
    said = {}
    commands.mailkeep(text)
    return table.concat(said, "|")
end

local options = spec.options({})
eq(options.on.name, "Keep mail from bulk opening"); eq(options.on.type, "toggle")
eq(options.senders.name, "Keep mail from these senders"); eq(options.senders.type, "list")
eq(options.subjects.name, "Keep mail by subject"); eq(options.subjects.type, "list")
eq(options.subjects.modes[1].value, "contains"); eq(options.subjects.modes[2].value, "exact")
eq(options.senders.arg.feature, "MailKeep"); eq(options.senders.arg.key, "senders")
eq(options.subjects.arg.key, "subjects")
ok(options.exact == nil, "one subject option")
ok(spec.defaults == nil, "no profile defaults")
ok(K.On() == true and options.on.get() == true, "on by default on a fresh store")
ok(n.GetDB().profile.features.MailKeep == nil or n.GetDB().profile.features.MailKeep.on == nil, "the profile holds no switch")
options.on.set(nil, false)
ok(not K.On(), "the toggle writes the account switch")
options.on.set(nil, true)

ok(options.senders.add(nil, "Alt"), "the list adds a sender"); eq(K.List("sender")[1], "Alt")
ok(not options.senders.add(nil, "alt"), "a duplicate is refused")
ok(not options.senders.add(nil, "  "), "empty text is refused")
ok(options.subjects.add(nil, "stock", "contains")); eq(K.List("subject")[1], "stock")
ok(not options.subjects.add(nil, "STOCK", "contains"), "a duplicate in one mode is refused")
ok(options.senders.remove(nil, "Alt"), "the list removes it"); ok(not options.senders.remove(nil, "Alt"))
ok(options.subjects.add(nil, "Zed", "exact"), "a text may exist once per mode")
ok(options.subjects.add(nil, "Zed", "contains"))
local got = options.subjects.get()
eq(#got, 3, "get lists the store in its order"); eq(got[1].text, "stock"); eq(got[1].mode, "contains")
eq(got[2].text, "Zed"); eq(got[2].mode, "exact"); eq(got[3].text, "Zed"); eq(got[3].mode, "contains")
ok(not options.subjects.setMode(nil, "Zed", "exact", "contains"), "a move onto an existing text is refused")
eq(#K.List("subject"), 2); eq(#K.List("exact"), 1)
ok(options.subjects.remove(nil, "Zed", "exact"))
local entry = K.Store().subjects[2]
eq(entry.text, "Zed"); eq(entry.exact, false)
ok(options.subjects.setMode(nil, "Zed", "exact", "contains"), "an accepted move")
ok(K.Store().subjects[2] == entry and entry.exact == true, "the move flips the entry in place")
eq(#K.Store().subjects, 2, "and adds no entry")
eq(K.List("subject")[2], nil); eq(K.List("exact")[1], "Zed")
ok(not options.subjects.setMode(nil, "zed", "exact", "contains"), "a move onto the mode the text holds is refused")
ok(not options.subjects.setMode(nil, "Zed", "bogus", "exact"), "an unknown mode is refused")
ok(not options.subjects.setMode(nil, "Nope", "contains", "exact"))
ok(options.subjects.remove(nil, "Zed", "exact")); ok(not options.subjects.remove(nil, "Zed", "exact"))
options.subjects.remove(nil, "stock", "contains")
ok(options.subjects.add(nil, "Auction won: Mana Potion", "exact")); eq(K.List("exact")[1], "Auction won: Mana Potion")
ok(K.Keep(nil, "auction won: mana potion"), "an exact entry keeps the same subject in any case")
ok(not K.Keep(nil, "Auction won: Mana Potion x3"), "but not a longer subject")
ok(options.subjects.remove(nil, "auction won: mana potion", "exact"))

eq(Run(""), "Mail Keep is on.|Senders: none|Subjects: none|Subjects (exact): none")
eq(Run("add sender Alt"), "Mail Keep: added sender Alt."); eq(notified, 1)
eq(Run("add sender Alt"), "Mail Keep: Alt is already listed."); eq(notified, 1)
eq(Run("add sender Bank"), "Mail Keep: added sender Bank.")
eq(Run("add subject  Guild stock "), "Mail Keep: added subject Guild stock.")
eq(Run("add subject exact  Raid Mats "), "Mail Keep: added exact subject Raid Mats.")
ok(K.Keep(nil, "raid mats") and not K.Keep(nil, "Raid Mats 2"), "the command adds an exact entry")
eq(Run("list"), "Mail Keep is on.|Senders: Alt, Bank|Subjects: Guild stock|Subjects (exact): Raid Mats")
eq(Run("remove subject exact raid mats"), "Mail Keep: removed exact subject raid mats.")
eq(Run("add subject contains Exact offer"), "Mail Keep: added subject Exact offer.", "contains forces a subject starting with exact")
eq(Run("remove subject contains exact offer"), "Mail Keep: removed subject exact offer.")
eq(Run("add subject exact"), "Usage: /klh mailkeep add|remove sender|subject|subject exact|subject contains <text>, list, on, off", "exact with no text is a usage error")
eq(Run("remove subject guild stock"), "Mail Keep: removed subject guild stock.")
eq(Run("remove subject stock"), "Mail Keep: stock is not listed.")
local before = notified
eq(Run("off"), "Mail Keep is off."); ok(not K.On()); eq(notified, before + 1)
eq(Run("list"), "Mail Keep is off.|Senders: Alt, Bank|Subjects: none|Subjects (exact): none")
eq(Run("on"), "Mail Keep is on."); ok(K.On())
local USAGE = "Usage: /klh mailkeep add|remove sender|subject|subject exact|subject contains <text>, list, on, off"
eq(Run("bogus"), USAGE); eq(Run("add"), USAGE); eq(Run("add sender"), USAGE); eq(Run("add thing x"), USAGE)
eq(Run("remove"), USAGE)
