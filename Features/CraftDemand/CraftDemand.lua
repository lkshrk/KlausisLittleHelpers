local _, ns = ...

local D = ns.CraftDemand
local L = D.Logic

local TITLE = "TradeSkillMaster Craft Demand"
local USAGE = "/klh demand | high | regular | premium | summary | setup"
local SETUP_DOC = "Their strings are in docs/4. Deep Dive/Craft Demand.md, section TSM setup."
local PROFILE_VALUES, PROFILE_ORDER = {}, {}
for _, entry in ipairs(L.SORTS) do
    PROFILE_VALUES[entry.key] = entry.label
    PROFILE_ORDER[#PROFILE_ORDER + 1] = entry.key
end

local function Changed()
    if D.Tsm.Available() and ns.Hub.Current() == D.Page.HubSection.id and ns.Hub.IsShown() then D.Scan.Start(D.Sort()) end
    ns.Hub.Refresh()
    D.Page.Update()
end

local function Summary()
    if not D.Tsm.Available() then
        ns.Print("Craft Demand needs TradeSkillMaster.")
        return
    end
    local waiting = false
    for _, sort in ipairs(L.PROFILE_ORDER) do
        local info = D.Scan.Start(sort, function(done)
            for _, line in ipairs(L.SummaryLines(done)) do ns.Print(line) end
        end)
        waiting = waiting or not (info and info.complete)
    end
    if waiting then ns.Print("Craft Demand: evaluating recipes, the summary follows.") end
end

local function Setup()
    local missing = 0
    ns.Print("Craft Demand reads these TradeSkillMaster custom sources (TSM: Settings, Custom Sources):")
    for _, source in ipairs(D.Tsm.Setup()) do
        if not source.valid then missing = missing + 1 end
        ns.Print(("  %s: %s"):format(source.name, source.valid and "valid" or "missing or not valid"))
    end
    ns.Print(missing == 0 and "All six are valid." or SETUP_DOC)
end

local function Report()
    ns.Print(("Craft Demand [%s] %s"):format(L.Profile(D.Sort()).label, USAGE))
end

local function Command(rest)
    local word = (rest or ""):lower():match("^%s*(%S*)")
    if word == "" then return ns.Hub.Toggle(D.Page.HubSection.id) end
    if word == "summary" then return Summary() end
    if word == "setup" then return Setup() end
    if L.IsSort(word) then
        D.SetSort(word)
        Changed()
    end
    Report()
end

local function Enable()
    ns.RegisterSlashCommand("demand", Command)
    D.running = true
    D.Scan.OnChange(D.Page, D.Page.OnScan)
    D.Tooltip.Watch()
end

local function Setting(field)
    return ns.GetSettings(D.KEY)[field]
end

local function Change(field, charField, value)
    ns.GetSettings(D.KEY)[field] = value
    D.Forget(charField)
    Changed()
end

ns.RegisterFeature({
    key = D.KEY,
    title = TITLE,
    intro = { text = "Which recipes earn the most gold." },
    pageTitle = "Crafting", pageOrder = 6,
    icon = "hubCrafting",
    description = "Ranks every profession recipe by expected gold a day, judged by custom sources you keep in TradeSkillMaster, on a Crafting page and on item tooltips.",
    help = "Create the six TradeSkillMaster custom sources listed by /klh demand setup, then open Crafting in the KLH window or hover an item a profession makes. TradeSkillMaster holds every gate and formula; KLH shows whether a recipe passes, the gold a day and the gate it fails.",
    requires = { "TradeSkillMaster" },
    alwaysOn = true,
    commands = { "demand" },
    defaults = D.DEFAULTS,
    enable = Enable,
    onReset = Changed,
    hub = {
        section = D.Page.HubSection,
        helper = { state = function() return D.View.State() end },
    },
    options = function()
        return {
            profile = { type = "select", order = 1, name = "Profile",
                desc = "The profile a character starts with. Picking another one on the Crafting page is kept for that character; changing this replaces that pick for this character.",
                values = PROFILE_VALUES, sorting = PROFILE_ORDER,
                get = function() return Setting("profile") end,
                set = function(_, value) Change("profile", "sort", value) end },
            tooltips = { type = "toggle", order = 2, name = "Show on item tooltips",
                desc = "Adds the KLH Demand lines to the tooltip of every item a profession recipe makes.",
                get = function() return Setting("tooltips") end,
                set = function(_, value) ns.GetSettings(D.KEY).tooltips = value == true end },
        }
    end,
})
