local _, ns = ...
local UI = ns.UI
local RP = ns.RoutePlanner
local TS = ns.TurnInRouteSources

local KEY = "TurnInRoute"
local ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
local TOOLTIP = "Turn-in Route: click to add every ready quest and writ, right-click to add one source or stop the route."
local PLAN_ALL = { quests = true, writs = true }

local T = {}
ns.TurnInRoute = T

local mapButton, ready, unavailableMessage

function T.ReadyWrits(writs, bagCount, onQuest)
    local stops, unknown = {}, 0
    for _, writ in ipairs(writs) do
        local present = bagCount(writ.writID) >= 1 or (onQuest and onQuest(writ.questID))
        if present and bagCount(writ.itemID) >= (writ.qty or 1) then
            if writ.mapID then
                stops[#stops + 1] = {
                    name = writ.npc or "?", mapID = writ.mapID, x = writ.x / 100, y = writ.y / 100,
                    quests = { "Writ: " .. writ.name }, questIds = { writ.questID },
                }
            else
                unknown = unknown + 1
            end
        end
    end
    return stops, unknown
end

function T.WritQuestIds(writs)
    local ids = {}
    for _, writ in ipairs(writs) do ids[writ.questID] = true end
    return ids
end

local QUESTIE_API = {
    { "QuestieDB", "IsComplete" }, { "QuestieDB", "GetQuest" }, { "DistanceUtils", "GetNearestFinisherOrStarter" },
    { "ZoneDB", "GetUiMapIdByAreaId" }, { "HBD", "GetPlayerWorldPosition" }, { "HBD", "GetZoneCoordinatesFromWorld" },
    { "HBD", "GetWorldCoordinatesFromZone" }, { "HBD", "GetAllMapIDs" },
}

function T.MissingQuestieApi(modules)
    for _, api in ipairs(QUESTIE_API) do
        local module = modules[api[1]]
        if type(module) ~= "table" or type(module[api[2]]) ~= "function" then return api[1] .. "." .. api[2] end
    end
end

function T.MenuItems(sources, active)
    local items = { { text = "Plan all", onClick = function() T.Plan(nil) end } }
    for _, source in ipairs(sources) do
        items[#items + 1] = { text = source.title, onClick = function() T.Plan({ source.key }) end }
    end
    if active then items[#items + 1] = { text = "Stop route", onClick = function() RP.ConfirmStop() end } end
    return items
end

local function PauseRestedXP()
    local AceAddon = _G.LibStub and _G.LibStub("AceAddon-3.0", true)
    local rxp = AceAddon and AceAddon:GetAddon("RXPGuides", true)
    local profile = rxp and rxp.settings and rxp.settings.profile
    local command = _G.SlashCmdList and _G.SlashCmdList.ACECONSOLE_RXP
    if not (profile and profile.showEnabled and command) then return false end
    UI.Defer("KLH_TurnInRoutePauseRXP", function() command("hide") end)
    return true
end

local function AllKeys()
    local keys, seen = {}, {}
    for _, source in ipairs(RP.Sources()) do
        if PLAN_ALL[source.key] then keys[#keys + 1], seen[source.key] = source.key, true end
    end
    for _, key in ipairs(ns.RouteState.Meta().keys or {}) do
        if not seen[key] then keys[#keys + 1], seen[key] = key, true end
    end
    return keys
end

local function Announce(message, started, quiet)
    if started and PauseRestedXP() then message = message .. " RestedXP paused, /rxp show resumes it." end
    if not quiet then ns.Print(message) end
end

function T.Plan(keys)
    RP.AddSources(keys or AllKeys(), Announce)
end

-- saved routes without keys cannot refresh through their sources
function T.Replan()
    RP.PlanSources(AllKeys(), ns.GetSettings(KEY), Announce, function() return ns.GetSettings(KEY) end)
end

local function RouteTurnIns()
    T.Plan(nil)
end

local function CreateMapButton()
    if mapButton then return end
    local lib = _G.LibStub and _G.LibStub("Krowi_WorldMapButtons-1.4", true)
    if not lib then return end
    local b = lib:Add(nil, "Button")
    b:SetSize(32, 32)
    b:SetFrameStrata("HIGH")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(25, 25)
    bg:SetPoint("TOPLEFT", 2, -4)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -6)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    b.Refresh = function() end
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            UI.ContextMenu(b, T.MenuItems(RP.Sources(), RP.Active()))
        else
            RouteTurnIns()
        end
    end)
    b:SetScript("OnEnter", function(self) UI.ShowTooltip(self, TOOLTIP) end)
    b:SetScript("OnLeave", function() UI.HideTooltip() end)
    mapButton = b
    lib.SetPoints()
end

local function PlanAll()
    if ready then T.Plan(nil) elseif unavailableMessage then ns.Print(unavailableMessage) end
end

local lastReady, checkQueued

local function ReadyCount()
    local count = 0
    TS.EachCompleteQuest(TS.LogComplete, function() count = count + 1 end)
    lastReady = count
    return count
end

local MAX_TITLES = 2

local function HubToday()
    local count, titles = 0, {}
    TS.EachCompleteQuest(TS.LogComplete, function(info)
        count = count + 1
        titles[#titles + 1] = ns.Plain.Text(info.title)
    end)
    lastReady = count
    if count == 0 then return end
    local shown = math.min(#titles, MAX_TITLES)
    local detail
    if shown > 0 then
        detail = table.concat(titles, ", ", 1, shown)
        if count > shown then detail = detail .. " and " .. (count - shown) .. " more" end
    end
    local line = { text = "Quest turn-ins", detail = detail, value = tostring(count), icon = "questActive", section = "route" }
    if RP.Ready() then
        line.action = { icon = "add", verb = "Add to the route", detail = "Routes every quest ready to turn in.", run = function() T.Plan({ "quests" }) end }
    end
    return { line }
end

local function HubShown()
    return ns.Hub ~= nil and ns.Hub.IsShown()
end

local function CheckReady()
    checkQueued = false
    if not HubShown() then return end
    local before, beforeWrits = lastReady, TS.LastWrits()
    local count, writs = ReadyCount(), TS.WritCount()
    if (before ~= nil and count ~= before) or (beforeWrits ~= nil and writs ~= beforeWrits) then ns.Hub.Refresh() end
end

local questLogFrame

local function WatchQuestLog()
    if questLogFrame then return end
    local frame = _G.CreateFrame("Frame")
    questLogFrame = frame
    for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "BAG_UPDATE_DELAYED" }) do frame:RegisterEvent(event) end
    frame:SetScript("OnEvent", function()
        if checkQueued or not HubShown() then return end
        checkQueued = true
        C_Timer.After(0, CheckReady)
    end)
end

local Stops = ns.RoutePage.Count

local function HubRunning()
    local stops = Stops()
    if not stops then return end
    local entry = { text = "Route", detail = stops .. " left", icon = "hubRoute", section = "route" }
    local progress = RP.Progress()
    if progress and progress.seconds then entry.value = ns.UI.Minutes(math.max(1, math.ceil(progress.seconds / 60))) end
    return entry
end

ns.RegisterFeature({
    key = KEY,
    title = "Turn-in Route",
    launcher = { text = "Turn-in Route", onClick = PlanAll },
    hub = {
        section = ns.RoutePage.HubSection,
        today = HubToday,
        progress = RP.HubCell,
        helper = {
            state = Stops,
            running = function() return RP.Active() end,
            toggle = function() if RP.Active() then RP.ConfirmStop() else PlanAll() end end,
            hint = "Plan one on the Route page.",
        },
        running = HubRunning,
    },
    tab = "helpers",
    description = "Adds a world map button that draws the fastest route to every quest and writ ready to turn in, with flights, ships and zeppelins, optionally your hearthstone and mage teleports, numbered map markers and waypoints.",
    help = "Plans the fastest route to every quest and writ ready to turn in. Click the checkmark on the world map (right-click to add one source, such as Rep givers or Books, or to stop the route); the Quest Route strip shows the current stop (click it to be guided there, Ctrl+click to skip it), and its title opens the Route page with every stop.",
    defaults = { useHearth = false, useTeleports = false, waypoints = "add", autoFly = true },
    requires = { "Questie" },
    optional = { "TomTom" },
    optionalReason = "waypoints",
    alwaysOn = true,
    onReset = function() RP.RestorePosition() end,
    enable = function()
        local loader = _G.QuestieLoader
        if not (loader and loader.ImportModule and _G.WorldMapFrame) then
            unavailableMessage = "Turn-in Route: Questie loader or world map unavailable; Turn-in Route is off."
            return
        end
        local modules = {}
        for _, name in ipairs({ "QuestieDB", "ZoneDB", "DistanceUtils", "HBD" }) do modules[name] = loader:ImportModule(name) end
        local HBD = modules.HBD
        local missing = T.MissingQuestieApi(modules)
        if missing then
            unavailableMessage = "Turn-in Route: Questie changed (" .. missing .. " missing); Turn-in Route is off."
            ns.Print(unavailableMessage)
            return
        end
        TS.Register(modules)
        RP.Init({ hbd = HBD, onRefresh = T.Replan })
        _G.WorldMapFrame:HookScript("OnShow", CreateMapButton)
        if _G.WorldMapFrame:IsShown() then CreateMapButton() end
        ready = true
        WatchQuestLog()
    end,
    options = function()
        local function Setting(key, order, name, desc)
            return {
                type = "toggle", order = order, name = name, desc = desc, width = "normal",
                get = function() return ns.GetSettings(KEY)[key] == true end,
                set = function(_, v) ns.GetSettings(KEY)[key] = v == true end,
            }
        end
        return {
            hint = { type = "description", order = 1, fontSize = "medium",
                     name = "Click the checkmark button on the world map to add every ready quest and writ. Right-click it to add one source or stop the route." },
            useHearth = Setting("useHearth", 2, "Use Hearthstone",
                "Let the route start with your hearthstone when it is bound, ready and faster."),
            useTeleports = Setting("useTeleports", 3, "Use Mage Teleports",
                "Let the route start with a known mage city teleport when you carry the Rune of Teleportation."),
            waypoints = {
                type = "select", order = 4, name = "Route Waypoints",
                desc = function()
                    if not ns.Waypoints.Can("marks") then return ns.Waypoints.ManyMarksReason() end
                    return "Add keeps the waypoints KLH already set. Replace clears KLH's own waypoints first; waypoints from other addons stay."
                end,
                disabled = function() return not ns.Waypoints.Can("marks") end,
                values = { add = "Add to KLH's waypoints", replace = "Replace KLH's waypoints" }, sorting = { "add", "replace" },
                get = function() return ns.GetSettings(KEY).waypoints or "add" end,
                set = function(_, v) ns.GetSettings(KEY).waypoints = v end,
            },
            autoFly = Setting("autoFly", 5, "Fly to the next stop",
                "With a route active, a flight master flies you to the route's next flight destination. Hold Shift to choose yourself."),
        }
    end,
})
