local _, ns = ...
local UI = ns.UI
local Plain = ns.Plain

local Start = {}
ns.RouteStart = Start

local function Where()
    local sub = Plain.Text(_G.GetSubZoneText and _G.GetSubZoneText())
    local zone = Plain.Text(_G.GetZoneText and _G.GetZoneText())
    if sub == "" then sub = nil end
    if zone == "" then zone = nil end
    local parts = {}
    if sub and zone and zone ~= sub then parts[1] = zone end
    local TV = ns.RouteTravel
    local id = TV and TV.PlayerContinent and TV.PlayerContinent()
    local continent = id and TV.ContinentOf and Plain.Text(select(2, TV.ContinentOf(id)))
    if continent then parts[#parts + 1] = continent end
    return sub or zone or "", table.concat(parts, UI.Style.SEP)
end

local function OnOff(on)
    return on and "On" or "Off"
end

local function Facts(view)
    local g, facts = view.guidance, {}
    local spec = ns.Waypoints and ns.Waypoints.Provider()
    local marks = spec ~= nil and spec.caps.marks == true
    local settings = ns.GetSettings("TurnInRoute") or {}
    if not g then
        facts[1] = { "Guidance", "Map only" }
    elseif g.arrow then
        facts[1] = { "Guidance", g.arrowName .. (marks and " arrow and marks" or " arrow") }
    else
        facts[1] = { "Guidance", g.label }
    end
    if marks then facts[2] = { "Waypoints", settings.waypoints == "replace" and "Replace KLH's" or "Add to KLH's" } end
    facts[#facts + 1] = { "Fly to next stop", OnOff(settings.autoFly) }
    facts[#facts + 1] = { "Hearthstone", OnOff(settings.useHearth) }
    facts[#facts + 1] = { "Mage teleports", OnOff(settings.useTeleports) }
    return facts
end

function Start.Fill(panel, view)
    local Cur = ns.RouteCurrentStop
    Cur.Parts(panel)
    panel:SetTitle("Start")
    panel:SetCount("")
    panel:SetNote("")
    panel.currentLeg, panel.currentBlock = nil, nil
    panel.cols.itemIds = nil
    panel:ShowTool("skip", false)
    panel:ShowTool("pin", false)
    local frames = Cur.Stack(panel, nil)

    local name, line2 = Where()
    local finished = view.state == "finished" and view.message and view.message.text
    local last = Plain.Text(ns.RouteMix.LastMessage())
    if last == "" then last = nil end
    local note = finished or last or (ns.RoutePlanner.Ready() and "Plan route orders these stops from where you stand." or "Planning a route needs Questie.")
    panel.cols.left:Fill({ { head = { name = name, main = line2, note = note } } })

    panel.facts = {}
    for i, fact in ipairs(Facts(view)) do
        local line = panel.factPool[i]
        if not line then
            line = UI.FactLine(panel.cols.right)
            panel.factPool[i] = line
        end
        line:SetFact(fact[1], fact[2])
        panel.facts[i] = line
    end
    panel.cols.right:Fill({ { frames = panel.facts } })

    local height = panel:Stack(frames)
    Cur.Retip(panel)
    return height
end
