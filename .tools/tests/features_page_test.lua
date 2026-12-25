local Build = setfenv(assert(loadfile(".tools/tests/features_page_fixture.lua")), getfenv(1))()

local function Titles(panel)
    local out = {}
    for i, row in ipairs(panel.rows) do
        out[i] = row.title:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "=" .. (row.value:GetText() or "")
    end
    return table.concat(out, ",")
end

local function Click(fx, panel, i)
    local row = fx.page.byName[panel].rows[i]
    row.scripts.OnClick(row, "LeftButton")
    fx.env.RunTimers()
end

local fx = Build({ state = "typical" })
local F = fx.ns.HubFeatures
eq(Titles(fx.page.byName.needs), "Boss Notes=Turn on,Conjured Trade=Set key,TradeSkillMaster Craft Demand=")
eq(Titles(fx.page.byName.ready), "Turn-in Route=Open,Farm Tracker=Open,Library Books=Open,Layer Change Prompt=Settings,"
    .. "Soulstone Reminder=Settings,RestedXP Quest Sync=Settings,Mail Keep=Settings")
eq(fx.page.byName.needs.rows[3].detail:GetText(), "Needs TradeSkillMaster")
eq(F.Count(), nil, "nothing is new after a fresh install")
Click(fx, "needs", 3)
eq(#fx.acts, 0, "a row that misses an addon does nothing")
Click(fx, "needs", 2)
eq(fx.acts[1], "setup Trade")
Click(fx, "needs", 1)
eq(fx.acts[2], "apply Boss"); eq(fx.ns.GetSettings("Boss").enabled, true)
eq(Titles(fx.page.byName.needs), "Conjured Trade=Set key,TradeSkillMaster Craft Demand=", "a feature turned on moves to Ready")
Click(fx, "ready", 1)
eq(fx.acts[3], "open Route")
local before = #fx.hubFx.calls.featureOptions
Click(fx, "ready", 4)
eq(fx.hubFx.calls.featureOptions[before + 1], "Layer")
fx.class = "ROGUE"
fx.ns.Hub.Refresh(); fx.env.RunTimers()
eq(Titles(fx.page.byName.needs), "TradeSkillMaster Craft Demand=", "a feature for other classes is left out")
eq(fx.page.byName.needs.title:GetText(), "Needs another addon")
Click(fx, "ready", 2)
eq(fx.ns.Hub.Current(), "helpers")
fx.Done()

fx = Build({ state = "done" })
eq(fx.page.byName.needs, nil, "no Needs you panel when everything is set up")
fx.Done()

fx = Build({ state = "typical", isNew = "Boss" })
F = fx.ns.HubFeatures
ok(Titles(fx.page.byName.needs):find("^Boss Notes.-New="), "a new feature is marked")
eq(F.Count(), "New")
fx.ns.Hub.Toggle()
eq(F.Count(), nil, "the mark goes once the page was looked at")
fx.db.global.features = nil
fx.db.global.hubIntroShown = true
fx.ns.featureOrder[#fx.ns.featureOrder + 1] = "BossNotes"
fx.ns.features.BossNotes = { key = "BossNotes", title = "Boss Notes", intro = { text = "x" } }
eq(F.Store().seen.Route, true); eq(F.Store().seen.BossNotes, nil, "after the update only the added feature is new")
fx.Done()

fx = Build({ state = "full" })
F = fx.ns.HubFeatures
F.OnEvent("PLAYER_ENTERING_WORLD")
eq(#fx.printed, 0, "no hint outside an instance")
fx.instance = "raid"
F.OnEvent("PLAYER_ENTERING_WORLD")
eq(#fx.printed, 1, "one hint at a time"); eq(fx.printed[1], "Boss hint: /klh features")
F.OnEvent("PLAYER_ENTERING_WORLD")
eq(fx.printed[2], "Stone hint: /klh features")
F.OnEvent("PLAYER_ENTERING_WORLD")
eq(#fx.printed, 2, "each hint shows once")
fx.class = "ROGUE"
F.OnEvent("TRADE_SHOW")
eq(#fx.printed, 2, "no trade hint for a class that cannot conjure")
fx.class = nil
F.OnEvent("TRADE_SHOW")
eq(fx.printed[3], "Trade hint: /klh features")
fx.Done()

fx = Build({ state = "done" })
fx.instance = "raid"
fx.ns.HubFeatures.OnEvent("PLAYER_ENTERING_WORLD")
eq(#fx.printed, 0, "no hint for a feature that is set up")
local hints = 0
for key, spec in pairs(fx.ns.features) do
    if spec.intro and spec.intro.hint and fx.ns.HubFeatures.State(spec).group == "ready" then
        hints = hints + 1
        eq(fx.ns.HubFeatures.Store().hinted[key], true, key .. ": none later either, when it is switched off again")
    end
end
ok(hints > 0, "features with hints are ready here")
fx.Done()

local PLAIN = { Guidance = true, Prices = true, MinimapButton = true }
local found, p = 0, assert(io.popen("ls Features/*/*.lua Features/Modules.lua"))
local modules = assert(loadfile(".tools/tests/toc.lua"))().modules
for _, m in ipairs(modules) do PLAIN[m.folder:match("[^/]+$")] = true end
for path in p:lines() do
    local f = assert(io.open(path)); local s = f:read("*a"); f:close()
    for spec in (s .. "\n"):gmatch("\nns%.RegisterFeature%((%b{})%)") do
        found = found + 1
        local text = spec:match('intro = {%s*text = "(.-)"')
        ok((text ~= nil) ~= (PLAIN[path:match("Features/(.-)/")] == true), path .. ": every feature but the shared choices has an intro")
        ok(not text or #text <= 46, path .. ": the intro fits a row: " .. tostring(text))
    end
end
p:close()
ok(found >= 21, "registrations found: " .. found)
