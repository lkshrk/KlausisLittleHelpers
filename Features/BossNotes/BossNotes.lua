local _, ns = ...

local BN = ns.BossNotes

local commandRegistered

local function Command(rest)
    if not ns.IsRunning("BossNotes") then return ns.PrintOff("BossNotes") end
    local verb = ns.Trim(rest):lower()
    if verb == "" then
        ns.Hub.Open("bossnotes")
    elseif verb == "show" then
        BN.ShowWindow()
    else
        ns.Print("Usage: /klh notes [show]")
    end
end

local function Enable()
    if not BN.CanRun() then return end
    if not commandRegistered then
        commandRegistered = true
        ns.RegisterSlashCommand("notes", Command)
    end
    BN.StartRefs()
    BN.Start()
end

local function Disable()
    BN.Stop()
    BN.StopRefs()
end

ns.RegisterFeature({
    key = "BossNotes",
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
    defaults = BN.DEFAULTS,
    options = BN.Options,
    commands = { "notes" },
    hub = { section = BN.HubSection },
    enable = Enable,
    disable = Disable,
    onReset = function()
        BN.FollowChanged()
        BN.Window.Restore()
        BN.Changed()
    end,
})
