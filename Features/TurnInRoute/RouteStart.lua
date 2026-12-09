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

function Start.Fill(panel, view)
    ns.RouteCurrentStop.Parts(panel)
    panel:SetTitle("Start")
    panel:SetCount("")
    panel:SetNote("")
    panel.currentLeg = nil
    panel:ShowTool("skip", false)
    panel:ShowTool("pin", false)

    local name, line2 = Where()
    local finished = view.state == "finished" and view.message and view.message.text
    local last = Plain.Text(ns.RouteMix.LastMessage())
    if last == "" then last = nil end
    panel.head:Set({ icon = "mapPin", name = name, note = "you are here", line2 = line2,
        line3 = finished or last or (ns.RoutePlanner.Ready() and "Plan route orders these stops from where you stand." or "Planning a route needs Questie.") })

    panel.facts = {}
    local height = panel:Stack({ panel.head })
    ns.RouteCurrentStop.Retip(panel)
    return height
end
