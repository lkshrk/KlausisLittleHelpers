local _, ns = ...

local SOURCE, TURN_IN_SOURCE = "repfinder", "repfinder-turnin"

local R = ns.RepFinder or {}
ns.RepFinder = R

local stored, mapWaypoint = {}, nil

local function Collect(key)
    local stops = stored[key] or {}
    stored[key] = nil
    return stops, 0
end

function R.RegisterRouteSource()
    ns.RoutePlanner.RegisterSource(SOURCE, {
        title = "Rep Finder", hidden = true, collect = function() return Collect(SOURCE) end, kind = "pickup", refresh = R.RefreshPickups,
        noun = { "quest giver", "quest givers" }, empty = "No quests to pick up.",
    })
    ns.RoutePlanner.RegisterSource(TURN_IN_SOURCE, {
        title = "Rep Finder", hidden = true, collect = function() return Collect(TURN_IN_SOURCE) end,
        noun = { "turn-in", "turn-ins" }, empty = "Nothing to turn in.",
    })
end

local function Stop(npc, rec, hint, pickup)
    return {
        name = npc.name, zone = npc.zone, mapID = npc.mapID, x = npc.x, y = npc.y,
        quests = { rec.name }, questIds = { rec.id }, levels = { tonumber(rec.level or rec.questLevel) or false }, pickup = pickup,
        entrance = hint and hint.entrance, hint = hint and hint.text,
    }
end

function R.StopFor(rec)
    local g = rec and rec.giver
    if not g then return nil end
    return Stop(g, rec, rec.hint, true)
end

function R.TurnInStopFor(rec)
    local f = rec and rec.finisher
    if not f then return nil end
    return Stop(f, rec, R.HintFor(f), nil)
end

function R.RouteNpc(rec)
    if not rec then return nil end
    if rec.inProgress then return rec.finisher end
    if rec.canStart then return rec.giver end
end

function R.RouteStops(stops, done)
    if not (stops and #stops > 0) then return end
    local RP = ns.RoutePlanner
    if not RP.Ready() then
        ns.Print("Rep Finder: routes aren't available right now.")
        return
    end
    local origin = R.window and R.window:IsShown() and R.window or nil
    if origin and origin.HookScript and not origin.klhRouteIntentHook then
        origin.klhRouteIntentHook = true
        origin:HookScript('OnHide', function(self) self.klhRouteVisibility = (self.klhRouteVisibility or 0) + 1 end)
    end
    local visibility = origin and origin.klhRouteVisibility
    local placementIntent = RP.PlacementIntent and RP.PlacementIntent()
    local faction = R.view and R.view.faction
    local source = stops[1].pickup and SOURCE or TURN_IN_SOURCE
    stored[source] = stops
    RP.PlanSources({ source }, ns.GetSettings("TurnInRoute"), function(message, started)
        if started and origin and origin:IsShown() and origin.klhRouteVisibility == visibility and RP.AttachRepFinder
            and (not RP.PlacementIntent or RP.PlacementIntent() == placementIntent) then
            RP.AttachRepFinder(origin)
        end
        local meta = ns.RouteState and ns.RouteState.Meta and ns.RouteState.Meta()
        local empty = RP.Active and not RP.Active() and meta and meta.kind == "pickup"
            and meta.keys and #meta.keys == 1 and meta.keys[1] == SOURCE and message == "No quests to pick up."
        if (started or empty) and faction then
            ns.CharData("repFinder").routeFactions = { faction }
            if ns.RouteState and ns.RouteState.Meta then
                ns.RouteState.Meta().faction = faction
                if R.RouteChanged then R.RouteChanged() end
                if started and ns.RouteState.Save then ns.RouteState.Save(ns.RoutePlanner.UsingShortestPath()) end
            end
        end
        ns.Print(message)
        if done then done(message) end
    end, function() return ns.GetSettings("TurnInRoute") end)
end

function R.RouteQuest(rec, done)
    if not R.RouteNpc(rec) then return end
    R.RouteStops({ rec.inProgress and R.TurnInStopFor(rec) or R.StopFor(rec) }, done)
end

function R.RoutePrereq(req, done)
    if not (req and req.routable and req.giver) then return end
    R.RouteStops({ R.StopFor({ id = req.questId, name = req.need, giver = req.giver, hint = R.HintFor(req.giver) }) }, done)
end

function R.RouteAllStops(fm)
    local stops = {}
    for _, zone in ipairs(fm and fm.groups and fm.groups.zones or {}) do
        for _, rec in ipairs(zone.quests or {}) do
            local stop = rec.canStart and R.StopFor(rec)
            if stop then stops[#stops + 1] = stop end
        end
    end
    return stops
end

function R.RefillStops()
    local ok, model = pcall(R.BuildModel)
    if not ok then return nil, tostring(model) end
    if not model then return nil, "No faction data available." end
    if model.notice then return nil, model.notice end
    if model.loading then return nil, "Quest data is still loading." end
    local stops = {}
    for _, id in ipairs(ns.CharData("repFinder").routeFactions or {}) do
        local fm = model.byId and model.byId[id]
        if fm then
            for _, stop in ipairs(R.RouteAllStops(fm)) do stops[#stops + 1] = stop end
        end
    end
    return stops
end
local function RestoreFaction()
    local saved = ns.RouteState and ns.RouteState.Saved()
    local faction, found
    for _, leg in ipairs(saved and saved.legs or {}) do
        for _, quest in ipairs(leg.stop and leg.stop.questIds or {}) do
            local match
            for id, quests in pairs(R.index) do
                for _, candidate in ipairs(quests) do
                    if candidate == quest then
                        if match and match ~= id then return nil end
                        match = id
                    end
                end
            end
            if not match or (faction and faction ~= match) then return nil end
            faction, found = match, true
        end
    end
    return found and faction or nil
end
function R.RefreshPickups()
    ns.RouteSources.CancelPlanning()
    if not R.index then
        local intent = ns.RoutePlanner.Intent()
        R.StartIndex(function()
            if ns.RoutePlanner.Intent() ~= intent then return end
            if R.index then
                R.RefreshPickups()
            elseif R.notice and not ns.RoutePlanner.Active() then
                ns.RoutePlanner.ShowEmpty("pickup", { SOURCE }, R.notice)
            end
        end)
        return
    end
    local data = ns.CharData("repFinder")
    local saved = ns.RouteState and ns.RouteState.Saved and ns.RouteState.Saved()
    local meta = ns.RouteState and ns.RouteState.Meta and ns.RouteState.Meta()
    if saved then
        local faction = (meta and meta.faction) or saved.faction or RestoreFaction()
        if not faction then
            ns.Print("Rep Finder: can't identify this route's faction. Start the route again from Rep Finder.")
            return
        end
        data.routeFactions = { faction }
        if meta then meta.faction = faction end
    elseif not data.routeFactions or #data.routeFactions == 0 then
        ns.Print("Rep Finder: can't identify this route's faction. Start the route again from Rep Finder.")
        return
    end
    local stops, err = R.RefillStops()
    if not stops then
        ns.Print("Rep Finder: " .. err)
        return
    end
    stored[SOURCE] = stops
    local faction = data.routeFactions[1]
    ns.RoutePlanner.PlanSources({ SOURCE }, ns.GetSettings("TurnInRoute"), function(message, started)
        if started and ns.RouteState and ns.RouteState.Meta then
            ns.RouteState.Meta().faction = faction
            if ns.RouteState.Save then ns.RouteState.Save(ns.RoutePlanner.UsingShortestPath()) end
        end
        ns.Print(message)
    end,
        function() return ns.GetSettings("TurnInRoute") end, true)
end
function R.RouteAll(fm, done)
    R.RouteStops(R.RouteAllStops(fm), done)
end

local function MapTarget(rec)
    local npc, hint = rec.giver, rec.hint
    if rec.inProgress and rec.finisher then npc, hint = rec.finisher, R.HintFor(rec.finisher) end
    if C_Map.GetMapInfo(npc.mapID) then return npc, npc.name, npc.name, npc end
    local e = hint and hint.entrance
    if e and C_Map.GetMapInfo(e.mapID) then return e, e.name, e.name .. " (for " .. npc.name .. ")", npc end
    return nil, nil, nil, npc
end

function R.ShowOnMap(rec)
    local g = rec and rec.giver
    if not g then return nil end
    local point, label, title, npc = MapTarget(rec)
    if not point then return "Can't show " .. npc.name .. " on the map." end
    local shown
    ns.UI.Defer("KLH_RepFinderMap", function()
        shown = true
        local TomTom = _G.TomTom
        if TomTom and TomTom.AddWaypoint then
            if mapWaypoint and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, mapWaypoint) end
            mapWaypoint = TomTom:AddWaypoint(point.mapID, point.x, point.y,
                { title = title, from = "KlausisLittleHelpers", persistent = false })
        elseif C_Map.CanSetUserWaypointOnMap(point.mapID) then
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(point.mapID, point.x, point.y))
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
        OpenWorldMap(point.mapID)
    end)
    if not shown then return "The map opens after combat." end
    return "Showing " .. label .. " on the map."
end
