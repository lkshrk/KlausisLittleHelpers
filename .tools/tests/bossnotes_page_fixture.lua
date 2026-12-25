local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ZoneHeader", "GroupHeader", "TextArea", "EmptyState", "Window",
    "Grid", "TitleBand", "Panel", "TwoLineRow", "Menu", "FilterButton" }
local FILES = { "BossNotesLogic", "BossNotesState", "BossNotesSettings", "BossNotesRaids", "BossNotesRaid", "BossNotesPreview", "BossNotesText", "BossNotesRefs", "UI/NoteWindow", "UI/InsertBar", "UI/Page", "BossNotes" }

local STATES = {
    typical = { notes = { [3337] = "Tank left", [3344] = "Save cooldowns\nfor the end", [3347] = "Interrupt" } },
    empty = { notes = {} },
    preview = { notes = { [3337] = "Tank left" }, preview = true },
    single = { notes = { [1084] = "Fear ward" }, selected = 1084 },
}

local function Facade(accent)
    local function Noop() end
    return {
        GetAccentColor = function() return accent[1], accent[2], accent[3] end,
        GetPanelColor = function() return 0.1, 0.11, 0.12, 0.9 end,
        OnLooksChanged = Noop,
        Shell = Noop, Button = Noop, EditBox = Noop, Panel = Noop, Inset = Noop, PageButton = Noop, CloseButton = Noop,
        ApplyBarFill = Noop,
    }
end

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function(opts)
    opts = opts or {}
    local env = assert(loadfile(".tools/tests/frames.lua"))().Install()
    local saved = {}
    local function SetG(name, value)
        if not saved[name] then saved[name] = { rawget(_G, name) } end
        _G[name] = value
    end
    ns = { Data = {} }
    local register
    if opts.skinned then SetG("EllesmereUI", { RegisterSkin = function(_, fn) register = fn end }) end
    addon("Core/Core.lua")
    addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs(CORE) do addon("Core/UI/" .. f .. ".lua") end

    local db, settings, errors, printed = { global = {}, char = opts.char or {} }, {}, {}, {}
    local instance = 0
    ns.GetDB = function() return db end
    ns.CharData = function(key) db.char[key] = db.char[key] or {}; return db.char[key] end
    ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    ns.Print = function(msg) printed[#printed + 1] = msg end
    SetG("geterrorhandler", function() return function(e) errors[#errors + 1] = tostring(e) end end)
    SetG("UISpecialFrames", {})
    SetG("time", function() return 1000 end)
    SetG("GetInstanceInfo", function() return "x", "raid", 3, "", 20, 0, false, instance end)
    SetG("RequestRaidInfo", function() end)
    SetG("C_RaidLocks", { IsEncounterComplete = function() return false end })
    SetG("GetSubZoneText", function() return "" end)
    SetG("GetMinimapZoneText", function() return "" end)
    SetG("C_Map", { GetAreaInfo = function() return nil end })
    for name, value in pairs(opts.globals or {}) do SetG(name, value) end

    local hubFx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install({ noToday = true, noHelpers = true })
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 })) end
    if opts.probe ~= false then hubFx.Probe() end

    local spec
    ns.RegisterFeature = function(s) spec = s end
    if not opts.retail then addon("Features/BossNotes/Data/Bosses.lua") end
    for _, name in ipairs(FILES) do addon("Features/BossNotes/" .. name .. ".lua") end
    local BN = ns.BossNotes
    local fx = { env = env, errors = errors, printed = printed, db = db, ns = ns, BN = BN, spec = spec, hubFx = hubFx, skinned = opts.skinned == true }
    local section = spec.hub.section
    local build = section.build
    section.build = function(...)
        fx.page = build(...)
        fx.page.text.box.height = 14 -- the client sizes a multi-line box
        return fx.page
    end
    ns.Hub.RegisterSection(section, "BossNotes")
    hubFx.Other()
    spec.enable()

    function fx.Char() return ns.CharData("bossNotes") end
    function fx.Enter(map)
        instance = map
        env.FireEvent("PLAYER_ENTERING_WORLD")
    end
    function fx.Open(target)
        assert(ns.Hub.Open("bossnotes", target), "bossnotes_page_fixture: the page did not open: " .. table.concat(errors, "; "))
        env.RunTimers()
        fx.hub = hubFx.Frame()
        return fx.page
    end
    function fx.Close()
        if fx.hub then fx.hub:Hide() end
    end
    function fx.Choices(which) return fx.page.band[which].choices() end
    function fx.Pick(which, text)
        local button, picked = fx.page.band[which], nil
        local open = ns.UI.DropdownMenu
        ns.UI.DropdownMenu = function(_, items)
            for _, item in ipairs(items) do
                if item.text == text then picked = item end
            end
        end
        env.Fire(button, "OnClick", "LeftButton")
        ns.UI.DropdownMenu = open
        assert(picked, "bossnotes_page_fixture: no choice " .. tostring(text)).onClick()
    end
    function fx.Click(frame) env.Fire(frame, "OnClick", "LeftButton") end
    function fx.Type(text)
        local box = fx.page.text.box
        box.text, box.cursor = text, #text
        env.Fire(box, "OnTextChanged", true)
    end
    function fx.SetState(name)
        local st = assert(STATES[name], "bossnotes_page_fixture: unknown state " .. tostring(name))
        db.global.BossNotes = { notes = {} }
        for id, text in pairs(st.notes) do db.global.BossNotes.notes[id] = text end
        fx.Char().selected = st.selected
        fx.Close()
        BN.StopPreview()
        fx.Open()
        if st.preview then BN.StartPreview() end
    end
    function fx.Done()
        eq(#errors, 0, "bossnotes_page_fixture: errors under the hub's error handler: " .. tostring(errors[1]))
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    if opts.open ~= false then fx.SetState(opts.state or "typical") end
    return fx
end
