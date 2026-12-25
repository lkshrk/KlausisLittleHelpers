local K = KLHSim

-- What the sample character looks like: the tests and the store pictures both show it.
local LEVEL, FELWOOD = 60, 1448
local STANDINGS = {
    [576] = 13200, [2747] = 6400, [2765] = 1850, [2779] = 24600, [2758] = 9800, [609] = 4100, [529] = 27300,
    [2641] = 10450, [59] = 2100, [2740] = 3900, [72] = 42500, [47] = 33800, [54] = 19750, [69] = 16400,
    [471] = 3400, [21] = 7300, [369] = 8200, [470] = 5100, [577] = 11600, [2586] = 5700, [890] = 4800,
    [509] = 3650, [730] = 9200, [2799] = 1400, [589] = 1200, [749] = 600, [909] = 900, [2826] = 5200, [2827] = 2600,
}
local FAVOURITES = { 576, 2747, 529 }
local QUESTS_DONE = {
    8460, 91698, 93831, 92169, 92460, 92461, 92462, 92464, 92471, 94484, 94485, 94486, 81730, 81731, 1124,
}
local BOOKS_DONE, BOOKS_HELD = 17, 3
local FEATHERS, FEATHERS_HELD = 21377, 35
local THRESHOLDS = { { 42000, 43000, 8 }, { 21000, 42000, 7 }, { 9000, 21000, 6 }, { 3000, 9000, 5 }, { 0, 3000, 4 } }
local LOOT = { { 14047, 3 }, { 14227, 1 }, { 21377, 2 }, { 12803, 1 } }

K.Samples = {}

local function Standings(gained)
    local rows = {}
    for _, faction in ipairs(KLH.Data.RepFactions) do
        local value = STANDINGS[faction.id]
        if value then
            value = value + (gained and gained[faction.id] or 0)
            for _, step in ipairs(THRESHOLDS) do
                if value >= step[1] then
                    rows[#rows + 1] = { factionID = faction.id, name = faction.name, reaction = step[3],
                        currentReactionThreshold = step[1], nextReactionThreshold = step[2], currentStanding = value }
                    break
                end
            end
        end
    end
    A_Admin.SetReputationFactions(rows)
end

local function Refresh()
    A_Admin.FireEvent("QUEST_LOG_UPDATE")
    A_Admin.FireEvent("UPDATE_FACTION")
    A_Admin.FireEvent("BAG_UPDATE_DELAYED")
    K.Pump(1)
end

--- Real names, icons and qualities for the items the simulated client does not know.
function K.Samples.Items()
    local real = { name = C_Item.GetItemNameByID, icon = C_Item.GetItemIconByID, quality = C_Item.GetItemQualityByID,
        info = C_Item.GetItemInfo }
    local function Item(item)
        local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
        local known = K.Items[id]
        if id and not known then io.write("KLHITEM ", id, "\n") end
        return known
    end
    local function Link(item, known)
        return ("|cffffffff|Hitem:%s::::::::60:::::|h[%s]|h|r"):format(item, known[1])
    end
    K.Stub(C_Item, "GetItemNameByID", function(item) local i = Item(item) return i and i[1] or real.name(item) end)
    K.Stub(C_Item, "GetItemIconByID", function(item) local i = Item(item) return i and i[2] or real.icon(item) end)
    K.Stub(C_Item, "GetItemQualityByID", function(item) local i = Item(item) return i and i[3] or real.quality(item) end)
    K.Stub(C_Item, "GetItemInfo", function(item)
        local i = Item(item)
        if not i then return real.info(item) end
        return i[1], Link(item, i), i[3], 1, 1, "", "", 20, "", i[2], 0, 0, 0, 0
    end)
end

--- A level 60 character with standings, finished quests, favourites and some library books.
function K.Samples.Character()
    K.Samples.Items()
    local done, held = {}, { [FEATHERS] = FEATHERS_HELD }
    for _, id in ipairs(QUESTS_DONE) do done[id] = true end
    local count = 0
    for _, book in ipairs(KLH.Data.Books and KLH.Data.Books.list or {}) do
        if not book.notLive then
            count = count + 1
            if count <= BOOKS_DONE then
                done[book.quest] = true
            elseif count <= BOOKS_DONE + BOOKS_HELD then
                held[book.item] = 1
            end
        end
    end
    local level, owned = UnitLevel, C_Item.GetItemCount
    for _, name in ipairs({ "UnitLevel", "UnitEffectiveLevel" }) do
        K.Stub(_G, name, function(unit) return unit == "player" and LEVEL or level(unit) end)
    end
    local map = C_Map.GetBestMapForUnit
    K.Stub(C_Map, "GetBestMapForUnit", function(unit) return unit == "player" and FELWOOD or map(unit) end)
    K.Stub(C_Item, "GetItemCount", function(item, ...) return held[item] or owned(item, ...) end)
    K.Stub(C_QuestLog, "IsQuestFlaggedCompleted", function(id) return done[id] == true end)
    if KLHSimQuests then K.Stub(KLHSimQuests, "complete", 8461) end
    local own = KLH.CharData("repFinder")
    K.Stub(own, "favourites", { unpack(FAVOURITES) })
    K.Later(function()
        A_Admin.SetReputationFactions({})
        Refresh()
    end)
    Standings()
    Refresh()
end

--- A farm session with some loot and a rep session for Timbermaw Hold, both 24 minutes old.
function K.Samples.Sessions()
    local FT, RT = KLH.FarmTracker, KLH.RepTracker
    local looting = LOOT[1]
    K.Stub(_G, "GetNumLootItems", function() return 1 end)
    K.Stub(_G, "GetLootSourceInfo", function() return "Creature-0-1-1-1-1-" .. GetTime(), 1 end)
    K.Stub(_G, "GetLootSlotLink", function() return (select(2, C_Item.GetItemInfo(looting[1]))) end)
    K.Stub(_G, "GetLootSlotType", function() return 1 end)
    K.Stub(_G, "GetLootSlotInfo", function() return 0, K.Items[looting[1]][1], looting[2], nil, 1 end)
    K.Later(function()
        if FT.Current() then FT.Stop() end
        if RT.Current() then RT.Stop() end
    end)
    FT.ToggleFarming()
    RT.Start(576)
    K.Pump(1)
    for i = 1, 24 do
        looting = LOOT[(i - 1) % #LOOT + 1]
        A_Admin.FireEvent("LOOT_READY", false)
        A_Admin.FireEvent("LOOT_CLOSED")
        Standings({ [576] = i * 40 })
        A_Admin.AdvanceTime(60)
    end
    K.Pump(1)
end

--- The planner at the auction house with a finished plan for 3,300 reputation.
function K.Samples.Plan()
    local P = KLH.WritPlanner
    K.Later(function() A_Admin.FireEvent("AUCTION_HOUSE_CLOSED") end)
    A_Admin.FireEvent("AUCTION_HOUSE_SHOW")
    K.Pump(1)
    P.OpenWindow(false)
    P.SetMode("rep")
    for _, frame in ipairs(K.Walk(KLHWritCratePlannerWindow)) do
        if frame:GetObjectType() == "EditBox" and frame:IsVisible() then
            frame:SetText("3300")
            frame:GetScript("OnTextChanged")(frame, true)
            break
        end
    end
    P.Search()
    K.Until(function() return K.Texts(KLHWritCratePlannerWindow):find("Cheapest", 1, true) end, 60, "the plan")
    P.Pick(1)
    K.Pump(1)
end

--- The game's own icon list, which the simulated client lacks; call it before the page opens.
function K.Samples.Icons()
    KLH.LoadModule("Icons")
    local ids = {}
    for id in KLH.IconPacked.names:gmatch("(%d+)=") do ids[#ids + 1] = tonumber(id) end
    K.Stub(_G, "GetMacroIcons", function(list) for _, id in ipairs(ids) do list[#list + 1] = id end end)
end

function K.Samples.Recipes()
    K.Samples.Items()
    K.Stub(KLH.CharData("craftDemand"), "profession", KLH.CraftDemand.ALL)
end
