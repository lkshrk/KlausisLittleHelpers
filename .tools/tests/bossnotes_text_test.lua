local Build = setfenv(assert(loadfile(".tools/tests/bossnotes_page_fixture.lua")), getfenv(1))()

local SECRET = {}
local raid, roster = true, {
    { "Klausi", 0, 2, 60, "Mage", "MAGE" },
    { "Anna-Blackrock", 0, 1, 60, "Priest", "PRIEST" },
    { "Bert", 0, 2, 60, "Rogue", "ROGUE" },
}
local spells, items, requested = { [17] = "Power Word: Shield" }, { [19019] = "Thunderfury" }, {}
local cursor, cleared
local util = { InsertLink = function() return false end }
local fx = Build({ globals = {
    issecretvalue = function(v) return v == SECRET end,
    IsInRaid = function() return raid end,
    GetRaidRosterInfo = function(i) return unpack(roster[i] or {}) end,
    UnitExists = function(unit) return unit == "player" or unit == "party1" end,
    UnitFullName = function(unit) if unit == "player" then return "Klausi", "Home" end return "Carl", "" end,
    UnitClass = function() return "Mage", "MAGE" end,
    RAID_CLASS_COLORS = { MAGE = { r = 0, g = 0, b = 1 }, PRIEST = { r = 1, g = 1, b = 1 }, ROGUE = { r = 1, g = 1, b = 0 } },
    C_Spell = { GetSpellName = function(id) return spells[id] end, GetSpellTexture = function(id) return spells[id] and 135940 end,
        RequestLoadSpellData = function(id) requested[#requested + 1] = "spell" .. id end },
    C_Item = { GetItemNameByID = function(id) return items[id] end, GetItemIconByID = function() return 134400 end,
        GetItemQualityByID = function() return 5 end, RequestLoadItemDataByID = function(id) requested[#requested + 1] = "item" .. id end },
    ITEM_QUALITY_COLORS = { [5] = { r = 1, g = 0.5, b = 0 } },
    C_EncounterJournal = { GetSectionInfo = function(id) return { spellID = id == 9 and 17 or 0 } end },
    ChatFrameUtil = util,
    hooksecurefunc = function(t, k, fn) local old = t[k]; t[k] = function(...) local r = old(...); fn(...); return r end end,
    GetCursorInfo = function() if cursor then return unpack(cursor, 1, 4) end end,
    ClearCursor = function() cursor, cleared = nil, true end,
} })
local BN = fx.BN
local R = BN.Rendered
local SKULL = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:0|t"

eq(R("kill {skull} {RT8} {Skull}"), "kill " .. SKULL .. " " .. SKULL .. " " .. SKULL)
eq(R("{x}"), R("{cross}")); eq(R("{rt1}"), R("{star}"))
eq(R("{nope} {} {rt9} {spell:} {spell:0} {item:x} {spell:99999999999}"), "{nope} {} {rt9} {spell:} {spell:0} {item:x} {spell:99999999999}", "anything else stays as typed")
eq(R(""), "")

local shield = R("{spell:17}")
ok(shield:find("|T135940:", 1, true) and shield:find("Power Word: Shield", 1, true), shield); eq(R("{spell:17:16}"), shield)
ok(R("{item:19019}"):find("|cffff8000Thunderfury|r", 1, true), "an item in its quality colour")

eq(R("@Bert left"), "|cffffff00Bert|r left", "a raid member in the class colour"); eq(R("@bert, go"), "|cffffff00Bert|r, go")
eq(R("@Anna"), "|cffffffffAnna|r"); eq(R("@Anna-Blackrock"), "|cffffffffAnna|r"); eq(R("@Bert-left"), "|cffffff00Bert|r-left")
eq(R("@Klausi"), "|cff1aff1aKlausi|r", "your own name is green")
eq(R("@group2 @g1"), "|cff1aff1aGroup 2|r |cffffd100Group 1|r", "your group is green, others gold"); eq(R("@group9"), "|cff808080group9|r")
eq(R("@Zoe"), "|cff808080Zoe|r", "not in the raid: grey"); eq(R("a@b.c @"), "a@b.c @", "no address is taken for a name")

roster[3][3] = 1; fx.env.FireEvent("GROUP_ROSTER_UPDATE")
eq(BN.Roster()[3].group, 1, "a roster change is read")
local kept = roster
roster = { { SECRET, 0, SECRET, 60, "x", SECRET } }; fx.env.FireEvent("GROUP_ROSTER_UPDATE")
eq(R("@Bert"), "|cffffff00Bert|r", "hidden names keep the last roster")
roster, raid = kept, false; fx.env.FireEvent("GROUP_ROSTER_UPDATE")
eq(#BN.Roster(), 2, "outside a raid: you and your party"); eq(R("@Carl"), "|cff0000ffCarl|r"); eq(R("@Bert"), "|cffffffffBert|r", "a stranger is white")

do
    local realms, names, forever = _G.UnitFullName, roster, fx.ns.IS_FOREVER
    fx.ns.IS_FOREVER = true
    _G.UnitFullName = function(unit) if unit == "player" then return "Klausi", "Helper" end return "Carl", "Stone" end
    fx.env.FireEvent("GROUP_ROSTER_UPDATE")
    eq(R("@Klausi"), "|cff1aff1aKlausi|r"); eq(R("@Carl"), "|cff0000ffCarl|r", "a party member by first name")
    eq(R("@Carl-Stone"), "|cff0000ffCarl|r", "and by full name")
    raid = true
    roster = { { "Klausi Helper", 0, 2, 60, "Mage", "MAGE" }, { "Bert Stone", 0, 1, 60, "Rogue", "ROGUE" }, { "Bert Moss", 0, 1, 60, "Mage", "MAGE" } }
    fx.env.FireEvent("GROUP_ROSTER_UPDATE")
    eq(R("@Klausi"), "|cff1aff1aKlausi|r", "you are found in the raid list by name and surname")
    eq(R("@group2"), "|cff1aff1aGroup 2|r")
    eq(R("@Bert"), "|cffffff00Bert|r", "a raid member by first name")
    eq(R("@Bert-Moss"), "|cff0000ffBert|r", "the surname tells two apart")
    _G.UnitFullName, roster, fx.ns.IS_FOREVER = realms, names, forever
end
raid = true; fx.env.FireEvent("GROUP_ROSTER_UPDATE")

fx.Type("{spell:21} {item:22}")
BN.StartPreview()
local w = BN.Window.Frame()
ok(w.text:GetText():find("Spell 21", 1, true), "an unknown spell shows its id until it loads"); ok(w.text:GetText():find("Item 22", 1, true))
eq(table.concat(requested, ","), "spell21,item22"); BN.Window.Update(); eq(#requested, 2, "asked for once")
spells[21], items[22] = "Fear", "Potion"
fx.env.FireEvent("SPELL_DATA_LOAD_RESULT", 5, true); ok(w.text:GetText():find("Spell 21", 1, true), "another spell's data is ignored")
fx.env.FireEvent("SPELL_DATA_LOAD_RESULT", 21, true); fx.env.FireEvent("ITEM_DATA_LOAD_RESULT", 22, true)
ok(w.text:GetText():find("Fear", 1, true)); ok(w.text:GetText():find("Potion", 1, true))
eq(fx.page.text:GetText(), "{spell:21} {item:22}", "the box keeps what was typed")

local area, bar = fx.page.text, fx.page.insert
local function Clear() fx.Type("") end
local function Added() return (area:GetText():gsub(" $", "")) end
Clear(); fx.Click(bar.markers[8])
eq(area:GetText(), "{skull} ", "a space keeps the next word apart"); eq(BN.Note(3337), "{skull} ", "saved"); eq(w.text:GetText(), SKULL .. " ", "and shown at once"); eq(area.box:HasFocus(), true)
fx.Click(bar.markers[8]); eq(area:GetText(), "{skull} {skull} ", "no double space")
fx.Type("tank"); fx.Click(bar.markers[8]); eq(area:GetText(), "tank {skull} ", "a space before it too")

local function Menu(button)
    local found, open = nil, fx.ns.UI.DropdownMenu
    fx.ns.UI.DropdownMenu = function(_, list) found = list end
    fx.Click(button)
    fx.ns.UI.DropdownMenu = open
    return found
end
Clear(); local groups = Menu(bar.group); eq(#groups, 8); groups[3].onClick(); eq(Added(), "@group3")
Clear(); local members = Menu(bar.member)
eq(#members, 4, "three players and a line between groups"); eq(members[1].text, "|cffffffffAnna|r"); eq(members[1].right, "Group 1"); eq(members[3].divider, true)
members[1].onClick(); eq(Added(), "@Anna")
roster[4] = { "Bert-Other", 0, 2, 60, "Priest", "PRIEST" }; fx.env.FireEvent("GROUP_ROSTER_UPDATE")
Clear(); members = Menu(bar.member)
local rows = {}
for _, row in ipairs(members) do if row.text then rows[row.text] = row end end
ok(rows["|cffffff00Bert|r"], "two players with one name are told apart")
rows["|cffffffffBert-Other|r"].onClick(); eq(Added(), "@Bert-Other")
roster[4] = nil; fx.env.FireEvent("GROUP_ROSTER_UPDATE")

local plain = { group = function(n) return "G" .. n end, member = function(name) return name == "Bert" and "OK" or name == "Dora-Kel'Thuzad" and "DORA" or nil end, stranger = function(name) return "?" .. name end }
for text, want in pairs({ ["[@Bert]"] = "[OK]", ["<@Bert>"] = "<OK>", ["@Bert+@Bert"] = "OK+OK", ["@Bert&@g1"] = "OK&G1", ["@Bert=x"] = "OK=x", ["@Bert*"] = "OK*", ["@g1+@g2"] = "G1+G2",
    ["@Bert's"] = "OK's", ["'@Bert'"] = "'OK'", ["@Zed's"] = "?Zed's", ["@Dora-Kel'Thuzad"] = "DORA", ["@'x"] = "@'x", ["@Bert-x"] = "OK-x" }) do
    eq(fx.ns.BossNotesText.Render(text, plain), want, text)
end

local LINKS = {
    { "|cff71d5ff|Hspell:17:0|h[Power Word: Shield]|h|r", "{spell:17}" }, { "|cffff8000|Hitem:19019::::|h[Thunderfury]|h|r", "{item:19019}" },
    { "|cff66bbff|Hjournal:2:9:16|h[Shield]|h|r", "{spell:17}" }, { "|cff66bbff|Hjournal:2:8:16|h[Phase 2]|h|r", "Phase 2" },
    { "|Henchant:21|h[Fear]|h", "{spell:21}" }, { "plain", "" }, { SECRET, "" },
}
for _, case in ipairs(LINKS) do
    Clear(); area.box:SetFocus(); util.InsertLink(case[1]); eq(Added(), case[2], tostring(case[1]))
end
Clear(); area.box:ClearFocus(); util.InsertLink(LINKS[1][1]); eq(Added(), "", "only while the box has the focus")

cursor = { "item", 19019, "link" }; fx.env.Fire(area.box, "OnReceiveDrag"); eq(Added(), "{item:19019}"); eq(cleared, true)
Clear(); cursor = { "spell", 4, "spell", 17 }; fx.env.Fire(area, "OnReceiveDrag"); eq(Added(), "{spell:17}")
Clear(); cursor, cleared = { "money", 5 }, nil; fx.env.Fire(area.box, "OnReceiveDrag"); eq(Added(), ""); eq(cleared, nil, "other things stay on the cursor")
fx.Done()
