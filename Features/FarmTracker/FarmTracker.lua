local _, ns = ...

local KEY = "FarmTracker"
local FISHING_SPELLS = { [7620] = true, [131474] = true, [131476] = true, [131490] = true }

local L = ns.FarmLogic
local FT = {}
ns.FarmTracker = FT

local current, loot, events, bookFishingID

local function Settings()
    return ns.GetSettings(KEY)
end

local function Now()
    return _G.GetTime()
end

local function Areas()
    local global = ns.GetDB().global
    if type(global.FarmTracker) ~= "table" then global.FarmTracker = {} end
    if type(global.FarmTracker.areas) ~= "table" then global.FarmTracker.areas = {} end
    return global.FarmTracker.areas
end

local function Area(key)
    local areas = Areas()
    if type(areas[key]) ~= "table" then areas[key] = { seconds = 0, attempts = 0, gold = 0, items = {} } end
    return areas[key]
end

local function AreaKey(kind)
    local zone = _G.GetRealZoneText() or ""
    if kind == "fish" then return "fish:" .. zone .. ":" .. (_G.GetSubZoneText() or "") end
    return "farm:" .. zone
end

local function FishingProfession()
    if not (_G.GetProfessions and _G.GetProfessionInfo) then return end
    local index = select(4, _G.GetProfessions())
    if not index then return end
    return _G.GetProfessionInfo(index)
end

local function BookFishingID()
    if bookFishingID then return bookFishingID end
    local book = _G.C_SpellBook
    local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player
    if type(book) ~= "table" or type(book.GetSpellBookItemName) ~= "function"
        or type(book.GetSpellBookItemType) ~= "function" or bank == nil then return end
    local name, _, _, _, numSpells, offset = FishingProfession()
    if type(name) ~= "string" or type(numSpells) ~= "number" or type(offset) ~= "number" then return end
    for i = 1, numSpells do
        if book.GetSpellBookItemName(offset + i, bank) == name then
            local _, _, spellID = book.GetSpellBookItemType(offset + i, bank)
            if type(spellID) == "number" then
                bookFishingID = spellID
                return spellID
            end
        end
    end
end

local function IsFishingSpell(spellID)
    return FISHING_SPELLS[spellID] == true or spellID == BookFishingID()
end

function FT.Current()
    return current
end

function FT.Watcher()
    return ns.UI.Watcher.Frame()
end

local function MergeSeconds(session, now)
    if session.paused then return end
    local area = Area(session.areaKey)
    area.seconds = (area.seconds or 0) + math.max(0, now - session.mergedAt)
    session.mergedAt = now
end

local function View(session, now)
    if session.paused then now = session.pausedAt end
    local area = Area(session.areaKey)
    local rows = L.Rows(session, area)
    local view = { kind = session.kind, rows = rows, sSeconds = now - session.started,
        aSeconds = (area.seconds or 0) + now - session.mergedAt, sGold = session.gold or 0, aGold = area.gold or 0 }
    if session.kind == "fish" then
        local sTotal, aTotal = 0, 0
        for _, row in ipairs(rows) do sTotal, aTotal = sTotal + row.sCount, aTotal + row.aCount end
        view.sTotal, view.aTotal = sTotal, aTotal
        view.sFailed, view.aFailed = session.failed or 0, area.failed or 0
        local _, _, rank, _, _, _, _, modifier = FishingProfession()
        if rank then view.skill = { rank = rank, modifier = modifier or 0 } end
    else
        view.sTotal, view.aTotal = session.attempts or 0, area.attempts or 0
    end
    return view
end

local function Title()
    local location = current.kind == "fish" and _G.GetSubZoneText() or _G.GetRealZoneText()
    if not location or location == "" then location = _G.GetRealZoneText() or "" end
    return (current.kind == "fish" and "Fishing" or "Farming") .. (location ~= "" and " - " .. location or "")
end

local function WatcherView()
    local summary, rows = {}, {}
    for _, line in ipairs(L.Lines(View(current, Now()))) do
        if line.label then summary[#summary + 1] = line else rows[#rows + 1] = line end
    end
    return { summary = summary, rows = rows }
end

local function Redraw()
    ns.UI.Watcher.Refresh()
end

local function RedrawCounts()
    Redraw()
    if ns.Hub then ns.Hub.Refresh() end
end

local function Refresh(show)
    if ns.NotifyOptionsChanged then ns.NotifyOptionsChanged() end
    if ns.Hub then ns.Hub.Refresh() end
    if show then ns.UI.Watcher.Started("farm") else Redraw() end
end

local function End()
    if not current then return end
    MergeSeconds(current, Now())
    current = nil
end

local function Start(kind, key, restart)
    End()
    local now = Now()
    current = L.NewSession(kind, key or AreaKey(kind), now)
    current.mergedAt = now
    Area(current.areaKey)
    Refresh(not restart)
    return current
end

function FT.Stop()
    End()
    Refresh()
end

function FT.TogglePause()
    if not current then return end
    local now = Now()
    if current.paused then
        current.started = current.started + now - current.pausedAt
        current.mergedAt = now
        current.lastCast = now
        current.paused, current.pausedAt = nil, nil
    else
        MergeSeconds(current, now)
        current.paused, current.pausedAt = true, now
    end
    current.castPending, current.castStopped = nil, nil
    Refresh()
end

function FT.ToggleFarming()
    if not current then
        Start("farm")
    elseif current.kind == "farm" then
        FT.Stop()
    else
        ns.Print("Farm Tracker: a fishing session is running; stop it first (the stop button on the watcher).")
    end
end

function FT.ResetArea()
    if not current then return end
    local kind, key = current.kind, current.areaKey
    Areas()[key] = nil
    if loot and loot.areaKey == key then loot.data = nil end
    current = nil
    Start(kind, key, true)
end

function FT.ResetAllAreas()
    local kind, key
    if current then kind, key = current.kind, current.areaKey end
    local areas = Areas()
    for areaKey in pairs(areas) do areas[areaKey] = nil end
    if loot then loot.data = nil end
    if kind then
        current = nil
        Start(kind, key, true)
    else
        Refresh()
    end
end
local function FishingHere()
    if current and current.kind == "fish" and current.areaKey == AreaKey("fish") then return current end
end

local function Tick()
    if current and not current.paused and current.kind == "fish"
        and L.FishingEnds(current, Now(), AreaKey("fish"), Settings().fishIdleMinutes or 10) then
        FT.Stop()
    end
end

local function OnChannel(unit, spellID)
    if unit ~= "player" or not spellID then return end
    if ns.Plain.IsSecret(spellID) then return end
    if (current and (current.kind == "farm" or current.paused)) or not IsFishingSpell(spellID) then return end
    local fish = FishingHere()
    if fish then fish.lastCast = Now() else fish = Start("fish") end
    fish.castPending, fish.castStopped = true, nil
end

local function OnZone()
    if not current or current.areaKey == AreaKey(current.kind) then return end
    if current.paused then FT.Stop(); return end
    if current.kind == "farm" then Start("farm", nil, true) else FT.Stop() end
end

local function OnMoney(text)
    if not (current and not current.paused and current.kind == "farm") or (loot and (loot.fromItem or loot.fishing)) then return end
    if ns.Plain.IsSecret(text) then return end
    local copper = L.LootMoney(text, _G)
    if not copper or copper <= 0 then return end
    L.AddGold(current, Area(current.areaKey), copper)
    Redraw()
end

local function OnLootReady()
    if loot or (current and current.paused) then return end
    local fishing = _G.IsFishingLoot and _G.IsFishingLoot()
    if not (current or fishing) then return end
    if fishing and current and current.kind == "farm" then
        loot = { fishing = true }
        return
    end
    if not fishing and current.kind ~= "farm" then return end
    local farm = not fishing and current or nil
    local data = ns.FarmLoot.Read(farm and farm.seen)
    if not data then return end
    loot = {}
    if data.fromItem then
        loot.fromItem = true
        return
    end
    local session = farm or FishingHere() or Start("fish")
    if fishing then session.lastCast = Now(); session.castPending = nil end
    for _, guid in ipairs(farm and data.guids or {}) do farm.seen[guid] = true end
    L.Record(session, Area(session.areaKey), data)
    loot.session, loot.areaKey, loot.data = session, session.areaKey, data
    loot.farm = farm
    RedrawCounts()
end

local function OnLootOpened(isFromItem)
    if not isFromItem or (loot and loot.fromItem) then return end
    local data = loot and loot.data
    if data then
        L.Unrecord(loot.session, Area(loot.areaKey), data)
        if loot.farm then
            for _, guid in ipairs(data.guids) do loot.farm.seen[guid] = nil end
        end
    end
    loot = { fromItem = true }
    if data then RedrawCounts() end
end

local function OnLootClosed()
    loot = nil
    Redraw()
end

local ZONE_EVENTS = { ZONE_CHANGED = true, ZONE_CHANGED_INDOORS = true, ZONE_CHANGED_NEW_AREA = true }

local function OnEvent(_, event, ...)
    if event == "UNIT_SPELLCAST_CHANNEL_START" then
        local unit, _, spellID = ...
        OnChannel(unit, spellID)
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        local unit = ...
        if unit == "player" and current and current.kind == "fish" and current.castPending then
            current.castStopped = Now()
        end
    elseif event == "UI_INFO_MESSAGE" or event == "UI_ERROR_MESSAGE" then
        local _, message = ...
        if L.FishFailed(current, message, Now(), _G, _G.issecretvalue) then
            current.failed = (current.failed or 0) + 1
            local area = Area(current.areaKey)
            area.failed = (area.failed or 0) + 1
            current.castPending = nil
            Redraw()
        end
    elseif event == "LOOT_READY" then
        OnLootReady()
    elseif event == "LOOT_OPENED" then
        local _, isFromItem = ...
        OnLootOpened(isFromItem)
    elseif event == "CHAT_MSG_MONEY" then
        OnMoney((...))
    elseif event == "LOOT_CLOSED" then
        OnLootClosed()
    elseif event == "SPELLS_CHANGED" or event == "SKILL_LINES_CHANGED" then
        bookFishingID = nil
    elseif event == "PLAYER_LOGOUT" then
        if current then MergeSeconds(current, Now()) end
    elseif ZONE_EVENTS[event] then
        OnZone()
    end
end

local FARM_MODE = {
    label = "Farming",
    legacyPointKey = KEY,
    pauseDetail = "Time and loot are not counted while paused.",
    stopDetail = "Ends this farming or fishing session.",
    titleVerb = "Open Today",
    titleDetail = "Shows the Farm Tracker on the Today page.",
    titleClick = function() if ns.Hub then ns.Hub.Open("today") end end,
    title = Title,
    view = WatcherView,
    running = function() return current ~= nil end,
    tick = function() Tick() end,
    paused = function() return current ~= nil and current.paused == true end,
    pause = function() FT.TogglePause() end,
    stop = function() FT.Stop() end,
}

ns.RegisterFeature({
    key = KEY,
    title = "Farm Tracker",
    intro = { text = "Counts what you fish and farm.", open = "helpers" },
    icon = "hubFarming",
    pageOrder = 7,
    description = "A small text watcher for fishing and farming: clocks, totals and what each spot yields.",
    help = "Casting Fishing starts a fishing session; it ends on a subzone change or when idle. /klh farm or Start on the Helpers"
        .. " page (/klh) starts and stops farming. One session runs at a time; the stop button on the watcher ends it."
        .. " Area history is shared by all characters.",
    commands = { "farm" },
    alwaysOn = true,
    defaults = { fishIdleMinutes = 10 },
    launcher = { text = "Toggle farming", onClick = function() FT.ToggleFarming() end },
    hub = {
        helper = {
            state = function() return FT.HubState() end,
            running = function() return FT.Current() ~= nil end,
            toggle = function() FT.HubToggle() end,
            hint = "Starts when you fish or gather.",
        },
        running = function() return FT.HubRunning() end,
    },
    enable = function()
        if events or not _G.CreateFrame then return end
        ns.UI.Watcher.RegisterMode("farm", FARM_MODE)
        ns.RegisterSlashCommand("farm", function() FT.ToggleFarming() end)
        events = _G.CreateFrame("Frame")
        events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
        events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
        for _, event in ipairs({ "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "CHAT_MSG_MONEY", "PLAYER_LOGOUT",
            "SPELLS_CHANGED", "SKILL_LINES_CHANGED", "UI_INFO_MESSAGE", "UI_ERROR_MESSAGE" }) do
            events:RegisterEvent(event)
        end
        for event in pairs(ZONE_EVENTS) do events:RegisterEvent(event) end
        events:SetScript("OnEvent", OnEvent)
    end,
    options = function()
        return {
            fishIdleMinutes = {
                type = "range", order = 1, min = 1, max = 60, step = 1, name = "Fishing idle minutes",
                desc = "End a fishing session after this many minutes without a cast.",
                get = function() return Settings().fishIdleMinutes end,
                set = function(_, v) Settings().fishIdleMinutes = v end,
            },
            resetArea = {
                type = "execute", order = 2, name = "Reset this area",
                desc = "Clear the history of the area the running session records into, and restart the session.",
                confirm = true, confirmText = "Clear this area's farming history?",
                disabled = function() return FT.Current() == nil end,
                func = function() FT.ResetArea() end,
            },
            resetAllAreas = {
                type = "execute", order = 3, name = "Reset all areas",
                desc = "Clear all characters' area history and restart the running session, if any.",
                confirm = true, confirmText = "Clear farming history for all areas and characters?",
                func = function() FT.ResetAllAreas() end,
            },
        }
    end,
    onReset = function()
        ns.UI.Watcher.Place()
    end,
})
