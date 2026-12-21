local Build = setfenv(assert(loadfile(".tools/tests/options_pages_fixture.lua")), getfenv(1))()
local Checks = assert(loadfile(".tools/tests/options_layout_checks.lua"))()
local W = assert(loadfile(".tools/tests/repfinder_walk.lua"))()

local REQUIRED = { "Questie", "TradeSkillMaster", "RXPGuides", "Tust_EUI" }
local LONG = string.rep("W", 80)

local function Problems(Win, ns)
    local out = {}
    for _, list in ipairs({ Checks.Problems(Win, ns), Checks.Cut(Win, ns) }) do
        for _, line in ipairs(list) do out[#out + 1] = line end
    end
    for _, name in ipairs(Checks.Design.order) do
        for _, line in ipairs(Checks.Design[name](Win, ns, W)) do out[#out + 1] = line end
    end
    return out
end

local function Kinds(lines)
    local set = {}
    for _, line in ipairs(lines) do set[line:match("^([%w-]+):")] = true end
    return set
end

local STATES = {
    plain = { enter = function() end, exit = function() end },
    missing = {
        enter = function(fx) for _, name in ipairs(REQUIRED) do fx.missing[name] = true end end,
        exit = function(fx) fx.missing = {} end,
    },
}

local function Switch(fx, on)
    fx.Settings("SoulstoneReminder").enabled = on or nil
end
STATES.off = { enter = function(fx) Switch(fx, false) end, exit = function(fx) Switch(fx, true) end }

local function Find(fx, pick, state)
    local State = STATES[state or "plain"]
    State.enter(fx)
    local page
    for _, entry in ipairs(fx.Entries()) do
        fx.Win.Show(nil, { page = entry.id })
        for _, p in ipairs(fx.Win.placed) do
            if pick(p, fx.Win) then page = entry.id; break end
        end
        if page then break end
    end
    State.exit(fx)
    return page
end

local function Seed(fx, kind, target, mutate, also)
    local Win, ns = fx.Win, fx.ns
    local State = STATES[target.state or "plain"]
    State.enter(fx)
    Win.Show(nil, { page = target.page })
    local p
    for _, placed in ipairs(Win.placed) do
        if target.pick(placed, Win) then p = placed; break end
    end
    ok(p, "seed " .. kind .. ": the page still offers its control")
    if target.prepare then target.prepare(p) end
    eq(table.concat(Problems(Win, ns), "; "), "", "seed " .. kind .. ": clean before")
    local undo = mutate(p, Win)
    local seen = Kinds(Problems(Win, ns))
    ok(seen[kind], "seeded: a " .. kind .. " violation on " .. tostring(p and p.control.key) .. " is reported by that name (got " .. table.concat((function()
        local names = {}
        for k in pairs(seen) do names[#names + 1] = k end
        table.sort(names)
        return names
    end)(), ",") .. ")")
    local allowed = { [kind] = true }
    for _, k in ipairs(also or {}) do allowed[k] = true end
    for k in pairs(seen) do ok(allowed[k], "seed " .. kind .. ": no other kind than " .. k .. " is reported") end
    undo()
    ns.UI.CloseMenus()
    eq(table.concat(Problems(Win, ns), "; "), "", "seed " .. kind .. ": clean after")
    State.exit(fx)
end

local function Target(fx, run, pick, state, prepare)
    local page = Find(fx, pick, state)
    ok(page, run .. ": a real page offers the control to seed")
    return { page = page, pick = pick, state = state, prepare = prepare }
end

local function Class(class) return function(p) return p.control.class == class end end
local function Nudge(point, i, d) point[i] = point[i] + d; return function() point[i] = point[i] - d end end

local function Alone(p, Win)
    if not p.control.class or p.cell.row < 2 then return false end
    local at
    for i, q in ipairs(Win.placed) do
        if q ~= p and q.cell.row == p.cell.row then return false end
        if q == p then at = i end
    end
    local prev = Win.placed[at - 1]
    return prev and prev.control.class and prev.cell.row == p.cell.row - 1
end

local function Open(p)
    p.widget.button.scripts.OnClick(p.widget.button)
end

local function Walk(skinned)
    local run = skinned and "skinned" or "plain"
    local fx = Build({ skinned = skinned })
    local good, problem = pcall(function()
        local Win, ns = fx.Win, fx.ns
        eq(Win.contentWidth, 598, run .. ": the real hub page gives 598 px of content")
        local backing = { none = {}, one = { "Alt" }, many = {} }
        for i = 1, 12 do backing.many[i] = "Entry " .. i end
        local function ListOption(key, order)
            return { type = "list", order = order, name = "List " .. key, desc = "A probe list",
                get = function() return backing[key] end,
                add = function(_, text) table.insert(backing[key], text); return true end,
                remove = function(_, entry)
                    for i, v in ipairs(backing[key]) do if v == entry then table.remove(backing[key], i); return true end end
                    return false
                end }
        end
        local modal = { { text = "Alt", mode = "contains" }, { text = "Bank", mode = "exact" } }
        local function ModeOption(order)
            return { type = "list", order = order, name = "List modes", desc = "A probe list with modes",
                modes = { { value = "contains", text = "Contains" }, { value = "exact", text = "Exact" } },
                get = function() return modal end,
                add = function(_, text, mode) table.insert(modal, { text = text, mode = mode }); return true end,
                remove = function(_, text, mode)
                    for i, v in ipairs(modal) do if v.text == text and v.mode == mode then table.remove(modal, i); return true end end
                    return false
                end,
                setMode = function(_, text, to) for _, v in ipairs(modal) do if v.text == text then v.mode = to; return true end end return false end }
        end
        fx.AddFeature({ key = "ListProbe", title = "List Probe", alwaysOn = true, defaults = {},
            options = function()
                return { none = ListOption("none", 1), one = ListOption("one", 2), many = ListOption("many", 3),
                    modal = ModeOption(4),
                    after = { type = "toggle", order = 5, name = "After the lists",
                        get = function() return true end, set = function() end } }
            end })
        local seen = { slider = 0, dropdown = 0, action = 0, toggle = 0, input = 0, list = 0, disabledRow = 0, disabledCell = 0, gated = 0 }
        local function Walked(label)
            for _, client in ipairs({ "forever", "retail" }) do
                fx.SetClient(client)
                for _, entry in ipairs(fx.Entries()) do
                    Win.Show(nil, { page = entry.id })
                    ok(#Win.placed > 0, run .. " " .. label .. " " .. client .. ": " .. entry.id .. " draws its settings")
                    eq(table.concat(Problems(Win, ns), "; "), "",
                        run .. " " .. label .. " " .. client .. ": " .. entry.id .. " follows the settings design")
                    if entry.gated then seen.gated = seen.gated + 1 end
                    for _, p in ipairs(Win.placed) do
                        local w = p.widget
                        if w.slider then seen.slider = seen.slider + 1 end
                        if w.arrow then seen.dropdown = seen.dropdown + 1 end
                        if p.control.class == "action" then seen.action = seen.action + 1 end
                        if p.control.class == "toggle" then seen.toggle = seen.toggle + 1 end
                        if p.control.class == "input" then seen.input = seen.input + 1 end
                        if p.control.class == "list" then seen.list = seen.list + 1 end
                        if w.row and not w.row.enabled then seen.disabledRow = seen.disabledRow + 1 end
                        if w.hit and w.wash and not (w.enabled and not w.dim) then seen.disabledCell = seen.disabledCell + 1 end
                    end
                end
            end
        end

        Switch(fx, true)
        Walked("plain")
        for _, name in ipairs(REQUIRED) do
            fx.missing[name] = true
            Walked(name .. " missing")
            fx.missing = {}
        end
        Switch(fx, false)
        Walked("Enabled off")
        Switch(fx, true)
        for kind, n in pairs(seen) do ok(n > 0, run .. ": the walk meets " .. kind) end

        fx.SetClient("forever")
        Win.Show(nil, { page = "ListProbe" })
        local counts = { 0, 1, 12 }
        local lists = {}
        for at, p in ipairs(Win.placed) do
            if p.control.class == "list" then lists[#lists + 1] = { at = at, p = p } end
        end
        eq(#lists, 4, run .. ": the probe page draws its four lists")
        for i, item in ipairs(lists) do
            if i == 4 then break end
            local p = item.p
            eq(p.widget:Height(), ns.Widgets.Kit.ROW_H * (1 + counts[i]), run .. ": a list of " .. counts[i] .. " entries is one row taller per entry")
            local following = Win.placed[item.at + 1]
            ok(following, run .. ": a row follows list " .. i)
            eq(following.top, p.top + p.widget:Height() + ns.UI.Layout.ROW_GAP, run .. ": the row after list " .. i .. " starts one gap below its bottom")
        end
        local probe = lists[2].p.widget
        local renders = Win.renders
        eq(probe.opts.remove("Missing"), false, run .. ": a refused remove reports false")
        fx.env.RunTimers(1)
        eq(Win.renders, renders, run .. ": and the page is not rebuilt")
        eq(probe.opts.add("Second"), true)
        fx.env.RunTimers(1)
        ok(Win.renders > renders, run .. ": an accepted add rebuilds the page")
        probe.opts.remove("Second")
        Win.Show(nil, { page = "profiles" })
        local face
        for _, p in ipairs(Win.placed) do
            if p.widget.arrow and p.widget.enabled then face = p; break end
        end
        ok(face, run .. ": Profiles has an enabled dropdown")
        Open(face)
        ok(ns.UI.IsMenuOpen(face.widget.button), run .. ": the menu is open")
        eq(table.concat(Problems(Win, ns), "; "), "", run .. ": a dropdown with its menu open follows the design")
        ns.UI.CloseMenus()

        local function T(pick, state, prepare) return Target(fx, run, pick, state, prepare) end
        local field, toggle, header = T(Class("field")), T(Class("toggle")), T(function(p) return p.control.kind == "header" end)
        local action = T(Class("action"))
        local second = T(function(p) return p.control.class and p.cell.col == 2 end)
        local describe = T(function(p) return p.control.kind == "description" and p.widget.height > 0 end)
        local alone = T(Alone)
        local drop = T(function(p) return p.widget.arrow and p.widget.button and p.widget.enabled end)
        local slider = T(function(p) return p.widget.slider end)
        local menu = T(function(p) return p.widget.arrow and p.widget.button and p.widget.enabled end, "plain", Open)
        local box = T(function(p) return p.widget.hit and p.widget.wash and p.widget.enabled end)
        local textured = T(function(p)
            local any
            W.Each(p.widget.frame, function(o) if o.colorTexture and o ~= p.widget.wash then any = true end end, "")
            return p.control.class == "toggle" and any
        end)
        local offRow = T(function(p) return p.widget.row and not p.widget.row.enabled end, "off")
        local offCell = T(function(p) return p.widget.hit and p.widget.wash and not (p.widget.enabled and not p.widget.dim) end, "off")

        Seed(fx, "row-x", field, function(p) return Nudge(p.widget.frame.points[1], 4, 5) end)
        Seed(fx, "face-x", field, function(p) return Nudge(p.widget.row.face.points[1], 4, 5) end)
        Seed(fx, "face-width", field, function(p)
            p.widget.row.face.width = p.widget.row.face.width + 5
            return function() p.widget.row.face.width = p.widget.row.face.width - 5 end
        end)
        Seed(fx, "label-x", field, function(p) return Nudge(p.widget.row.label.points[1], 4, 5) end)
        Seed(fx, "cell-columns", toggle, function(p)
            local was = p.cell.columns
            p.cell.columns = 4
            return function() p.cell.columns = was end
        end)
        Seed(fx, "cell-x", toggle, function(p) return Nudge(p.widget.frame.points[1], 4, 5) end)
        Seed(fx, "cell-x", action, function(p) return Nudge(p.widget.frame.points[1], 4, 10) end)
        Seed(fx, "cell-x", T(function(p) return p.cell.columns == 2 and p.cell.col == 2 end), function(p)
            p.cell.columns = 3
            return function() p.cell.columns = 2 end
        end, { "cell-width" })
        Seed(fx, "cell-width", toggle, function(p)
            p.widget.frame.width = p.widget.frame.width + 1
            return function() p.widget.frame.width = p.widget.frame.width - 1 end
        end)
        Seed(fx, "header-x", header, function(p) return Nudge(p.widget.frame.points[1], 4, 5) end)
        Seed(fx, "header-title-x", header, function(p) return Nudge(p.widget.label.points[1], 4, 5) end)
        Seed(fx, "text-x", describe, function(p) return Nudge(p.widget.frame.points[1], 4, 5) end)
        Seed(fx, "title-x", toggle, function(_, win) return Nudge(win.title.points[1], 4, 5) end)
        Seed(fx, "row-height", toggle, function(p)
            p.widget.frame.height = p.widget.frame.height + 4
            return function() p.widget.frame.height = p.widget.frame.height - 4 end
        end)
        Seed(fx, "pitch", alone, function(p) return Nudge(p.widget.frame.points[1], 5, -3) end)
        Seed(fx, "row-top", second, function(p) return Nudge(p.widget.frame.points[1], 5, -3) end, { "pitch" })

        Seed(fx, "stretch", action, function(p)
            p.widget.button.height = 30
            return function() p.widget.button.height = 22 end
        end)
        Seed(fx, "wash", drop, function(p)
            local c = p.widget.row.wash.colorTexture
            local was = c[4]
            c[4] = 0.3
            return function() c[4] = was end
        end, { "alpha-colour" })
        Seed(fx, "wash", box, function(p)
            local c = p.widget.wash.colorTexture
            local was = c[4]
            c[4] = 0.3
            return function() c[4] = was end
        end, { "alpha-colour" })
        local function Greedy(region, wash)
            local was = region.scripts.OnEnter
            region.scripts.OnEnter = function(self) was(self); wash:Show() end
            return function() region.scripts.OnEnter = was end
        end
        Seed(fx, "wash", offRow, function(p) return Greedy(p.widget.row, p.widget.row.wash) end, { "hover" })
        Seed(fx, "wash", offCell, function(p) return Greedy(p.widget.hit, p.widget.wash) end, { "hover" })
        local function Highlight(region)
            local lit = region:CreateTexture(nil, "HIGHLIGHT")
            lit:SetColorTexture(1, 1, 1, 1)
            return function() lit:Hide() end
        end
        Seed(fx, "hover", drop, function(p)
            local button = p.widget.button
            if skinned then return Greedy(button, p.widget.row.wash) end
            return Highlight(button)
        end)
        Seed(fx, "hover", slider, function(p) return Highlight(p.widget.valueText) end)
        Seed(fx, "hover", offRow, function(p) return Highlight(p.widget.row) end)
        Seed(fx, "hover", box, function(p) return Highlight(p.widget.hit) end)
        Seed(fx, "alpha-frame", toggle, function(p)
            local was = p.widget.frame.alpha
            p.widget.frame.alpha = 0.37
            return function() p.widget.frame.alpha = was end
        end)
        Seed(fx, "alpha-colour", textured, function(p)
            local c
            W.Each(p.widget.frame, function(o) if not c and o.colorTexture and o ~= p.widget.wash then c = o.colorTexture end end, "")
            local was = c[4]
            c[4] = 0.37
            return function() c[4] = was end
        end)
        Seed(fx, "alpha-frame", menu, function(p)
            local owner = p.widget.button
            local frame
            W.Each(UIParent, function(o) if o.owner == owner then frame = o end end, "")
            ok(frame, run .. ": the open menu frame is found")
            local was = frame.alpha
            frame.alpha = 0.37
            return function() frame.alpha = was end
        end)
        Seed(fx, "slider", slider, function(p)
            p.widget.slider.width = 100
            return function() p.widget.slider.width = 164 end
        end)
        Seed(fx, "arrow", drop, function(p)
            local extra = p.widget.button:CreateTexture(nil, "OVERLAY")
            extra:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
            return function() extra:Hide() end
        end)
        Seed(fx, "arrow", drop, function(p)
            local hidden = {}
            W.Each(p.widget.button, function(o)
                if o.kind == "Texture" and (o.file or o.atlas) and o.shown ~= false then hidden[#hidden + 1] = o; o:Hide() end
            end)
            return function() for _, o in ipairs(hidden) do o:Show() end end
        end)
        if skinned then
            Seed(fx, "arrow", drop, function(p)
                p.widget.arrow:Show()
                return function() p.widget.arrow:Hide() end
            end)
        end
        local function Cut(p, label)
            local text = label.text
            label.text = LONG
            return function() label.text = text end
        end
        Seed(fx, "cut", field, function(p) return Cut(p, p.widget.row.label) end, { "tip" })
        Seed(fx, "cut", action, function(p) return Cut(p, p.widget.label) end, { "tip" })
        Seed(fx, "tip", field, function(p)
            local undo = Cut(p, p.widget.row.label)
            local row, was = p.widget.row, p.widget.row.TipLines
            row.TipLines = function() return { { left = "other" } } end
            return function() row.TipLines = was; undo() end
        end, { "cut" })
        Seed(fx, "tip", toggle, function(p) return Cut(p, p.widget.label) end, { "cut" })
    end)
    fx.Restore()
    if not good then error(problem, 0) end
end

Walk(false)
Walk(true)
