local K = KLHSim

local SCALE = 2
local NOTE = table.concat({
    "{skull} Tanks: turn him to the wall, swap at 3 stacks",
    "{star} @group1 @group2 left side",
    "{circle} @group3 @group4 right side",
    "{cross} Adds first, then back to the boss",
    "",
    "Healers: save cooldowns for the last 20%",
}, "\n")

local function WriteNote()
    K.EnableBossNotes(true)
    KLH.BossNotes.SetNote(KLH.BossNotes.Raids()[1].bosses[1].id, NOTE)
end

local function LoadQuests()
    K.Open("reputation")
    K.Pump(30)
end

local before, after = {}, {}

before.reputation, before.faction, before.route = LoadQuests, LoadQuests, LoadQuests
before.bossnotes, before["bossnotes-window"] = WriteNote, WriteNote

function after.faction()
    KLH.RepFinder.OpenFaction(2779)
    KLH.RepFinder.Render()
    K.Pump(5)
end

function after.route()
    K.Pump(10)
    for _, faction in ipairs({ 47 }) do
        KLH.RepFinder.AddFactionToRoute(faction)
        K.Pump(20)
    end
end

--- One page with sample content, enlarged, in the top left corner with nothing else on the screen.
function K.Scene(page)
    if before[page] then before[page]() end
    K.Open(page == "faction" and "reputation" or page)
    if after[page] then after[page]() end
    K.Pump(1)
    local shown = page == "bossnotes-window" and KLHBossNotesWindow or KLHHubWindow
    for _, child in ipairs({ UIParent:GetChildren() }) do
        if child ~= shown then child:SetAlpha(0) end
    end
    shown:SetScale(SCALE)
    shown:ClearAllPoints()
    shown:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    K.Pump(0.5)
    io.write(("KLHSIZE %d %d\n"):format(math.ceil(shown:GetWidth() * SCALE), math.ceil(shown:GetHeight() * SCALE)))
end
