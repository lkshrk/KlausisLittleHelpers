local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local saved = { rawget(_G, "UnitFactionGroup"), rawget(_G, "C_Map"), rawget(_G, "OpenWorldMap") }
local good, problem = pcall(function()
    addon("Core/Plain.lua"); addon("Core/UI.lua"); addon("Core/Theme.lua")
    for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
    addon("Core/Reputation.lua"); addon("Core/Waypoints.lua"); addon("Features/RepFinder/Logic/Standing.lua")
    addon("Features/RepFinder/Givers.lua"); addon("Features/RepFinder/Map.lua"); addon("Features/RepFinder/RewardQuest.lua"); addon("Features/RepFinder/Vendors.lua")
    for _, f in ipairs({ "Style", "VendorLine", "RewardsPage" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
    local R, UI = ns.RepFinder, ns.UI
    R.RewardItems = { Prefetch = function() end, Get = function(id) return "Reward " .. id, 123, 3 end, Retry = function() end, Failed = function() return false end }
    ns.GetSettings = function() return {} end
    ns.Data = {
        RepRewardCosts = {},
        RepRewardVendors = {
            [1] = { { npc = 11, name = "Lightspark" }, { npc = 12, name = "Breechlock", side = "Alliance" }, { npc = 13, name = "Gor", side = "Horde" },
                { npc = 14, name = "Lost" } },
            [2] = { { npc = 21, name = "Only Horde", side = "Horde" } },
        },
    }
    local side = "Alliance"
    _G.UnitFactionGroup = function() return side end
    local spots = { [11] = { mapID = 1422, x = 0.4, y = 0.5, zone = "Western Plaguelands" }, [12] = { mapID = 1423, x = 0.8, y = 0.6, zone = "Eastern Plaguelands" } }
    local lookups = 0
    R.LocateNpc = function(id, name)
        lookups = lookups + 1
        local s = spots[id]
        if not s then return { name = name, npcId = id } end
        return { name = name, npcId = id, mapID = s.mapID, x = s.x, y = s.y, zone = s.zone }
    end
    _G.C_Map = { GetMapInfo = function(id) return { mapID = id } end }

    local list = R.RewardVendors(1)
    eq(#list, 3, "the player's side and both-side vendors only")
    eq(list[1].name, "Lightspark"); eq(list[2].name, "Breechlock"); eq(list[3].name, "Lost", "data order is kept")
    eq(list[1].npc.zone, "Western Plaguelands", "located from QuestieDB spawns")
    eq(list[3].npc, nil, "an NPC without spawns has no location")
    local before = lookups
    R.RewardVendors(1)
    eq(lookups, before, "locations are looked up once per NPC")
    R.ForgetVendorLocations()
    R.RewardVendors(1)
    eq(lookups, before + 3, "forgetting the locations looks them up again")
    local ready = false
    local realLocate = R.LocateNpc
    R.LocateNpc = function(id, name) if ready then return realLocate(id, name) end end
    R.ForgetVendorLocations()
    eq(R.RewardVendors(1)[1].npc, nil, "no location while Questie is not ready")
    ready = true
    eq(R.RewardVendors(1)[1].npc.zone, "Western Plaguelands", "a lookup before Questie is ready is not remembered")
    R.LocateNpc = realLocate
    side = "Horde"
    eq(#R.RewardVendors(1), 3, "the Horde sees its own vendor instead")
    eq(R.RewardVendors(1)[2].name, "Gor")
    side = nil
    local unknown = R.RewardVendors(1)
    eq(#unknown, 2, "an unknown side shows only vendors for both sides")
    eq(unknown[1].name, "Lightspark"); eq(unknown[2].name, "Lost")
    side = "Alliance"
    eq(#R.RewardVendors(2), 0, "no vendor for the player's side")
    eq(#R.RewardVendors(3), 0, "a faction without vendor data")
    ok(R.CanShowVendorOnMap(list[1]), "a located vendor can be marked")
    ok(not R.CanShowVendorOnMap(list[3]), "an unlocated vendor cannot")

    local shown = {}
    local realShow = ns.Waypoints.Show
    ns.Waypoints.Show = function(point, title, opts) shown[#shown + 1] = { point = point, title = title, key = opts and opts.deferKey } end
    eq(select("#", R.ShowVendorOnMap(list[1])), 0, "marking returns nothing")
    eq(#shown, 1); eq(shown[1].point.mapID, 1422); eq(shown[1].title, "Lightspark"); eq(shown[1].key, "KLH_RepFinderVendor", "its own defer key")
    R.ShowVendorOnMap(list[3])
    eq(#shown, 1, "an unlocated vendor is not marked")

    local page = R.UI.RewardsPage(UIParent)
    page:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10, 11 }, [8] = { 12 } } })
    local function At(f) return f.points[#f.points][4], f.points[#f.points][5] end
    eq(#page.vendors, 3, "one line per vendor")
    eq(page.headers[1].label.text, "Vendors", "the vendor group comes first")
    local _, vh = At(page.headers[1]); eq(vh, -22, "the vendor header right under the notice")
    local lx, l1 = At(page.vendors[1]); eq(lx, 0); eq(l1, -(22 + 26 + 4), "ROW_GAP after the header")
    local _, l2 = At(page.vendors[2]); eq(l2, l1 - (page.vendors[1]:GetHeight() + 4), "vendor lines ROW_GAP apart")
    local _, l3 = At(page.vendors[3])
    local _, sh = At(page.headers[2]); eq(sh, l3 - (page.vendors[3]:GetHeight() + 10), "GROUP_GAP before the first standing")
    eq(page.vendors[1].text.text, "Lightspark (Western Plaguelands)", "name and zone")
    eq(page.vendors[3].text.text, "Lost", "an unlocated vendor shows its name")
    local pin = page.vendors[1].pin
    eq(pin.width, 16, "a 16 px pin, like the book rows"); eq(pin.iconName ~= nil or pin.dotted, true, "the pin draws the mapPin or its dot")
    ok(pin.enabled ~= false, "a located vendor's pin is active")
    eq(page.vendors[3].pin.enabled, false, "an unlocated vendor's pin is inactive")

    local tips = {}
    local realTip = UI.ShowLinesTooltip
    UI.ShowLinesTooltip = function(_, lines) tips = lines end
    local function Tip(button)
        env.Fire(button, "OnEnter"); env.Fire(button, "OnLeave")
        local out = {}
        for _, l in ipairs(tips) do out[#out + 1] = (l.gold and "gold:" or l.grey and "grey:" or "?:") .. l.left end
        return table.concat(out, "|")
    end
    local realProvider = ns.Waypoints.Provider
    ns.Waypoints.Provider = function() return { key = "x" } end
    eq(Tip(pin), "gold:Lightspark|?:40.0, 50.0|grey:Click to mark on the map.")
    eq(Tip(page.vendors[3].pin), "gold:Lost|grey:No map location known.")
    ns.Waypoints.Provider = function() return nil end
    eq(Tip(pin), "gold:Lightspark|?:40.0, 50.0|grey:No waypoint addon or game waypoint to mark with.",
        "without a waypoint addon the pin stays active and says so")
    ok(pin.enabled ~= false, "no provider keeps the pin active")
    ns.Waypoints.Provider = function() return { key = "x" } end
    env.combat = true
    eq(Tip(pin), "gold:Lightspark|?:40.0, 50.0|grey:Click to mark on the map.|grey:Runs after combat.")
    env.combat = false
    ns.Waypoints.Provider, UI.ShowLinesTooltip = realProvider, realTip

    env.Fire(pin, "OnClick")
    eq(#shown, 2, "a click marks the vendor"); eq(shown[2].point.mapID, 1422); eq(shown[2].key, "KLH_RepFinderVendor")
    env.Fire(page.vendors[2].pin, "OnClick")
    eq(shown[3].point.mapID, 1423, "each line marks its own vendor")
    ns.Waypoints.Show = realShow

    env.Fire(page.headers[1], "OnClick")
    eq(#page.vendors, 0, "the vendor group collapses")
    local _, ch = At(page.headers[2]); eq(ch, -(22 + 26 + 10), "a standing header follows the collapsed vendor header by GROUP_GAP")
    env.Fire(page.headers[1], "OnClick")
    eq(#page.vendors, 3, "and opens again")

    page:Update({ faction = { id = 2 }, standing = { reaction = 4 }, rewards = { [5] = { 10 } } })
    eq(#page.vendors, 0, "no vendor line without a vendor for the player's side")
    local _, h1 = At(page.headers[1]); eq(h1, -22, "the first standing header right under the notice, as before")
    page:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = {} })
    eq(#page.vendors, 0, "no vendor line on the empty state")
    R.ForgetVendorLocations()
    realLocate = R.LocateNpc
    R.LocateNpc = function() return nil end
    page:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10 } } })
    eq(page.vendors[1].pin.enabled, false, "before the Questie index the pin is inactive")
    R.LocateNpc = realLocate
    page:Update(page.fm)
    ok(page.vendors[1].pin.enabled ~= false, "the next redraw locates the vendor")
end)
_G.UnitFactionGroup, _G.C_Map, _G.OpenWorldMap = saved[1], saved[2], saved[3]
env.Restore()
if not good then error(problem, 0) end
