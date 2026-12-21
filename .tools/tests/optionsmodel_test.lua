local names = { "LibStub", "GetLocale", "UnitClass", "NORMAL_FONT_COLOR_CODE", "FONT_COLOR_CODE_CLOSE" }
local saved = {}
for _, k in ipairs(names) do saved[k] = rawget(_G, k) end

local function Labels(controls)
    local out = {}
    for i, c in ipairs(controls) do out[i] = c.label end
    return table.concat(out, ",")
end

local function ByKey(page, key)
    for _, c in ipairs(page.controls) do
        if c.key == key then return c end
    end
end

local good, problem = pcall(function()
    addon("Core/Core.lua"); addon("Core/Options.lua"); addon("Core/OptionsModel.lua")
    local M = ns.OptionsModel
    ok(M ~= nil, "model loaded")

    for _, k in ipairs({ "A", "B", "C", "D", "E", "G" }) do ns.FEATURE_CLIENTS[k] = "all" end
    local features = {
        A = { key = "A", title = "Quest Sync", page = "qol", pageOrder = 3, alwaysOn = true,
              options = function() return { x = { type = "toggle", order = 1, name = "X" } } end },
        B = { key = "B", title = "Bee", page = "qol", pageOrder = 1, alwaysOn = true,
              options = function() return { b1 = { type = "toggle", order = 1, name = "B1" } } end },
        C = { key = "C", title = "Cee", page = "qol", pageOrder = 2, alwaysOn = true,
              options = function() return { c1 = { type = "range", order = 1, name = "C1" } } end },
        D = { key = "D", title = "Dee", pageOrder = 2, alwaysOn = true, uses = { "G" } },
        E = { key = "E", title = "Eee", pageTitle = "Ease", pageOrder = 1, alwaysOn = true, requires = { "Nope" }, help = "Helps.",
              options = function()
                  return { more = { type = "group", inline = true, order = 1, name = "More",
                                    args = { q = { type = "toggle", order = 1, name = "Q" } } } }
              end },
        G = { key = "G", title = "Shared", page = "general", alwaysOn = true, current = function() return "Tool" end,
              options = function() return { g1 = { type = "select", order = 1, name = "G1" } } end },
    }
    local ctx = { isForever = true, isLoaded = function(n) return n ~= "Nope" end,
                  profiles = { type = "group", name = "Profiles", args = { p = { type = "description", name = "P" } } } }
    local root = ns.BuildOptionsTable(features, { "A", "B", "C", "D", "E", "G" }, ctx)

    local entries = M.Entries(root)
    local ids = {}
    for i, e in ipairs(entries) do
        ids[i] = e.id
        eq(e.level, nil, "the sidebar is flat: no levels"); eq(e.heading, nil, "and no headings")
    end
    eq(table.concat(ids, ","), "general,E,D,qol,profiles,about", "General, one page per tool in page order, QoL, Profiles")
    eq(entries[2].label, "|cff808080Ease|r", "a gated tool page is named by its page title, greyed")
    eq(entries[3].label, "Dee"); eq(entries[4].label, "QoL")
    for _, e in ipairs(entries) do ok(M.Page(root, e.id) ~= nil, e.id .. " renders") end

    local general = M.Page(root, "general")
    eq(general.title, "General")
    eq(general.controls[1].kind, "header"); eq(general.controls[1].label, "Shared", "a shared choice is a group on General")
    eq(general.controls[1].span, nil, "no control spans columns")
    eq(general.controls[2].label, "G1")
    ok(general.controls[3].label:find("Eee: Requires", 1, true), "General lists the gated feature last")
    eq(#general.controls, 3)
    local about = M.Page(root, "about")
    eq(about.title, "About"); eq(about.controls[1].kind, "description"); eq(about.controls[1].fontSize, "medium")

    local section = M.Page(root, "qol")
    eq(section.title, "QoL")
    eq(Labels(section.controls), "Bee,B1,Cee,C1,Quest Sync,X", "QoL: a header per feature in page order, then its controls")
    eq(section.controls[1].kind, "header"); eq(section.controls[4].kind, "range")

    local dee = M.Page(root, "D")
    eq(#dee.controls, 1, "a tool without options still has its page")
    eq(dee.controls[1].kind, "description")
    eq(dee.controls[1].label, "Shared: Tool (change under General).", "one grey line names the shared choice in use")

    local e = M.Page(root, "E")
    eq(e.controls[1].label, "Helps.", "help line first")
    eq(e.controls[2].kind, "description"); ok(e.controls[2].label:find("Requires", 1, true), "then the requires line, kept on a page of its own")
    eq(e.controls[1].fontSize, "medium"); eq(e.controls[2].fontSize, nil, "requires is a small line")
    eq(entries[2].gated, true, "a gated page is flagged for the sidebar"); eq(entries[3].gated, false)
    eq(e.controls[3].kind, "header"); eq(e.controls[3].label, "More")
    eq(e.controls[4].label, "Q")
    eq(e.controls[4].disabled(), true, "gated group's disabled inherited by its controls")
    eq(M.Page(root, "nope"), nil, "unknown page")
    eq(M.Page(root, "about.text"), nil, "a control is no page")

    local hiddenFlag = false
    local log = {}
    local h1 = { val = 5, tag = "one" }
    function h1:Get(info) log[#log + 1] = "get:" .. info[1] .. "/" .. info[#info]; return self.val end
    function h1:Set(_, v) self.val = v end
    function h1:Run(info) log[#log + 1] = "run:" .. info[#info] end
    function h1:List() return { a = "A", b = "B" } end
    function h1:Ask() return "Sure?" end
    local h2 = { tag = "two" }
    local ran
    local semantic = { type = "group", name = "Root", handler = h1, args = {
        page = { type = "group", name = "Page", order = 1, get = "Get", set = "Set", args = {
            t = { type = "toggle", name = "T", arg = "tee" },
            a = { type = "toggle", name = "b-second", order = 5 },
            b = { type = "toggle", name = "A-first", order = 5 },
            neg = { type = "toggle", name = "Neg", order = -1 },
            s = { type = "select", name = "S", values = "List", width = "double", sorting = { "b", "a" }, style = "radio" },
            f = { type = "select", name = "F", width = "full",
                  values = function() return { [2] = "two", [10] = "ten", [1] = "one" } end },
            r = { type = "range", name = "R", min = 0, max = 50, softMax = 20, step = 5, bigStep = 10, isPercent = true },
            x = { type = "execute", name = "X", desc = "does x", func = "Run", confirm = true },
            y = { type = "execute", name = "Y", func = function() ran = true end, confirm = "Ask" },
            z = { type = "input", name = "Z", confirm = function(_, v) return v == "bad" end },
            d = { type = "description", name = function(info) return "dyn " .. info.handler.val end, fontSize = "large" },
            hd = { type = "header", name = "H" },
            hide = { type = "toggle", name = "Hidden", hidden = function() return hiddenFlag end },
            color = { type = "color", name = "Color" },
            sub = { type = "group", inline = true, name = "Sub", order = 50, disabled = true, handler = h2, args = {
                c = { type = "toggle", name = "C", get = function(info) return info.handler.tag end },
                e = { type = "toggle", name = "E", disabled = false },
            } },
        } },
        gone = { type = "group", name = "Gone", hidden = true, args = {} },
        later = { type = "group", name = "Later", order = 2, args = {} },
    } }

    local se = M.Entries(semantic)
    eq(#se, 2, "hidden group left out"); eq(se[1].id, "page"); eq(se[2].id, "later")

    local page = M.Page(semantic, "page")
    eq(Labels(page.controls), "A-first,b-second,Sub,C,E,dyn 5,F,H,Hidden,R,S,T,X,Y,Z,Neg",
        "order default 100, ties by name, negative last, unknown types skipped")
    for _, c in ipairs(page.controls) do eq(c.span, nil, "no item spans: " .. c.label) end
    eq(ByKey(page, "d").fontSize, "large")

    local t = ByKey(page, "t")
    eq(t.get(), 5, "inherited method-name get"); eq(log[#log], "get:page/t", "info carries the path")
    t.set(true); eq(h1.val, true, "inherited method-name set")
    eq(t.disabled(), false); eq(t.hidden(), false)
    eq(t.confirmText(), nil, "no confirm")
    eq(t.run, nil); eq(t.values, nil)

    local c, e2 = ByKey(page, "c"), ByKey(page, "e")
    eq(c.get(), "two", "nearest handler inherited")
    eq(c.disabled(), true, "disabled inherited from the group"); eq(e2.disabled(), true, "a disabled group disables its controls even when they say otherwise")
    eq(page.controls[3].kind, "header"); eq(page.controls[3].disabled(), true)
    local fine, err = pcall(e2.get)
    ok(not fine and tostring(err):find("Method Get doesn't exist", 1, true), "method missing on the nearest handler errors")

    local hide = ByKey(page, "hide")
    eq(hide.hidden(), false); hiddenFlag = true; eq(hide.hidden(), true, "hidden function re-evaluated")

    local s, f = ByKey(page, "s"), ByKey(page, "f")
    eq(s.values().a, "A", "method-name values")
    eq(table.concat(s.sorting(), ","), "b,a", "explicit sorting")
    eq(f.values()[10], "ten", "function values")
    eq(table.concat(f.sorting(), ","), "1,2,10", "keys sorted numerically without sorting")

    local r = ByKey(page, "r")
    eq(r.range.min, 0); eq(r.range.max, 20, "softMax"); eq(r.range.step, 5, "drag step"); eq(r.range.bigStep, 10, "bigStep"); eq(r.range.isPercent, true)
    r.set(57); eq(h1.val, 50, "clamped to max")
    r.set(-3); eq(h1.val, 0, "clamped to min")
    r.set(23); eq(h1.val, 25, "snapped to step")
    eq(r.get(), 25)

    local x, y, z = ByKey(page, "x"), ByKey(page, "y"), ByKey(page, "z")
    eq(x.confirmText(), "X - does x", "confirm true falls back to name - desc")
    x.run(); eq(log[#log], "run:x", "method-name func")
    eq(y.confirmText(), "Sure?", "method-name confirm returning text")
    y.run(); eq(ran, true, "function func")
    eq(z.confirmText("bad"), "Z", "confirm function sees the value")
    eq(z.confirmText("fine"), nil)
    eq(z.kind, "input")
    eq(x.get, nil)

    local mailNames, seenInfo = { "Alt" }, {}
    local hl = { }
    function hl:Add(info, text) mailNames[#mailNames + 1] = text; seenInfo.add = info[#info]; return true end
    local listRoot = { type = "group", name = "Root", handler = hl, args = { page = { type = "group", name = "Page", args = {
        senders = { type = "list", name = "Senders", desc = "Who", order = 1, arg = { feature = "F", key = "senders" },
            get = function(info) seenInfo.get = info[#info]; return mailNames end,
            add = "Add",
            remove = function(info, entry)
                seenInfo.remove = info.arg.key
                for i, v in ipairs(mailNames) do if v == entry then table.remove(mailNames, i); return true end end
                return false
            end },
        after = { type = "toggle", name = "After", order = 2 },
    } } } }
    local lp = M.Page(listRoot, "page")
    local senders = ByKey(lp, "senders")
    eq(senders.kind, "list"); eq(senders.class, "list", "a list option is a list control")
    eq(senders.label, "Senders"); eq(senders.desc, "Who")
    eq(senders.items()[1], "Alt", "items reads the option's get"); eq(seenInfo.get, "senders", "with its info")
    eq(senders.add("Bank"), true, "add reaches a handler method name"); eq(mailNames[2], "Bank"); eq(seenInfo.add, "senders")
    eq(senders.remove("Alt"), true, "remove reaches the option's function"); eq(seenInfo.remove, "senders", "info carries arg")
    eq(#mailNames, 1); eq(mailNames[1], "Bank")
    eq(senders.remove("Nope"), false)
    eq(senders.run, nil); eq(senders.set, nil, "a list has no set")
    eq(senders.disabled(), false)
    eq(lp.controls[2].label, "After", "the control after the list stays after it")

    local subHidden, outerOff, disabledInfo = true, false, nil
    local nested = { type = "group", name = "R", args = { pg = { type = "group", name = "P",
        disabled = function(i) disabledInfo = i; return outerOff end, args = {
            own = { type = "toggle", name = "Own", disabled = false },
            box = { type = "group", inline = true, name = "Box", hidden = function() return subHidden end, args = {
                inner = { type = "toggle", name = "Inner", hidden = false },
            } },
        } } } }
    eq(Labels(M.Page(nested, "pg").controls), "Own", "a hidden group skips its whole subtree")
    subHidden = false
    eq(Labels(M.Page(nested, "pg").controls), "Box,Inner,Own", "shown again once the group is visible")
    local own = ByKey(M.Page(nested, "pg"), "own")
    eq(own.disabled(), false)
    outerOff = true
    eq(own.disabled(), true, "an ancestor's disabled function disables the control")
    eq(disabledInfo[#disabledInfo], "own", "an ancestor's disabled gets the control's info")
    eq(#disabledInfo, 2); eq(disabledInfo.option, nested.args.pg.args.own)

    local opt = { type = "toggle", arg = "A1" }
    local info = M.Info({ "p", "q" }, opt, semantic, h2)
    eq(info[1], "p"); eq(info[2], "q"); eq(#info, 2)
    eq(info.option, opt); eq(info.options, semantic); eq(info.handler, h2)
    eq(info.arg, "A1"); eq(info.type, "toggle")

    local seen
    local argRoot = { type = "group", name = "R", args = { g = { type = "group", name = "G", args = {
        k = { type = "toggle", name = "K", arg = "tee", get = function(i) seen = i; return false end } } } } }
    eq(ByKey(M.Page(argRoot, "g"), "k").get(), false, "get = false style literal")
    eq(seen.arg, "tee"); eq(seen.options, argRoot); eq(seen.handler, nil)

    _G.LibStub = nil
    dofile("Libs/LibStub/LibStub.lua")
    _G.GetLocale = function() return "enUS" end
    _G.UnitClass = function() return "Mage" end
    _G.NORMAL_FONT_COLOR_CODE, _G.FONT_COLOR_CODE_CLOSE = "", ""
    dofile("Libs/AceDBOptions-3.0/AceDBOptions-3.0.lua")
    local db = { keys = { char = "Klausi - Realm", realm = "Realm", class = "MAGE" },
                 current = "Default", profiles = { Default = true, Alt = true }, resets = 0 }
    function db:GetCurrentProfile() return self.current end
    function db:GetProfiles(list)
        list = list or {}
        for k in pairs(list) do list[k] = nil end
        for name in pairs(self.profiles) do list[#list + 1] = name end
        return list, #list
    end
    function db:SetProfile(name) self.profiles[name] = true; self.current = name end
    function db:ResetProfile() self.resets = self.resets + 1 end
    function db:CopyProfile(name) self.copied = name end
    function db:DeleteProfile(name) self.profiles[name] = nil end

    ctx.profiles = _G.LibStub("AceDBOptions-3.0"):GetOptionsTable(db)
    local real = ns.BuildOptionsTable(features, { "A", "B", "C", "D", "E" }, ctx)
    local last = M.Entries(real)
    eq(last[#last - 1].id, "profiles"); eq(last[#last - 1].label, "Profiles"); eq(last[#last].id, "about", "About is the last page")
    local profiles = M.Page(real, "profiles")
    local choose, new, reset = ByKey(profiles, "choose"), ByKey(profiles, "new"), ByKey(profiles, "reset")
    local copy, delete, current = ByKey(profiles, "copyfrom"), ByKey(profiles, "delete"), ByKey(profiles, "current")
    eq(choose.kind, "select"); eq(new.kind, "input"); eq(reset.kind, "execute"); eq(delete.kind, "select")
    ok(current.label:find("Default", 1, true), "current profile line via info.handler")
    eq(choose.get(), "Default", "method-name get on the inherited handler")
    local list = choose.values()
    ok(list.Default and list.Alt and list["Klausi - Realm"] and list.Realm, "common profiles listed via info.arg")
    eq(list.MAGE, "Mage")
    eq(delete.values().Default, nil, "nocurrent leaves out the current profile")
    eq(delete.values().Alt, "Alt")
    eq(new.get(), false, "get = false")
    choose.set("Alt"); eq(db.current, "Alt", "select set switches profile")
    ok(ByKey(M.Page(real, "profiles"), "current").label:find("Alt", 1, true), "re-paged label follows")
    new.set("Fresh"); eq(db.current, "Fresh", "input set creates the profile")
    eq(reset.confirmText(), nil); reset.run(); eq(db.resets, 1, "Reset runs through the model")
    copy.set("Alt"); eq(db.copied, "Alt")
    eq(delete.confirmText("Alt"), "Are you sure you want to delete the selected profile?", "confirmText literal")
    eq(copy.disabled(), false)
    delete.set("Alt"); delete.set("Default")
    eq(db.profiles.Alt, nil)
    eq(copy.disabled(), true, "method-name disabled with info.arg")

    for _, k in ipairs({ "S", "N" }) do ns.FEATURE_CLIENTS[k] = "all" end
    local blocks = {
        S = { key = "S", title = "Switchy", description = "Does it.", page = "qol", pageOrder = 1, options = function()
            return {
                run = { type = "execute", order = 1, name = "Run" },
                flag = { type = "toggle", order = 2, name = "Flag" },
                size = { type = "range", order = 3, name = "Size" },
                pick = { type = "select", order = 4, name = "Pick" },
                name = { type = "input", order = 5, name = "Name" },
                go = { type = "execute", order = 6, name = "Go" },
            }
        end },
        N = { key = "N", title = "Needy", page = "qol", pageOrder = 2, alwaysOn = true, requires = { "Nope" }, help = "Helps.",
              options = function() return { n1 = { type = "toggle", order = 1, name = "N1" } } end },
    }
    local qol = M.Page(ns.BuildOptionsTable(blocks, { "S", "N" }, ctx), "qol")
    eq(Labels(qol.controls), "Switchy,Enabled,Flag,Size,Pick,Name,Run,Go,|cff808080Needy|r,Helps.,N1",
        "a block opens with its Enabled toggle, ends with its actions, and a header's note replaces the requires line")
    local head, switch, needy = qol.controls[1], qol.controls[2], qol.controls[9]
    eq(head.toggle, nil, "the header carries no switch")
    eq(switch.kind, "toggle"); eq(switch.key, "S_enabled"); eq(switch.switch, true, "the Enable toggle is the block's switch")
    eq(head.note, nil); eq(needy.note, "Requires: Nope", "a gated block's header carries the note"); eq(needy.toggle, nil)
    local classes = {}
    for i, control in ipairs(qol.controls) do classes[i] = control.class or "-" end
    eq(table.concat(classes, ","), "-,toggle,toggle,field,field,input,action,action,-,-,toggle", "controls carry their row class")
    ns.FEATURE_CLIENTS.H = "all"
    local helped = M.Page(ns.BuildOptionsTable({ H = { key = "H", title = "Helped", help = "Helps.", page = "qol", options = function()
        return { a = { type = "toggle", order = 0.45, name = "A" } }
    end } }, { "H" }, ctx), "qol")
    eq(Labels(helped.controls), "Helped,Helps.,Enabled,A", "the Enabled toggle follows the block's text and leads its controls")

    local G = ns.OptionsGrid
    local function Rows(items)
        local out = {}
        for i, cell in ipairs(G(items)) do
            eq(cell.span, nil, "no cell spans")
            out[i] = cell.row .. "." .. cell.col .. "/" .. cell.columns
        end
        return table.concat(out, " ")
    end
    local function Of(...)
        local items = {}
        for i, class in ipairs({ ... }) do
            items[i] = type(class) == "table" and class or { class = class ~= "-" and class or nil }
        end
        return items
    end
    local WIDE, ALONE = { class = "toggle", wide = true }, { class = "toggle", alone = true }
    eq(Rows(Of("toggle", "toggle", "toggle", "toggle")), "1.1/3 1.2/3 1.3/3 2.1/3", "four short toggles: rows of 3 and 1")
    eq(Rows(Of("toggle", "toggle", WIDE, "toggle")), "1.1/2 1.2/2 2.1/2 2.2/2", "one label too wide for a third: the run goes to 2 columns")
    eq(Rows(Of(WIDE, "toggle", "field", "toggle", "toggle", "toggle", "toggle")), "1.1/2 1.2/2 2.1/1 3.1/3 3.2/3 3.3/3 4.1/3",
        "a dropdown ends the run; the next run keeps 3 columns")
    eq(Rows(Of("toggle", "field", "range", "input", "toggle")), "1.1/3 2.1/1 3.1/1 4.1/1 5.1/3", "value rows hold one setting each")
    eq(Rows(Of(ALONE, "toggle", "toggle")), "1.1/3 2.1/3 2.2/3", "the Enabled toggle sits alone in its row")
    eq(Rows(Of("-", "toggle", "-", "toggle")), "1.1/1 2.1/3 3.1/1 4.1/3", "headers and text break the grid")
    eq(Rows(Of("toggle", "toggle", "action", "action", "action", "action")), "1.1/3 1.2/3 2.1/3 2.2/3 2.3/3 3.1/3",
        "actions form a strip of cells that wraps")
    eq(Rows(Of("action", { class = "action", wide = true })), "1.1/2 1.2/2", "a long action label makes a strip of 2")
    eq(Rows({}), "", "no controls, no cells")
    local items = {}
    for i, control in ipairs(qol.controls) do items[i] = { class = control.class, alone = control.switch } end
    local cells = G(items)
    eq(cells[7].row, cells[8].row, "a block's actions share its last row"); eq(cells[7].col, 1); eq(cells[8].col, 2)
    eq(cells[2].row + 1, cells[3].row, "Enabled alone, the block's toggles below it")

    ns.FEATURE_CLIENTS.P = "all"
    local ownPage = M.Page(ns.BuildOptionsTable({ P = { key = "P", title = "Own", help = "Helps.", options = function()
        return {
            flag = { type = "toggle", order = 1, name = "Flag" },
            more = { type = "group", inline = true, order = 2, name = "More", args = { deep = { type = "toggle", order = 1, name = "Deep" } } },
            go = { type = "execute", order = 3, name = "Go" },
        }
    end } }, { "P" }, ctx), "P")
    eq(Labels(ownPage.controls), "Helps.,Enabled,Flag,More,Deep,Go", "a page of its own: Enabled after the help, before its settings")
    local ownSwitch = ownPage.controls[2]
    eq(ownSwitch.key, "enabled"); eq(ownSwitch.switch, true, "its enabled toggle is the page's switch")
    eq(ownPage.controls[4].feature, nil, "a sub-group header is no feature header")

    local function Gap(prev, kind) return M.RowGap(prev, kind) end
    eq(Gap(nil, "text"), 0, "the first row follows the title")
    for _, kind in ipairs({ "text", "control", "action" }) do eq(Gap("header", kind), 8, "header to the first row: 8") end
    eq(Gap("text", "text"), 0, "text to text: 0")
    eq(Gap("text", "control"), 8); eq(Gap("text", "action"), 8); eq(Gap("control", "text"), 8); eq(Gap("action", "text"), 8, "text and row: 8")
    for _, prev in ipairs({ "control", "action" }) do
        for _, kind in ipairs({ "control", "action" }) do eq(Gap(prev, kind), 4, "row to row: 4") end
    end
    for _, prev in ipairs({ "header", "text", "control", "action" }) do eq(Gap(prev, "header"), 24, "last row to the next header: 24") end
    eq(M.RowKind({ kind = "description", label = "" }), nil, "an empty description is a zero-height break")
    eq(M.RowKind({ kind = "description", label = "x" }), "text"); eq(M.RowKind({ kind = "execute" }), "action")
    eq(M.RowKind({ kind = "header" }), "header"); eq(M.RowKind({ kind = "toggle" }), "control"); eq(M.RowKind({ kind = "input" }), "control")
    local rows = { { kind = "header", height = 26 }, { kind = "text", height = 16 }, { height = 0 }, { kind = "control", height = 26 },
        { kind = "control", height = 26 }, { kind = "action", height = 26 }, { kind = "header", height = 26 }, { kind = "control", height = 26 } }
    local bottom = M.Stack(rows, 28)
    local tops = {}
    for i, row in ipairs(rows) do tops[i] = row.top end
    eq(table.concat(tops, ","), "28,62,78,86,116,146,196,230", "row tops follow the gap table; a break row takes no gap")
    eq(bottom, 266, "the content ends 10 px under the last row")
    eq(M.Stack({}, 28), 28, "an empty page ends at its title")
end)

for _, k in ipairs(names) do _G[k] = saved[k] end
if not good then error(problem, 0) end
