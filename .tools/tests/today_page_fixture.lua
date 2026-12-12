local STUBS = { "Route", "Tracker", "Farm", "Shelf" }
local STATES = { sparse = true, typical = true, full = true }
local TICKS = { 0.25, 0.5, 0.625, 0.875 }
local LONG = " " .. string.rep("A long line of text that never fits. ", 6)

local function Section(id, group, order, title)
    return {
        id = id, group = group, order = order, title = title,
        build = function(host, width, height)
            local page = CreateFrame("Frame", nil, host)
            page:SetAllPoints(host)
            page:SetSize(width, height)
            return page
        end,
        show = function() end,
    }
end

local function Data(SEP, cut, acts)
    local function T(s) return cut and (s .. LONG) or s end
    local function Act(name) return function() acts[#acts + 1] = name end end
    local function Entries()
        return {
            Route = { text = T("Route"), detail = T("2 stops left"), icon = "hubRoute", section = "route", value = "29 min" },
            Tracker = { text = T("Timbermaw Hold"), detail = T("Honored" .. SEP .. "1,780/h"), icon = "hubReputation", value = "00:42:10",
                bar = { cur = 1969, max = 3000, reaction = 6 }, section = "reputation", target = { faction = 576 },
                pause = Act("pause tracker"), stop = Act("stop tracker") },
            Farm = { text = T("Farming"), detail = T("37 items"), icon = "hubFarming", section = "today", value = "00:18:05", paused = true,
                pause = Act("pause farm"), stop = Act("stop farm") },
            Shelf = { text = T("Library Books"), detail = T("2 found, not handed in"), icon = "hubBooks", section = "books" },
        }
    end
    local add = { icon = "add", verb = "Add to the route", detail = "Routes every quest ready to turn in.", run = Act("add") }
    local function Line(text, detail, value, extra)
        local line = { text = T(text), detail = detail and T(detail), value = value }
        for k, v in pairs(extra or {}) do line[k] = v end
        return line
    end
    local rep = { title = "To pick up", value = "42 quests", detail = "in 12 factions", detail2 = "2 starred", section = "reputation" }
    local books = { title = "Books", value = "31 / 40", cur = 31, max = 40, ticks = TICKS, detail = "4 to next reward",
        detail2 = "2 found", section = "books" }
    local stop = { title = "Route stop", value = "3 of 9", cur = 2, max = 9, detail = "29 min left", detail2 = "Next: Salfa", section = "route" }
    local typical = {
        Route = { Line("Quest turn-ins", "Wild Guardians, Cleansing Felwood", "2", { icon = "questActive", section = "route", action = add }) },
        Tracker = { Line("Rep hand-ins", "14 Winterfall Spirit Beads held (Timbermaw Hold)", "+350",
            { iconFile = 133940, valueColor = "green", section = "reputation", target = { faction = 576 } }) },
        RepFinder = { Line("Reputation quests", "Most: Timbermaw Hold (3), Argent Dawn (2)", "6", { icon = "hubReputation", section = "reputation" }) },
        Shelf = { Line("Library Books", "2 ready to hand in", "2", { icon = "hubBooks", section = "books" }),
            Line("Writ market", "Rep writs 12% below usual", "-12%", { icon = "hubWrits", valueColor = "green" }) },
    }
    local full = { Route = {}, Tracker = {}, Farm = {}, Shelf = {} }
    for i = 1, 9 do
        local key = STUBS[(i - 1) % #STUBS + 1]
        local list = full[key]
        list[#list + 1] = Line("Ready line " .. i, "Detail of line " .. i, tostring(i), { icon = "hubToday", section = i % 2 == 0 and "route" or nil,
            action = i == 1 and add or nil })
    end
    local function Running(keys)
        local all, out = Entries(), {}
        for _, k in ipairs(keys) do out[k] = all[k] end
        return out
    end
    return {
        sparse = { lines = {}, running = {}, starred = {}, available = function() return 0 end,
            progress = { Route = { title = "Route stop", value = "No route", valueColor = "grey", detail2 = "Plan one on Route", tip = "Nothing new to add to the route.", section = "route" },
                RepFinder = rep, Shelf = books } },
        typical = { lines = typical, running = Running({ "Tracker", "Farm" }), starred = { 576, 9003 },
            available = function(i) return i <= 3 and i or 0 end, progress = { Route = stop, RepFinder = rep, Shelf = books } },
        full = { lines = full, running = Running(STUBS), starred = "extras", available = function(i) return i end,
            progress = { Route = stop, RepFinder = rep, Shelf = books } },
    }
end

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function(opts)
    opts = opts or {}
    local fx = { state = opts.state or "typical", calls = {}, acts = {} }
    assert(STATES[fx.state], "today_page_fixture: unknown state " .. tostring(fx.state))
    local counts = {}
    local function Count(key, kind)
        counts[key] = counts[key] or {}
        counts[key][kind] = (counts[key][kind] or 0) + 1
        fx.calls[kind] = math.max(fx.calls[kind] or 0, counts[key][kind])
    end
    function fx.ResetCalls()
        counts = {}
        for _, kind in ipairs({ "today", "running", "progress" }) do fx.calls[kind] = 0 end
    end
    fx.ResetCalls()
    local function Now() return fx.data[fx.state] end
    local withProgress = opts.progress ~= false
    local repHub = { today = function() Count("RepFinder", "today"); return fx.data and Now().lines.RepFinder end }
    if withProgress then
        repHub.progress = function() Count("RepFinder", "progress"); return Now().progress.RepFinder end
    end
    fx.resetSeconds = 14 * 3600 + 1200
    if opts.reset ~= false and not _G.C_DateAndTime then
        _G.C_DateAndTime = { GetSecondsUntilDailyReset = function() return fx.resetSeconds end }
    end
    local Window = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
    local wfx = Window({ atlases = opts.atlases, skinned = opts.skinned, realWidths = opts.realWidths, extraFactions = 12, repHub = repHub })
    local hubFx, env = wfx.hubFx, wfx.env
    if not ns.UI.IsMenuOpen then addon("Core/UI/Menu.lua") end
    hubFx.SetRunning("Probe", false)
    if opts.reputation == false then hubFx.SetRunning("RepFinder", false) end
    fx.data = Data(ns.UI.Style.SEP, opts.cut, fx.acts)
    for _, st in pairs(fx.data) do
        st.entries = {}
        for _, key in ipairs(STUBS) do
            if st.running[key] then st.entries[#st.entries + 1] = st.running[key] end
        end
    end

    local sections = { Route = Section("route", "go", 20, "Route"), Shelf = Section("books", "track", 20, "Books") }
    local hints = { Route = "Plan one on the Route page.", Tracker = "Start one on the Tracking page.", Farm = "Starts when you cast Fishing." }
    for _, key in ipairs(STUBS) do
        local hub = {
            section = sections[key],
            today = function() Count(key, "today"); return Now().lines[key] end,
            running = function() Count(key, "running"); return Now().running[key] end,
        }
        if withProgress then hub.progress = function() Count(key, "progress"); return Now().progress[key] end end
        if hints[key] then
            hub.helper = { hint = hints[key], running = function() return Now().running[key] ~= nil end,
                toggle = function() fx.acts[#fx.acts + 1] = "toggle " .. key end }
        else
            hub.helper = { state = function() return "2 found", "white" end }
        end
        ns.Hub.AddFeature({ key = key, title = key, icon = ({ Tracker = "hubReputation", Farm = "hubFarming" })[key], hub = hub })
    end

    local build = ns.HubToday.SECTION.build
    ns.HubToday.SECTION.build = function(...)
        fx.page = build(...)
        return fx.page
    end

    local function Apply()
        local st = Now()
        local fav = {}
        if st.starred == "extras" then
            for i = 1, 12 do fav[i] = 9000 + i end
            fav[#fav + 1] = 270
        else
            for i, id in ipairs(st.starred) do fav[i] = id end
        end
        ns.CharData("repFinder").favourites = fav
        for _, fm in ipairs(wfx.model.factions) do
            local id = fm.faction.id
            if id > 9000 then fm.available = st.available(id - 9000) elseif id == 576 then fm.available = st.available(1) end
        end
    end

    function fx.SetState(state)
        assert(STATES[state], "today_page_fixture: unknown state " .. tostring(state))
        fx.state = state
        Apply()
        ns.Hub.Refresh()
        env.RunTimers()
    end

    Apply()
    assert(ns.Hub.Open("today"), "today_page_fixture: Today did not open: " .. table.concat(wfx.errors, "; "))
    env.RunTimers()
    fx.hub, fx.ns, fx.env, fx.errors, fx.R, fx.model, fx.hubFx = wfx.hub, ns, env, wfx.errors, wfx.R, wfx.model, hubFx
    fx.Done = wfx.Done
    return fx
end
