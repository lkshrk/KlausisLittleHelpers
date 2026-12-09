local _, ns = ...

local KEY = "RepFinder"

local R = ns.RepFinder or {}
ns.RepFinder = R

function R.Render()
    local win = R.window
    if not win then return end
    R.ForgetVendorLocations()
    local good, model = pcall(R.BuildModel)
    if not good then
        R.view.faction = nil
        win:Render({ notice = ("Rep Finder: couldn't read Questie (%s)."):format(R.ShortError(model)) })
        local handler = _G.geterrorhandler
        if handler then handler()(model) end
        return
    end
    R.Reconcile(model)
    win:Render(model)
end

function R.Redraw()
    local win = R.window
    if not win then return end
    if not win.model then return R.Render() end
    R.Reconcile(win.model)
    win:Render(win.model)
end

local waiting

local function Open()
    R.window = R.window or R.UI.CreateWindow()
    R.SelectionOpened()
    R.Retime()
    if R.connected and not R.index and not waiting then
        waiting = true
        R.StartIndex(function()
            waiting = false
            if R.window:IsShown() then R.Render() end
        end)
        if not R.building then waiting = false end
    end
    R.window:Show()
    R.Render()
end

function R.Toggle()
    if R.window and R.window:IsShown() then R.window:Hide() else Open() end
end

ns.RegisterFeature({
    key = KEY,
    title = "Rep Finder",
    tab = "helpers",
    description = "Lists the reputation quests you can still do for the WoW Forever, Classic, battleground and Merchant's Favor factions, with what each one needs, marks their NPCs on the map and shows each faction's rewards.",
    help = "Open with /klh rep, a key binding or the helpers menu. Click a faction to see its quests, and a quest to see what it needs. The map pin marks its NPC; the pin above the list marks the NPCs of every quest you can pick up.",
    launcher = { text = "Rep Finder", onClick = function() R.Toggle() end },
    optional = { "Questie", "TomTom", "BtWQuests" },
    optionalReason = { Questie = "the quest lists", TomTom = "waypoints", BtWQuests = "quest chain names" },
    alwaysOn = true,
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
    end,
    onReset = function()
        local win = R.window
        R.SessionStart()
        if win then
            win:RestorePosition()
            R.Render()
        end
    end,
})
