local Build = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
local W = assert(loadfile(".tools/tests/repfinder_walk.lua"))()
local STRETCH = "UIMenuButtonStretchTemplate"
local RUNS = { { name = "all atlases", atlases = "all" }, { name = "no atlases" }, { name = "skinned", skinned = true } }

local function Report(list, what)
    ok(#list == 0, what .. ": " .. table.concat(list, "; "))
end

local function FullFrame(t)
    if #t.points ~= 2 then return false end
    for _, p in ipairs(t.points) do
        if (p[1] ~= "TOPLEFT" and p[1] ~= "BOTTOMRIGHT") or p[2] ~= t.parent or p[4] ~= 0 or p[5] ~= 0 then return false end
    end
    return true
end

local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Join = HUB.Join
local Seeds = setfenv(assert(loadfile(".tools/tests/hub_walk_seeds.lua")), getfenv(1))()

local CONTROLS = W.Allow(Join({
    { "factionRow", "overview row, a flat 384x26 tile" },
    { "questRow", "quest log row, 36 px" },
    { "stepRow", "chain step line, 18 px" },
    { "zoneHeader", "group header, Layout.HEADER_H" },
    { "rewardRow", "reward row, 38 px" },
    { "itemEntry", "the quest frame's large item button, 147x41" },
    { "priceToken", "reward price part, 18 px" },
    { "lossButton", "reputation loss icon in a row, 12 or 14 px" },
    { "repBox", "hover target over a quest row's rep text" },
    { "loss", "the detail page's loss icon, 14 px" },
    { "clearButton", "SearchBoxTemplate's own clear button" },
}, HUB.controls))
local CONTROL_OK = {
    factionRow = function(o) return o.width == 384 and o.height == 26 end,
    questRow = function(o) return o.height == 36 end,
    stepRow = function(o) return o.height == 18 end,
    zoneHeader = function(o, L) return o.height == L.HEADER_H end,
    rewardRow = function(o) return o.height == 38 end,
    itemEntry = function(o) return o.width == 147 and o.height == 41 end,
    priceToken = function(o) return o.height == 18 end,
    lossButton = function(o) return o.width == o.height and (o.height == 12 or o.height == 14) end,
    repBox = function(o) return o.height == math.ceil(o:GetParent().rep:GetStringHeight()) end,
    loss = function(o) return o.width == 14 and o.height == 14 end,
    close = function(o) return o.template == "UIPanelCloseButtonNoScripts" or (o.SetIconSize ~= nil and o.height == 24) end,
    ["lines[]"] = function(o, L) return o.width == 149 and o.height == L.HEADER_H end,
    ["runLines[]"] = function(o, L) return o.width == 149 and o.height == L.HEADER_H end,
    settings = function(o) return o.SetIconSize ~= nil and o.width == 24 and o.height == 24 end,
    clearButton = function(o) return o.parent and o.parent.template == "SearchBoxTemplate" end,
    bookRow = function(o) return o.height == 36 end,
    ["rows[]"] = function(o, L) return o.height == L.HEADER_H end,
}

local function Controls(root, allow, L)
    local bad = {}
    W.Each(root, function(o, path)
        if o.kind ~= "Button" and o.kind ~= "CheckButton" then return end
        local label, kind = W.Label(o), W.Kind(o)
        local size = tostring(o.width) .. "x" .. tostring(o.height)
        for _, named in ipairs({ "close", "settings" }) do
            if label == named and allow.Match(named) then
                if not CONTROL_OK[named](o, L) then bad[#bad + 1] = path .. " " .. named .. " at " .. size end
                return
            end
        end
        if o.template == STRETCH then
            if o.height ~= 22 then bad[#bad + 1] = path .. " stretch button at " .. size end
            return
        end
        if o.Text then bad[#bad + 1] = path .. " labelled button on " .. tostring(o.template); return end
        if o.template == nil and o.height == 22 then
            local arrow = (label == "prev" or label == "next") and W.Label(o.parent) == "nav"
            if not arrow and kind ~= "searchHost" then bad[#bad + 1] = path .. " raw 22 px button" end
            return
        end
        if kind == "iconButton" then
            if o.width ~= o.height or (o.height ~= 16 and o.height ~= 20) then bad[#bad + 1] = path .. " icon button at " .. size end
            return
        end
        local key = kind or label
        if CONTROL_OK[key] and allow.Match(key) then
            if not CONTROL_OK[key](o, L) then bad[#bad + 1] = path .. " " .. key .. " at " .. size end
            return
        end
        bad[#bad + 1] = path .. " unlisted control " .. size .. " " .. tostring(o.template)
    end)
    return bad
end

local HIGHLIGHTS = W.Allow({ { "pageArrow", "Blizzard's buttonHighlight ADD art on the page arrows" } })

local function Washes(root, allow, UI, selectedAlpha, fire)
    local bad = {}
    W.Each(root, function(o, path)
        if o.kind == "Texture" and o.layer == "HIGHLIGHT" and o.colorTexture then
            local c = o.colorTexture
            if c[1] ~= 1 or c[2] ~= 1 or c[3] ~= 1 or not W.Near(c[4], UI.HOVER_ALPHA) then bad[#bad + 1] = path .. " wash colour" end
            if not FullFrame(o) then bad[#bad + 1] = path .. " wash inset" end
        end
        if (o.kind == "Button" or o.kind == "Frame") and o.highlightTexture then
            local label = W.Label(o)
            local arrow = (label == "prev" or label == "next") and W.Label(o.parent) == "nav"
            if not (arrow and allow.Match("pageArrow")) then bad[#bad + 1] = path .. " highlight texture" end
        end
        local wash = (o.kind == "Button" or o.kind == "Frame") and (o.hl or o.wash)
        if wash and wash.kind == "Texture" and o.scripts.OnEnter and not o.inert and W.Visible(o, root) then
            local selected = (o.selected or (o.current and W.Label(o) == "lines[]")) and true or false
            fire(o, "OnEnter")
            if wash.shown == false then bad[#bad + 1] = path .. " no wash on hover" end
            local want = selected and selectedAlpha or UI.HOVER_ALPHA
            if not W.Near(wash.colorTexture and wash.colorTexture[4], want) then bad[#bad + 1] = path .. " hover wash alpha " .. tostring(wash.colorTexture and wash.colorTexture[4]) end
            if not FullFrame(wash) then bad[#bad + 1] = path .. " hover wash inset" end
            fire(o, "OnLeave")
            if not selected and wash.shown ~= false then bad[#bad + 1] = path .. " wash stays after leave" end
        end
    end)
    return bad
end

local ALPHA_ALLOW = W.Allow({
    { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9)" },
})

local function Alphas(root, allow, UI, runName)
    local scale = { 0, 1, UI.HOVER_ALPHA, UI.RULE_ALPHA, UI.IDLE_ALPHA, UI.DISABLED_ALPHA, UI.TILE_ALPHA, UI.SELECTED_ALPHA, UI.TRACK_ALPHA }
    local function OnScale(a)
        for _, v in ipairs(scale) do if W.Near(a, v) then return true end end
        return false
    end
    local bad = {}
    W.Each(root, function(o, path)
        if o.alpha ~= nil and not OnScale(o.alpha) then bad[#bad + 1] = path .. " alpha " .. o.alpha end
        local c = o.colorTexture
        if c and not OnScale(c[4]) then
            if not (runName == "skinned" and W.Near(c[4], 0.9) and allow.Match("skinned:panelColour")) then
                bad[#bad + 1] = path .. " colour alpha " .. tostring(c[4])
            end
        end
    end)
    return bad
end

local function AtlasIndex(T)
    local index = {}
    for name, spec in pairs(T.NAMES) do
        if spec.atlas then index[spec.atlas] = { name = name, spec = spec } end
    end
    return index
end

local function NativeCaps(root, T)
    local index, bad = AtlasIndex(T), {}
    W.Each(root, function(o, path)
        if o.kind ~= "Texture" or not o.atlas then return end
        local e = index[o.atlas]
        if not e then return end
        local w, h = o.width or 0, o.height or 0
        local dims, native = e.spec.atlasDims, e.spec.atlasNative
        if dims and (w > dims[1] or h > dims[2]) then bad[#bad + 1] = path .. " " .. e.name .. " " .. w .. "x" .. h .. " over " .. dims[1] .. "x" .. dims[2] end
        if native and (w > native or h > native) then bad[#bad + 1] = path .. " " .. e.name .. " " .. w .. "x" .. h .. " over native " .. native end
    end)
    return bad
end

local BLANK_ALLOW = W.Allow({
    { "SearchBoxTemplate", "the search box template draws its own Left/Middle/Right and magnifier art" },
})

local function Art(o) return o.file or o.atlas or o.colorTexture end

local function Blanks(root, allow, T)
    local bad = {}
    W.Each(root, function(o, path)
        if o.kind ~= "Texture" or not W.Visible(o, root) then return end
        if not Art(o) then
            if not (o.parent and o.parent.template == "SearchBoxTemplate" and allow.Match("SearchBoxTemplate")) then bad[#bad + 1] = path .. " blank" end
            return
        end
        local name = o.iconName or (o.parent and o.parent.icon == o and o.parent.SetIconSize and o.parent.iconName)
        if name then
            local r = name == "done" and (T.Resolve("stepCheck") or T.Resolve("stepDone") or T.Resolve("met")) or T.Resolve(name)
            local want = r and (r.atlas or r.file)
            if want and want ~= (o.atlas or o.file) then bad[#bad + 1] = path .. " " .. name .. " shows stale art " .. tostring(o.atlas or o.file) end
            if not r and (o.atlas or o.file) then bad[#bad + 1] = path .. " " .. name .. " unresolved, shows stale art " .. tostring(o.atlas or o.file) end
        end
    end)
    return bad
end

local MEANING = W.Allow({
    { "done:factionRow.statusIcon", "an overview row's done or exalted state" },
    { "done:left.countIcon", "the quest list's N/M completed count" },
    { "done:zoneHeader.status", "a reward standing reached" },
    { "done:stepRow.mark", "a completed chain step" },
    { "lock:factionRow.statusIcon", "an overview row with nothing to start yet" },
    { "lock:zoneHeader.status", "a reward standing not reached" },
    { "lock:questRow.icon", "a quest that cannot start" },
    { "lock:reqLines[].status", "an unmet requirement line" },
    { "done:reqLines[].status", "a met requirement line" },
    { "lock:detail.stateIcon", "the detail page's state icon for a quest that cannot start" },
})

local function Assets(T, names)
    local set = {}
    for _, n in ipairs(names) do
        local r = T.Resolve(n)
        if r then set[r.atlas or r.file] = true end
    end
    return set
end

local function Meanings(root, allow, T)
    local done, lock = Assets(T, { "stepCheck", "stepDone", "met" }), Assets(T, { "lockQuest" })
    local bad = {}
    W.Each(root, function(o, path)
        if o.kind ~= "Texture" or not W.Visible(o, root) then return end
        local art = o.atlas or o.file
        local meaning = art and (done[art] and "done" or lock[art] and "lock")
        if not meaning then return end
        local _, owner = W.Owner(o)
        local key = meaning .. ":" .. (owner or W.Label(o.parent)) .. "." .. W.Label(o)
        if not allow.Match(key) then bad[#bad + 1] = path .. " " .. key end
    end)
    return bad
end

local function IdleDisabled(root, UI)
    local bad, seen = {}, { icon = 0, face = 0 }
    W.Each(root, function(o, path)
        if W.Kind(o) == "iconButton" and o.SetActive then
            seen.icon = seen.icon + 1
            local was = o:IsEnabled()
            o:SetActive(false)
            if not W.Near(o.icon.alpha, UI.DISABLED_ALPHA) then bad[#bad + 1] = path .. " disabled at " .. tostring(o.icon.alpha) end
            o:SetActive(true)
            local idle = o.idleAlpha or 1
            if not (W.Near(idle, 1) or W.Near(idle, UI.IDLE_ALPHA)) then bad[#bad + 1] = path .. " idle alpha " .. tostring(idle) end
            if not W.Near(o.icon.alpha, idle) then bad[#bad + 1] = path .. " enabled at " .. tostring(o.icon.alpha) end
            o:SetActive(was)
        elseif o.template == STRETCH and o.faceFrame and o.SetActive then
            seen.face = seen.face + 1
            local was = o:IsEnabled()
            o:SetActive(false)
            if not W.Near(o.faceFrame.alpha, UI.DISABLED_ALPHA) then bad[#bad + 1] = path .. " face not dimmed while disabled" end
            o:SetActive(true)
            if not W.Near(o.faceFrame.alpha, 1) then bad[#bad + 1] = path .. " face dimmed while enabled" end
            o:SetActive(was)
        end
    end)
    return bad, seen
end

local RF_LISTS = { controls = CONTROLS, highlights = HIGHLIGHTS, alphas = ALPHA_ALLOW, blanks = BLANK_ALLOW, meaning = MEANING }
local BOOK_LISTS = assert(loadfile(".tools/tests/design_walk_lists.lua"))()(W)

local function Walk(fx, lists, run, what, L, Check)
    local UI, T = fx.ns.UI, fx.ns.UI.Textures
    local root = fx.hub or fx.win
    Check(Controls(root, lists.controls, L), what .. "controls off the 22 px stretch, icon or listed sizes")
    Check(Washes(root, lists.highlights, UI, UI.SELECTED_ALPHA, fx.env.Fire), what .. "hover washes")
    Check(Alphas(root, lists.alphas, UI, run.skinned and "skinned" or run.name), what .. "alphas off the scale")
    if run.atlases == "all" then Check(NativeCaps(root, T), what .. "atlases above native") end
    if (not run.atlases or run.atlases == "none") and not run.skinned then Check(Blanks(root, lists.blanks, T), what .. "blank or stale textures") end
    Check(Meanings(root, lists.meaning, T), what .. "done or lock art used for another meaning")
end

local seeded = false
for _, run in ipairs(RUNS) do
    local fx = Build(run)
    local UI, L, T = fx.ns.UI, fx.R.UI.Layout, fx.ns.UI.Textures
    if not seeded then
        seeded = true
        local seed = CreateFrame("Frame", nil, UIParent)
        local tall = CreateFrame("Button", nil, seed, STRETCH); tall:SetSize(80, 24)
        local panel = CreateFrame("Button", nil, seed, "UIPanelButtonTemplate"); panel:SetSize(80, 22)
        local adhoc = CreateFrame("Button", nil, seed); adhoc:SetSize(24, 24); adhoc.icon = adhoc:CreateTexture()
        local raw = CreateFrame("Button", nil, seed); raw:SetSize(60, 22)
        local found = table.concat(Controls(seed, W.Allow({}), L), "; ")
        ok(found:find("stretch button at 80x24", 1, true), "seeded: a 24 px control is flagged: " .. found)
        ok(found:find("labelled button on UIPanelButtonTemplate", 1, true), "seeded: a panel button is flagged")
        ok(found:find("unlisted control 24x24", 1, true), "seeded: an ad hoc icon button is flagged")
        ok(found:find("raw 22 px button", 1, true), "seeded: a raw 22 px button is flagged")

        Seeds({ Controls = Controls, Washes = Washes, W = W, UI = UI, L = L, Fire = fx.env.Fire })

        local aseed = CreateFrame("Frame", nil, UIParent)
        aseed:CreateTexture():SetAlpha(0.4)
        aseed:CreateTexture():SetColorTexture(0, 0, 0, 0.3)
        found = table.concat(Alphas(aseed, W.Allow({}), UI, "seed"), "; ")
        ok(found:find("alpha 0.4", 1, true), "seeded: an off-scale alpha is flagged: " .. found)
        ok(found:find("colour alpha 0.3", 1, true), "seeded: an off-scale fill alpha is flagged")

        local iseed = CreateFrame("Frame", nil, UIParent)
        local big = iseed:CreateTexture(); T.Apply(big, "lockQuest"); big:SetSize(30, 30)
        local wide = iseed:CreateTexture(); T.Apply(wide, "completedHidden"); wide:SetSize(40, 30)
        found = table.concat(NativeCaps(iseed, T), "; ")
        ok(found:find("lockQuest 30x30 over native 18", 1, true), "seeded: an icon drawn above native is flagged: " .. found)
        ok(found:find("completedHidden 40x30 over 36x30", 1, true), "seeded: a wide atlas above its dims is flagged")

        local bseed = CreateFrame("Frame", nil, UIParent)
        bseed:CreateTexture()
        local stale = bseed:CreateTexture(); T.Apply(stale, "lockQuest"); stale.iconName = "questAvailable"
        found = table.concat(Blanks(bseed, W.Allow({}), T), "; ")
        ok(found:find("blank", 1, true), "seeded: a texture with no art is flagged: " .. found)
        ok(found:find("questAvailable shows stale art", 1, true), "seeded: a texture keeping the previous art is flagged")
        local starAtlas = fx.env.atlases["auctionhouse-icon-favorite"]
        fx.env.atlases["auctionhouse-icon-favorite"] = nil
        local useq = CreateFrame("Frame", nil, UIParent)
        local unresolved = useq:CreateTexture(); T.Apply(unresolved, "lockQuest"); unresolved.iconName = "star"
        T.Apply(unresolved, "star")
        found = table.concat(Blanks(useq, W.Allow({}), T), "; ")
        ok(found:find("star unresolved, shows stale art", 1, true), "seeded: a name that does not resolve and keeps the old art is flagged: " .. found)
        fx.env.atlases["auctionhouse-icon-favorite"] = starAtlas

        local mseed = CreateFrame("Frame", nil, UIParent)
        local eye = mseed:CreateTexture(); T.Apply(eye, "met")
        local padlock = mseed:CreateTexture(); T.Apply(padlock, "lockQuest")
        found = table.concat(Meanings(mseed, W.Allow({}), T), "; ")
        ok(found:find("done:?", 1, true), "seeded: the done check used elsewhere is flagged: " .. found)
        ok(found:find("lock:?", 1, true), "seeded: the lock used elsewhere is flagged")
        local other = CreateFrame("Frame", nil, UIParent)
        other.status = other:CreateTexture(); T.Apply(other.status, "lockQuest")
        other.countIcon = other:CreateTexture(); T.Apply(other.countIcon, "met")
        found = table.concat(Meanings(other, W.Allow({}), T), "; ")
        ok(found:find("lock:?.status", 1, true) and found:find("done:?.countIcon", 1, true),
            "seeded: a listed field name on another frame is still flagged: " .. found)

        local dseed = CreateFrame("Frame", nil, UIParent)
        local undimmed = UI.IconButton(dseed, { icon = "gear", size = 20 })
        function undimmed:SetActive(on) self:SetEnabled(on) end
        local faced = UI.Style.Button(dseed, { text = "x", template = STRETCH })
        fx.ns.UI.Style.ButtonFace(faced)
        function faced:SetActive(on) self:SetEnabled(on) end
        UI.IconButton(dseed, { icon = "gear", size = 20, idleAlpha = 0.5 })
        found = table.concat((IdleDisabled(dseed, UI)), "; ")
        ok(found:find("disabled at 1", 1, true), "seeded: an icon button that does not dim is flagged: " .. found)
        ok(found:find("face not dimmed while disabled", 1, true), "seeded: a stretch button face that does not dim is flagged")
        ok(found:find("idle alpha 0.5", 1, true), "seeded: an idle alpha off the scale is flagged")
    end

    local function Check(list, what) Report(list, run.name .. ": " .. what) end
    Walk(fx, RF_LISTS, run, "", L, Check)
    if not run.atlases and not run.skinned then
        local hide
        W.Each(fx.win, function(o) if W.Label(o) == "hide" and o.icon then hide = o end end)
        ok(hide, "the walk finds the Hide completed toggle")
        local done = Assets(T, { "stepCheck", "stepDone", "met" })
        ok(hide and not done[hide.icon.file or hide.icon.atlas or ""], "the Hide completed toggle never falls back to the done check")
    end
    local idleBad, idleSeen = IdleDisabled(fx.hub, UI)
    Check(idleBad, "idle and disabled rendering")
    ok(idleSeen.icon >= 4, run.name .. ": the walk reached the icon buttons: " .. idleSeen.icon)
    eq(idleSeen.face, 2, run.name .. ": the mark control and the eye toggle carry a face")
    fx.win.page.detail:Update(fx.fm.recs[103], fx.fm, { selected = { [576] = 103 } })
    Check(Meanings(fx.hub, MEANING, T), "blocked quest detail: done or lock art used for another meaning")
    fx.win.page:SetView("rewards")
    Walk(fx, RF_LISTS, run, "rewards view: ", L, Check)
    local running = {}
    for i = 1, 14 do running[i] = { text = "Running " .. i } end
    fx.hub.rail:Update(fx.ns.Hub.Sections(), "reputation", {}, running)
    ok(fx.hub.rail.more:IsShown() and fx.hub.rail.more:GetText():find("more", 1, true), run.name .. ": the rail shows its +N more line")
    Walk(fx, RF_LISTS, run, "rail overflow: ", L, Check)
    fx.Done()
end

local BuildBooks = setfenv(assert(loadfile(".tools/tests/books_window_fixture.lua")), getfenv(1))()
local BOOK_RUNS = { { name = "books, all atlases", atlases = "all" }, { name = "books, no atlases", atlases = "none" },
    { name = "books, skinned", atlases = "none", skinned = true }, { name = "books without TomTom", atlases = "all", tomtom = false },
    { name = "books without the planner", atlases = "all", planner = false } }
for _, run in ipairs(BOOK_RUNS) do
    local fx = BuildBooks(run)
    local UI = fx.ns.UI
    local function Check(list, what) Report(list, run.name .. ": " .. what) end
    fx.Mixed()
    ok(fx.win.hint and fx.win.hint.shown, run.name .. ": a hint block is open")
    Walk(fx, BOOK_LISTS, run, "hint open: ", UI.Layout, Check)
    local idleBad, idleSeen = IdleDisabled(fx.win, UI)
    Check(idleBad, "idle and disabled rendering")
    ok(idleSeen.icon >= #fx.win.rows - 1, run.name .. ": the walk reached the row pins: " .. idleSeen.icon)
    eq(idleSeen.face, 2, run.name .. ": the mark control and the eye toggle carry a face")
    fx.AllHidden()
    ok(fx.win.empty.shown, run.name .. ": the empty state shows")
    Walk(fx, BOOK_LISTS, run, "empty state: ", UI.Layout, Check)
    fx.env.Fire(fx.win.header.hide, "OnClick")
    ok(fx.win.list.shown ~= false and #fx.win.headers > 0, run.name .. ": every book handed in and shown")
    Walk(fx, BOOK_LISTS, run, "all handed in: ", UI.Layout, Check)
    fx.Done()
end

setfenv(assert(loadfile(".tools/tests/repfinder_track_guards.lua")), getfenv(1))().Design({ Build = Build, W = W, Walk = Walk, Report = Report, Controls = Controls, lists = RF_LISTS })
setfenv(assert(loadfile(".tools/tests/hub_pages_guards.lua")), getfenv(1))().Design({ W = W, Walk = Walk, Report = Report, Controls = Controls })

Report(CONTROLS.Unused(), "stale control allowlist entries")
Report(HIGHLIGHTS.Unused(), "stale highlight allowlist entries")
Report(ALPHA_ALLOW.Unused(), "stale alpha allowlist entries")
Report(BLANK_ALLOW.Unused(), "stale blank-texture allowlist entries")
Report(MEANING.Unused(), "stale icon meaning allowlist entries")
for _, list in pairs(BOOK_LISTS) do Report(list.Unused(), "stale book window allowlist entries") end
