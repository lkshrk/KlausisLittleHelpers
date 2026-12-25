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
    defaults = BN.DEFAULTS,
    options = BN.Options,
    hub = { section = BN.HubSection },
    enable = Enable,
    disable = Disable,
    onReset = function()
        BN.FollowChanged()
        BN.Window.Restore()
        BN.Changed()
    end,
})
