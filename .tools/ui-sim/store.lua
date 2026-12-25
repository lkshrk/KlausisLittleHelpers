local K = KLHSim

local SCALE = 2
local FACTION, BOOK = 576, 81955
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
    local BN = KLH.BossNotes
    local boss = BN.Raids()[1].bosses[1].id
    K.Later(function() BN.SetNote(boss, "") end)
    K.Later(BN.StopPreview)
    K.Stub(KLH.GetSettings("BossNotes"), "windowPoint", nil)
    BN.SetNote(boss, NOTE)
end

local function LoadQuests()
    K.Open("reputation")
    local R = KLH.RepFinder
    K.Until(function() return not R.outdated and R.RealModel(R.CachedModel()) end, 60, "the quest list")
end

local S = K.Samples
local before, after = {}, {}

function before.reputation() S.Character() LoadQuests() end
before.faction, before.rewards, before.route, before.books = before.reputation, before.reputation, before.reputation, S.Character
function before.crafting() S.Character() S.Recipes() end
function before.icons() S.Character() S.Icons() end
before.features = S.Character
function before.bossnotes() S.Character() WriteNote() end
before["bossnotes-window"] = before.bossnotes
function before.helpers() before.reputation() S.Sessions() end
function before.writs()
    local real = _G.date
    K.Stub(_G, "date", function(format, ...) return format == "%Y-%m-%d %H:%M" and "2026-12-25 18:00" or real(format, ...) end)
    S.Character()
    S.Plan()
end

function after.faction()
    KLH.RepFinder.OpenFaction(FACTION)
    KLH.RepFinder.Render()
    K.Pump(5)
end

local function Planned()
    return KLH.RoutePlanner.LegCount() > 0 and not KLH.RouteSources.Planning()
end

function after.route()
    K.Later(function() KLH.RoutePlanner.Abort() end)
    KLH.RepFinder.AddFactionToRoute(FACTION)
    K.Until(Planned, 60, "the route")
    KLH.RepFinder.AddFactionToRoute(2747)
    K.Pump(2)
    K.Until(Planned, 60, "the longer route")
end

function after.crafting()
    K.Until(function() return KLH.CraftDemand.View.Model().state == "ready" end, 60, "the recipe scan")
end

function after.books()
    KLH.Books.ShowPage({ quest = BOOK })
    K.Pump(1)
end

function after.icons()
    local function Found()
        local found, all = K.Texts(KLHHubWindow):match("([%d,]+) of ([%d,]+) icons")
        return found and found ~= all
    end
    K.Until(function() return K.Texts(KLHHubWindow):find(",%d+ icons") end, 30, "the icon list")
    for _, frame in ipairs(K.Walk(KLHHubWindow)) do
        if frame:GetObjectType() == "EditBox" and frame:IsVisible() then
            frame:SetText("green potion")
        end
    end
    K.Until(Found, 60, "the search")
end

function after.helpers()
    local watcher = KLH.UI.Watcher.Frame()
    local parent = watcher:GetParent()
    K.Later(function() watcher:SetParent(parent) end)
    watcher:SetParent(KLHHubWindow)
    watcher:SetFrameStrata("HIGH")
    watcher:ClearAllPoints()
    watcher:SetPoint("CENTER", KLHHubWindow, "CENTER", 80, -75)
end

local function FactionPage(frame)
    if rawget(frame, "rewardsButton") then return frame end
    for _, child in ipairs({ frame:GetChildren() }) do
        local page = FactionPage(child)
        if page then return page end
    end
end

function after.rewards()
    after.faction()
    local page = FactionPage(KLHHubWindow)
    K.Later(function() page.questsButton:Click() end)
    page.rewardsButton:Click()
    K.Pump(5)
end

local windows = { ["bossnotes-window"] = "KLHBossNotesWindow", writs = "KLHWritCratePlannerWindow" }

K.SCENES = {
    "features", "route", "reputation", "faction", "books", "crafting", "helpers", "writs", "icons", "bossnotes", "bossnotes-window", "rewards",
}

--- Opens one page with its sample content; returns the window that shows it.
function K.Prepare(page)
    if before[page] then before[page]() end
    if page ~= "writs" then K.Open((page == "faction" or page == "rewards") and "reputation" or page) end
    if after[page] then after[page]() end
    K.Pump(1)
    return _G[windows[page] or "KLHHubWindow"]
end

--- The prepared page, enlarged, in the top left corner with nothing else on the screen.
function K.Scene(page)
    if type(_G.EllesmereUIDB) == "table" then _G.EllesmereUIDB.setupWizardDone = true end
    local shown = K.Prepare(page)
    K.Alone(shown)
    K.Dump(shown)
    shown:SetScale(SCALE)
    shown:ClearAllPoints()
    shown:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    K.Pump(0.5)
    K.Alone(shown)
    K.Pump(0.2)
    if type(_G.EllesmereUI) == "table" and not KLH.UI.Themed() then io.write("KLHERROR EllesmereUI is loaded, but its theme never reached KLH\n") end
    for line in K.Errors():gmatch("[^\n]+") do io.write("KLHERROR " .. line .. "\n") end
    for _, name in ipairs(K.Foreign(shown)) do io.write("KLHFOREIGN " .. name .. "\n") end
    io.write(("KLHSIZE %d %d\n"):format(math.ceil(shown:GetWidth() * SCALE), math.ceil(shown:GetHeight() * SCALE)))
end
