local ICON = "|TInterface\\AddOns\\KlausisLittleHelpers\\Media\\hub-boss-notes.png:14|t"
local Build = setfenv(assert(loadfile(".tools/tests/bossnotes_page_fixture.lua")), getfenv(1))()

local function Texts(fx, which)
    local out = {}
    for _, c in ipairs(fx.Choices(which)) do out[#out + 1] = c.divider and "-" or c.text end
    return table.concat(out, ",")
end

local function Mark(fx, which, key)
    for _, c in ipairs(fx.Choices(which)) do
        if c.key == key then return c.right end
    end
end

local function CountFills(fx)
    local fills, box = 0, fx.page.text.box
    local set = box.SetText
    box.SetText = function(...)
        fills = fills + 1
        return set(...)
    end
    return function() return fills end
end

local function CountDraws(fx)
    local draws, band = 0, fx.page.band
    local set = band.SetSummary
    band.SetSummary = function(...)
        draws = draws + 1
        return set(...)
    end
    return function() return draws end
end

do
    local fx = Build({ open = false })
    local section = fx.spec.hub.section
    eq(section, fx.BN.HubSection, "the feature registers the page's section")
    eq(section.id, "bossnotes"); eq(section.group, "tools"); eq(section.order, 20); eq(section.title, "Boss Notes"); eq(section.icon, "hubBossNotes")
    eq(fx.spec.commands[1], "notes"); eq(fx.ns.CLIENT_COMMANDS.notes, nil, "runs on retail, so no stand-in reply")

    fx.SetState("empty")
    local page, UI = fx.page, fx.ns.UI
    local band = page.band
    eq(Texts(fx, "raid"), "Hyjal Summit,The Barrow Deeps,Onyxia's Lair")
    eq(Texts(fx, "boss"), "Bandalar, Summit Guardian,-,Ancient of Decay,Time-Lost Battalion,Sylvestris and Stormwraith,-,Old Gloomlurker,Gharalis the Abyssal,Kathris the Haunted,-,"
        .. "Priestess of the Eclipse,The Restoration of Ala'ro,Tracker Stillwind,-,Council of Thorns,Nythus the Dreambound,The Wild King", "a line between wings")
    eq(band.title:GetText(), "Boss Notes"); eq(band.summary:GetText(), "0 of 23 bosses have a note")
    eq(band.raid:GetText(), "Hyjal Summit"); eq(band.boss:GetText(), "Bandalar, Summit Guardian", "the first boss is selected")
    local actions = band:Actions()
    eq(#actions, 2); eq(actions[1], band.boss, "the boss is rightmost"); eq(actions[2], band.raid, "the raid left of it")
    eq(band.raid:GetWidth(), band.boss:GetWidth(), "both are equally wide")
    local width = band.boss:GetWidth()
    fx.Pick("raid", "Onyxia's Lair")
    eq(band.boss:GetWidth(), width, "and keep their width for another raid"); eq(band.raid:GetWidth(), width)
    fx.Pick("raid", "Hyjal Summit")
    eq(page.note:GetWidth(), UI.Grid.Width(UI.Grid.COLS), "the note takes the whole width")
    eq(page.text.hint:IsShown(), true, "an empty box says what to write")
    eq(fx.Char().selected, 3337)
    eq(Mark(fx, "boss", 3337), ""); eq(Mark(fx, "raid", 2981), "")

    fx.Type("x")
    eq(fx.BN.Note(3337), "x"); eq(Mark(fx, "boss", 3337), ICON); eq(Mark(fx, "boss", 3344), "")
    eq(Mark(fx, "raid", 2981), "1 " .. ICON); eq(Mark(fx, "raid", 3052), "")
    eq(band.summary:GetText(), "1 of 23 bosses have a note")
    fx.BN.SetNote(3344, "y"); eq(Mark(fx, "raid", 2981), "2 " .. ICON)
    fx.Type("  ")
    eq(fx.BN.HasNote(3337), false); eq(Mark(fx, "boss", 3337), "", "a blank note has no mark")
    eq(page.text:GetText(), "  ", "the box keeps what is typed")
    fx.Done()
end

do
    local fx = Build({})
    local page = fx.page
    local band = page.band
    eq(page.text:GetText(), "Tank left"); eq(band.summary:GetText(), "3 of 23 bosses have a note")
    fx.Pick("boss", "Ancient of Decay")
    eq(page.text:GetText(), "Save cooldowns\nfor the end"); eq(fx.BN.Note(3337), "Tank left", "the other note is unchanged")
    eq(fx.Char().selected, 3344); eq(band.boss:GetText(), "Ancient of Decay")

    local box, fills = page.text.box, CountFills(fx)
    box:SetFocus()
    fx.Type("abc")
    box.cursor = 2
    fx.ns.Hub.Refresh(); fx.env.RunTimers(); fx.BN.Changed()
    fx.Pick("boss", "Ancient of Decay"); fx.Pick("raid", "Hyjal Summit")
    eq(fills(), 0, "a refresh and choosing the same again do not refill the box")
    eq(box:HasFocus(), true); eq(box.cursor, 2); eq(page.text:GetText(), "abc"); eq(fx.BN.Note(3344), "abc")
    fx.env.Fire(box, "OnEscapePressed")
    eq(box:HasFocus(), false, "Escape leaves the box"); eq(fx.ns.Hub.Current(), "bossnotes", "and not the hub")

    box:SetFocus()
    fx.ns.Hub.Open("other")
    eq(box:HasFocus(), false, "leaving the page leaves the box")
    local draws = CountDraws(fx)
    fx.BN.SetNote(3339, "new"); fx.BN.SetNote(3344, "changed elsewhere")
    eq(draws(), 0, "a hidden page draws nothing")
    fx.Open()
    eq(draws(), 1); eq(Mark(fx, "boss", 3339), ICON); eq(band.summary:GetText(), "4 of 23 bosses have a note")
    eq(page.text:GetText(), "changed elsewhere", "showing the page again draws the current note")
    fx.Done()
end

do
    local fx = Build({ state = "empty" })
    local draws = CountDraws(fx)
    fx.Type(" "); eq(draws(), 0, "still no note")
    fx.Type("a"); eq(draws(), 1, "a new note draws once")
    fx.Type("ab"); fx.Type("abc"); eq(draws(), 1, "more text draws nothing"); eq(fx.BN.Note(3337), "abc")
    fx.Type(""); eq(draws(), 2, "a removed note draws once")
    fx.BN.SetNote(3344, "elsewhere"); eq(draws(), 3, "a change from elsewhere still draws")
    fx.Done()
end

do
    local fx = Build({ open = false })
    local broken = false
    fx.BN.OnChanged(function() if broken then error("broken listener") end end)
    fx.SetState("typical")
    local draws = CountDraws(fx)
    broken = true
    pcall(fx.Type, "more")
    broken = false
    eq(fx.BN.Note(3337), "more"); eq(draws(), 0)
    fx.BN.Changed(); eq(draws(), 1, "a failed listener does not stop later redraws")
    ok(tostring(fx.errors[1]):find("broken listener", 1, true), "and its error is reported")
    eq(#fx.errors, 1); fx.errors[1] = nil
    fx.Done()
end

do
    local fx = Build({})
    local band = fx.page.band
    fx.Pick("raid", "The Barrow Deeps")
    eq(fx.Char().selected, 3491, "another raid starts on its first boss"); eq(band.boss:GetText(), "Chillhowl")
    eq(fx.page.text:GetText(), "")
    ok(Texts(fx, "boss"):find("Umbrinoth", 1, true), "the boss dropdown lists that raid"); eq(fx.BN.Note(3337), "Tank left")
    fx.Pick("raid", "Onyxia's Lair")
    eq(Texts(fx, "boss"), "Onyxia", "one wing, no line")
    fx.BN.Current = function() return { boss = { id = 3339 } } end
    fx.Pick("raid", "Hyjal Summit")
    eq(fx.Char().selected, 3339, "the raid the player is in starts on the next boss")
    fx.Done()
end

do
    local fx = Build({})
    fx.Open({ encounter = 3491 })
    eq(fx.Char().selected, 3491); eq(fx.page.band.raid:GetText(), "The Barrow Deeps", "a target switches the raid too")
    fx.Open({ encounter = 999 })
    eq(fx.Char().selected, 3491, "an unknown target keeps the boss")
    fx.Char().selected = "gone"
    fx.Close(); fx.Open()
    eq(fx.Char().selected, 3337, "an unknown saved boss falls back to the first")
    fx.Done()
end

do
    local fx = Build({})
    fx.Open({ encounter = 3484 })
    fx.Enter(2981)
    eq(fx.Char().selected, 3484, "entering a raid leaves the open page alone")
    fx.Close(); fx.Open()
    eq(fx.Char().selected, 3337, "in a raid the page opens on the next boss")
    fx.Pick("raid", "The Barrow Deeps"); fx.Pick("boss", "Umbrinoth"); fx.Open()
    eq(fx.Char().selected, 3488, "a second click on the rail entry keeps the selected boss"); eq(fx.page.band.boss:GetText(), "Umbrinoth")
    fx.ns.Hub.Open("other"); fx.Open()
    eq(fx.Char().selected, 3337, "coming back from another page shows the next boss")
    fx.Open({ encounter = 3484 })
    eq(fx.Char().selected, 3484, "a target wins over the next boss")
    fx.Enter(0)
    fx.Open({ encounter = 3345 })
    fx.Close(); fx.Open()
    eq(fx.Char().selected, 3345, "outside a raid the last selected boss stays")
    fx.Done()
end

do
    local fx = Build({ open = false })
    local raids = fx.BN.Raids
    fx.BN.Raids = function() return {} end
    fx.Open()
    eq(fx.page.empty:IsShown(), true, "no raids: an empty state"); eq(fx.page.band.summary:GetText(), "0 of 0 bosses have a note")
    fx.BN.Raids = raids
    fx.ns.Hub.Refresh(); fx.env.RunTimers()
    eq(fx.page.empty:IsShown(), false, "raids are back"); eq(fx.page.band.boss:GetText(), "Bandalar, Summit Guardian")
    fx.BN.Raids = function() return {} end
    fx.Open(); eq(fx.page.empty:IsShown(), true, "gone after a selection")
    fx.BN.Raids = raids
    fx.ns.Hub.Refresh(); fx.env.RunTimers()
    eq(fx.page.empty:IsShown(), false, "and back again")
    fx.Done()
end

do
    local fx = Build({ open = false })
    local shown = 0
    fx.BN.ShowWindow = function() shown = shown + 1 end
    fx.ns.RunCommand("notes")
    eq(fx.ns.Hub.Current(), "bossnotes"); eq(shown, 0)
    fx.ns.RunCommand("notes Show")
    eq(shown, 1); eq(#fx.printed, 0)
    fx.ns.RunCommand("notes foo")
    eq(fx.printed[1], "Usage: /klh notes [show]"); eq(shown, 1)
    fx.Done()
end

do
    local fx = Build({})
    local BN, page = fx.BN, fx.page
    local tool, reset = page.preview, page.reset
    local function Tip(b)
        local lines, show = nil, fx.ns.UI.ShowLinesTooltip
        fx.ns.UI.ShowLinesTooltip = function(_, l) lines = l end
        fx.env.Fire(b, "OnEnter")
        fx.ns.UI.ShowLinesTooltip = show
        return lines[1].left, lines[2].left
    end
    eq((Tip(tool)), "Preview window"); eq(tool:IsEnabled(), true); eq(reset:IsShown(), false, "nothing to reset yet")
    fx.Click(tool)
    local w = BN.Window.Frame()
    eq(w:IsShown(), true); eq(w.text:GetText(), "Tank left")
    eq((Tip(tool)), "End preview"); eq(reset:IsShown(), true); eq(tool.pressed, true, "lit while the preview is on")
    eq(Tip(tool), "End preview"); eq(Tip(reset), "Reset window")
    fx.Type("Tank right")
    eq(w.text:GetText(), "Tank right", "typing shows at once");
    fx.Pick("boss", "Ancient of Decay")
    eq(w.title:GetText(), "Ancient of Decay (2/13)"); eq(w.text:GetText(), "Save cooldowns\nfor the end")
    fx.Pick("raid", "Onyxia's Lair")
    eq(w.title:GetText(), "Onyxia (1/1)")
    fx.Pick("raid", "Hyjal Summit")
    fx.Click(w.next)
    eq(page.band.boss:GetText(), "Ancient of Decay", "the page follows the window's arrows"); eq(page.text:GetText(), "Save cooldowns\nfor the end")

    fx.ns.GetSettings("BossNotes").windowPoint = { "TOPLEFT", "TOPLEFT", 10, -20 }
    fx.Click(reset)
    eq(fx.ns.GetSettings("BossNotes").windowPoint, nil)

    fx.Close()
    eq(w:IsShown(), true, "the preview outlives the hub")
    fx.Click(w.next); fx.Open()
    eq(page.band.boss:GetText(), "Time-Lost Battalion", "the reopened page shows the window's boss"); eq((Tip(tool)), "End preview")
    fx.Click(w.close)
    eq((Tip(tool)), "Preview window"); eq(reset:IsShown(), false); eq(tool.pressed, false)
    fx.Click(tool); fx.Click(tool)
    eq(w:IsShown(), false, "a second click ends it")

    fx.Click(tool)
    fx.Enter(2981)
    eq(BN.Preview(), nil); eq(w:IsShown(), true, "the raid window took over")
    eq((Tip(tool)), "Show window"); eq(tool:IsEnabled(), false); eq(select(2, Tip(tool)), "It is on screen. Drag its title bar to move it.")
    eq(reset:IsShown(), true, "the raid window can be put back too")
    fx.Click(w.close)
    eq(tool:IsEnabled(), true); eq(reset:IsShown(), false)
    fx.Click(tool)
    eq(w:IsShown(), true, "a closed raid window comes back"); eq(BN.IsClosed(), false)
    fx.Done()
end

do
    local fx = Build({ open = false })
    fx.BN.Raids = function() return {} end
    fx.Open()
    eq(fx.page.preview:IsEnabled(), false, "nothing to preview without raids")
    fx.Done()
end
