local _, ns = ...

local KEY = "RepFinder"

local R = ns.RepFinder or {}
ns.RepFinder = R

function R.Render()
    local win = R.window
    if not win then return end
    R.ForgetVendorLocations()
    win.stale = false
    R.outdated = false
    local good, model = pcall(R.BuildModel)
    if not good then
        R.view.faction = nil
        win:Render({ notice = ("Rep Finder: couldn't read Questie (%s)."):format(R.ShortError(model)) })
        local handler = _G.geterrorhandler
        if handler then handler()(model) end
    else
        R.Reconcile(model)
        win:Render(model)
    end
    if ns.Hub then ns.Hub.Refresh() end
end

function R.Redraw()
    local win = R.window
    if not win then return end
    if not win.model then return R.Render() end
    R.Reconcile(win.model)
    win:Render(win.model)
end

local waiting

function R.ShowPage(target)
    local win = R.window
    local current = win and win.open and not win.stale and win.model and win.model.loading == false
    if not (win and win.open) then R.SelectionOpened() end
    if win then win.open = true end
    if not current then R.Retime() end
    if R.connected and not R.index and not waiting then
        waiting = true
        R.StartIndex(function()
            waiting = false
            if R.window:IsShown() then R.Render() end
        end)
        if not R.building then waiting = false end
    end
    if type(target) == "table" and target.faction then R.OpenFaction(target.faction) end
    if current then R.Redraw() else R.Render() end
end

function R.Toggle()
    if ns.Hub then ns.Hub.Toggle("reputation") end
end

local STARRED_LINES = 3

local function HubToday()
    local model = R.CurrentModel()
    local available = model and model.available
    if type(available) ~= "number" or available <= 0 then return end
    local lines = { { text = ns.UI.Plural(available, "1 reputation quest to pick up", "%d reputation quests to pick up"), section = "reputation" } }
    local starred = 0
    for _, id in ipairs(R.Favourites()) do
        local fm = model.byId and model.byId[id]
        if fm and type(fm.available) == "number" and fm.available > 0 then
            lines[#lines + 1] = { text = fm.faction.name .. ": " .. fm.available .. " to pick up", section = "reputation", target = { faction = id } }
            starred = starred + 1
            if starred == STARRED_LINES then break end
        end
    end
    return lines
end

local function HubState()
    local model = R.CurrentModel()
    local available = model and model.available
    if type(available) == "number" and available > 0 then return available .. " to pick up" end
end

ns.RegisterFeature({
    key = KEY,
    title = "Rep Finder",
    tab = "helpers",
    description = "Lists the reputation quests you can still do for the WoW Forever, Classic, battleground and Merchant's Favor factions, with what each one needs, marks their NPCs on the map and shows each faction's rewards.",
    help = "Open with /klh rep, a key binding or the Reputation page of Klausi's Little Helpers (/klh). Click a faction to see its quests, and a quest to see what it needs. The map pin marks its NPC; the pin above the list marks the NPCs of every quest you can pick up.",
    launcher = { text = "Rep Finder", onClick = function() R.Toggle() end },
    optional = { "Questie", "TomTom", "BtWQuests" },
    optionalReason = { Questie = "the quest lists", TomTom = "waypoints", BtWQuests = "quest chain names" },
    alwaysOn = true,
    hub = { section = R.HubSection, today = HubToday, helper = { state = HubState } },
    defaults = { hideFinished = false, collapsed = { repeatable = true, later = true } },
    commands = { "rep" },
    enable = function()
        R.SessionStart()
        ns.RegisterSlashCommand("rep", function() R.Toggle() end)
        local notice = R.Connect(_G.QuestieLoader)
        R.notice = notice
        R.connected = not notice
        R.WatchEvents()
        R.WatchChainNames()
        R.RegisterRoutes()
    end,
    onReset = function()
        R.SessionStart()
        if R.window and R.window:IsShown() then R.Render() end
    end,
})
