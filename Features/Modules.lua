local _, ns = ...

-- The page itself comes with the feature's folder; only a running feature loads that, never opening a page.
local function Section(section, needs)
    function section.build(host, width, height)
        assert(needs, section.title .. " is not loaded")
        local UI = ns.UI
        local page = _G.CreateFrame("Frame", nil, host)
        page:SetAllPoints(host)
        page:SetSize(width, height)
        page.band = UI.TitleBand(page)
        page.band:SetTitle(section.title)
        page.band:SetSummary(needs.summary)
        page.panel = UI.Panel(page, { slot = { 0, UI.Grid.COLS, 0, UI.Grid.TRACKS } })
        page.panel.gridName = "needs"
        page.panels = { page.panel }
        page.panel:Stack({})
        page.panel:SetEmpty(needs)
        return page
    end
    function section.show() end
    return section
end

local BINDING = "CLICK KLHConjuredTradeButton:LeftButton"

local function OpenBindings()
    ns.UI.Defer("KLH_OpenBindings", function()
        _G.Settings.OpenToCategory(_G.Settings.KEYBINDINGS_CATEGORY_ID, _G.BINDING_HEADER_KLH)
    end)
end

ns.RegisterFeature({
    key = "BossNotes",
    module = "BossNotes",
    commands = { "notes" },
    title = "Boss Notes",
    intro = {
        text = "Your note for the next raid boss.",
        hint = {
            event = "PLAYER_ENTERING_WORLD",
            text = "Boss Notes can show your notes for each boss in here. Turn it on:",
            when = function() return ns.HubFeatures.InGroupInstance({ raid = true }) end,
        },
    },
    description = "Shows your own note for the next raid boss.",
    help = "Shows your own note for the next raid boss in a small window. Write notes with /klh notes; its window icon shows a preview, so you can place the window and see these settings at work.",
    pageOrder = 9,
    live = true,
    hub = { section = Section({ id = "bossnotes", group = "tools", order = 20, title = "Boss Notes", icon = "hubBossNotes" }) },
})

ns.RegisterFeature({
    key = "SoulstoneReminder",
    module = "Soulstone",
    title = "Soulstone Reminder",
    intro = {
        text = "Warns when no healer has a soulstone.", icon = "hubSoulstone",
        hint = {
            event = "PLAYER_ENTERING_WORLD", text = "Soulstone Reminder can remind you of Soulstones in here. Turn it on:",
            when = function() return ns.HubFeatures.InGroupInstance({ party = ns.IS_FOREVER, raid = true }) end,
        },
    },
    page = "qol", pageOrder = 1,
    description = ns.IS_FOREVER and "Reminds the group when a soulstone is ready and no healer has one." or "Reminds the raid when no healer has a soulstone.",
    help = (ns.IS_FOREVER and "Warns in dungeons and raids when a warlock's soulstone is ready and no healer has one. Never suggests a priest: Spirit of Redemption is bugged with soulstones."
        or "Warns in raids when no healer has a soulstone, your protection against a wipe.") .. " /klh soulstone explains why it shows or not right now.",
    commands = { "soulstone" },
    live = true,
})

ns.RegisterFeature({
    key = "QuestieRXPSync",
    module = "QuestSync",
    title = "RestedXP Quest Sync",
    intro = { text = "Tracks only the quests of your guide.", icon = "hubGuide" },
    page = "qol", pageOrder = 6,
    description = "Your quest tracker " .. (ns.IS_FOREVER and "(Questie's, or the game's own, also when restyled) " or "")
        .. "shows the quests of your current RestedXP guide and untracks every other quest, on a guide switch, on each accepted quest and when the guide window opens. Changes nothing while the guide window is closed.",
    help = "Tracks the quests of your current RestedXP guide and untracks the rest, in " .. (ns.IS_FOREVER and "Questie's tracker or the game's own" or "the game's quest tracker")
        .. " (up to 25 quests). Turning it on or off needs a reload.",
    requires = { "RXPGuides" },
    optional = ns.IS_FOREVER and { "Questie" } or nil,
})

ns.RegisterFeature({
    key = "TustUIXPBar",
    module = "TustUIXPBar",
    title = "TustUI Enhanced XP Bar",
    intro = { text = "XP this session and per hour on the bar.", icon = "hubXP" },
    page = "qol", pageOrder = 5,
    requires = { "Tust_EUI", "EllesmereUI" },
    alwaysOn = true,
    description = "Adds session XP and an all-time XP/hour to TustUI's Enhanced XP Bar.",
    help = "Adds session XP and an all-time XP per hour to TustUI's Enhanced XP Bar; turn that bar on in TustUI.",
})

ns.RegisterFeature({
    key = "CraftDemand",
    module = "CraftDemand",
    title = "TradeSkillMaster Craft Demand",
    intro = { text = "Which recipes earn the most gold." },
    pageTitle = "Crafting", pageOrder = 6,
    icon = "hubCrafting",
    description = "Ranks every profession recipe by expected gold a day, judged by custom sources you keep in TradeSkillMaster, on a Crafting page and on item tooltips.",
    help = "Create the six TradeSkillMaster custom sources listed by /klh demand setup, then open Crafting in the KLH window or hover an item a profession makes. TradeSkillMaster holds every gate and formula; KLH shows whether a recipe passes, the gold a day and the gate it fails.",
    requires = { "TradeSkillMaster" },
    alwaysOn = true,
    commands = { "demand" },
    hub = {
        section = Section(
            { id = "crafting", group = "tools", order = 10, title = "Crafting", icon = "hubCrafting", listMissing = true },
            { summary = "Needs TradeSkillMaster", heading = "Crafting needs TradeSkillMaster.",
                text = "This page ranks every profession recipe by the gold it should earn a day. It reads TradeSkillMaster's regional sales data. "
                    .. "After you install TradeSkillMaster, create the six custom sources that /klh demand setup lists." }),
    },
})

ns.RegisterFeature({
    key = "ConjuredTrade",
    module = "ConjuredTrade",
    title = "Conjured Trade",
    intro = {
        text = "One key to trade water, food or healthstones.",
        icon = "hubTrade",
        setup = function()
            if _G.GetBindingKey(BINDING) then return nil end
            return "Set key", OpenBindings
        end,
        hint = { event = "TRADE_SHOW", text = "Conjured Trade can fill this trade with one key. Set the key:" },
    },
    page = "qol", pageOrder = 2,
    description = "One key to conjure, trade and accept healthstones or mage water and food.",
    help = "Bind \"Trade Conjured Items\" in the game's Key Bindings (or /click KLHConjuredTradeButton). Each press does the next step: conjure, open a trade with your mouseover or target (or click a player), fill it, accept.",
    alwaysOn = true,
    available = function()
        local class = ns.Plain.Text((select(2, _G.UnitClass("player"))))
        return class == "MAGE" or class == "WARLOCK"
    end,
})
