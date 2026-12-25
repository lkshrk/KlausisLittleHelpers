-- Runs in the calling test's environment (setfenv): addon, ns and the frame stubs are that file's.
local STATES = {
    typical = { off = { Boss = true }, setup = { Trade = true }, loaded = {} },
    full = { off = { Boss = true, Stone = true, Guide = true }, setup = { Trade = true, Mail = true }, loaded = {} },
    done = { off = {}, setup = {}, loaded = { TradeSkillMaster = true } },
    missing = { off = {}, setup = {}, loaded = {} },
}

return function(opts)
    opts = opts or {}
    local fx = { acts = {}, printed = {}, instance = "none" }
    local Window = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
    local wfx = Window({ atlases = opts.atlases, skinned = opts.skinned, realWidths = opts.realWidths })
    local env = wfx.env
    if not ns.UI.IsMenuOpen then addon("Core/UI/Menu.lua") end
    fx.db = { global = { hubIntroShown = opts.existing }, char = {}, profile = { features = {} } }
    ns.GetDB = function() return fx.db end
    ns.Print = function(msg) fx.printed[#fx.printed + 1] = msg end
    _G.IsInInstance = function() return fx.instance ~= "none", fx.instance end

    local base = STATES[opts.state or "typical"]
    local state = { off = {}, setup = base.setup, loaded = base.loaded }
    for key in pairs(base.off) do state.off[key] = true end
    local function Act(name) return function() fx.acts[#fx.acts + 1] = name end end
    local function Spec(key, title, intro, extra)
        local spec = { key = key, title = title, intro = intro }
        for k, v in pairs(extra or {}) do spec[k] = v end
        return spec
    end
    local function Setup(key, label)
        return function() if state.setup[key] then return label, Act("setup " .. key) end end
    end
    local specs = {
        Spec("Plain", "General choice"),
        Spec("Route", "Turn-in Route", { text = "The fastest route to hand in your quests.", open = Act("open Route") }, { icon = "hubRoute" }),
        Spec("Farm", "Farm Tracker", { text = "Counts what you fish and farm.", open = "helpers" }, { icon = "hubFarming" }),
        Spec("Books", "Library Books", { text = "Where the 40 library books are.", open = Act("open Books") }, { icon = "hubBooks" }),
        Spec("Layer", "Layer Change Prompt", { text = "Keeps the layer change prompt in sight.", icon = "hubLayers" }),
        Spec("Craft", "TradeSkillMaster Craft Demand", { text = "Which recipes earn the most gold.", open = Act("open Craft") },
            { icon = "hubCrafting", requires = { "TradeSkillMaster" } }),
        Spec("Boss", "Boss Notes", { text = "Your note for the next raid boss.", open = Act("open Boss"), hint = {
            event = "PLAYER_ENTERING_WORLD", text = "Boss hint:",
            when = function() return ns.HubFeatures.InGroupInstance({ raid = true }) end } },
            { icon = "hubBossNotes", disable = function() end }),
        Spec("Stone", "Soulstone Reminder", { text = "Reminds you to use your Soulstone.", icon = "hubSoulstone", hint = {
            event = "PLAYER_ENTERING_WORLD", text = "Stone hint:",
            when = function() return ns.HubFeatures.InGroupInstance({ party = true, raid = true }) end } }, { disable = function() end }),
        Spec("Guide", "RestedXP Quest Sync", { text = "Tracks only the quests of your guide.", icon = "hubGuide" }),
        Spec("Trade", "Conjured Trade", { text = "One key to trade water, food or healthstones.", icon = "hubTrade",
            setup = Setup("Trade", "Set key"), hint = { event = "TRADE_SHOW", text = "Trade hint:" } },
            { available = function() return fx.class ~= "ROGUE" end }),
        Spec("Mail", "Mail Keep", { text = "Keeps chosen mail in your inbox.", icon = "hubMail", setup = Setup("Mail", "Set up") }),
    }
    ns.features, ns.featureOrder = {}, {}
    for i, spec in ipairs(specs) do ns.features[spec.key], ns.featureOrder[i] = spec, spec.key end
    ns.ApplyFeature = function(key) state.off[key] = nil; fx.acts[#fx.acts + 1] = "apply " .. key; ns.Hub.Refresh() end
    ns.IsRunning = function(key) return not state.off[key] end
    ns.AddonLoaded = function(name) return state.loaded[name] == true end

    addon("Core/Hub/Features.lua")
    addon("Core/Hub/FeatureHints.lua")
    ns.HubFeatures.Store()
    if opts.isNew then ns.HubFeatures.Store().seen[opts.isNew] = nil end
    local build = ns.HubFeatures.SECTION.build
    ns.HubFeatures.SECTION.build = function(...)
        fx.page = build(...)
        return fx.page
    end
    assert(ns.Hub.Open("features"), "features_page_fixture: the page did not open: " .. table.concat(wfx.errors, "; "))
    env.RunTimers()
    fx.hub, fx.ns, fx.env, fx.errors, fx.hubFx, fx.Done = wfx.hub, ns, env, wfx.errors, wfx.hubFx, wfx.Done
    return fx
end
