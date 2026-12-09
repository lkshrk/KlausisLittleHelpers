local _, ns = ...

local KEY = "RepTracker"
local MAX_LISTED = 5
local MENU_WIDTH = 220

local S, L, T, E, I = ns.RepTrackerState, ns.RepTrackerLogic, ns.RepTrackerTurnIns, ns.RepTrackerEvents, ns.RepTrackerItems
local RT = {}
ns.RepTracker = RT

local enabled, menuAnchor

local function Settings()
    return ns.GetSettings(KEY)
end

local Number, Text = ns.Plain.Number, ns.Plain.Text

local function Notify()
    if ns.NotifyOptionsChanged then ns.NotifyOptionsChanged() end
    if ns.Hub then ns.Hub.Refresh() end
end

local function Refresh()
    ns.UI.Watcher.Refresh()
    Notify()
end

function RT.Current()
    return E.Store().session
end

local function NameOf(id)
    return E.NameOf(id) or ("Faction " .. id)
end

function RT.Start(factionID)
    E.Start(factionID)
    ns.UI.Watcher.Started("rep")
    Notify()
end

function RT.Stop()
    E.Stop()
    Refresh()
end

function RT.TogglePause()
    local store, now = E.Store(), E.Now()
    local session = store.session
    if not session then return end
    if session.paused then S.Resume(store, now) else S.Pause(store, now) end
    ns.UI.Watcher.Refresh()
    Notify()
end

function RT.SetFaction(factionID)
    S.SetFaction(E.Store(), factionID)
    E.FactionChanged()
    Refresh()
end

function RT.Track(factionID)
    if RT.Current() then
        RT.SetFaction(factionID)
        ns.UI.Watcher.Started("rep")
    else
        RT.Start(factionID)
    end
end

local function Resolve(text)
    E.RebuildNames()
    local id = tonumber(text)
    if id then
        if E.NameOf(id) then return id end
        ns.Print("Rep Tracker: no faction matches " .. text .. ".")
        return
    end
    local lower, found, seen = text:lower(), {}, {}
    for name, fid in pairs(E.Names()) do
        local l = name:lower()
        if l == lower then return fid end
        if l:sub(1, #lower) == lower and not seen[fid] then
            seen[fid] = true
            found[#found + 1] = name
        end
    end
    table.sort(found)
    if #found == 1 then return E.Names()[found[1]] end
    if #found == 0 then
        ns.Print("Rep Tracker: no faction matches " .. text .. ".")
        return
    end
    local listed = {}
    for i = 1, math.min(#found, MAX_LISTED) do listed[i] = found[i] end
    ns.Print("Rep Tracker: " .. table.concat(listed, ", ") .. (#found > MAX_LISTED and " ..." or ""))
end

function RT.Toggle(rest)
    rest = type(rest) == "string" and rest:match("^%s*(.-)%s*$") or ""
    local session = RT.Current()
    if rest == "" then
        if session then RT.Stop() else RT.Start() end
        return
    end
    local id = Resolve(rest)
    if not id then return end
    RT.Track(id)
end

local function Also(session, tracked)
    local also = {}
    for id, f in pairs(session.factions) do
        if id ~= tracked and (f.gain or 0) > 0 then also[#also + 1] = { name = NameOf(id), gain = f.gain } end
    end
    return also
end

local function StartOf(id)
    for _, faction in ipairs(ns.Data.RepFactions or {}) do
        if faction.id == id then return faction.start end
    end
end

local function ItemInfo(itemID)
    local get = _G.C_Item and _G.C_Item.GetItemInfo
    if not get then return end
    local name, _, quality = get(itemID)
    name = Text(name)
    if not name then return end
    return { name = name, quality = Number(quality) }
end

function RT.Model()
    local store, rt, now = E.Store(), E.Runtime(), E.Now()
    local session = store.session
    local id = session and session.faction
    if not id then return end
    local data = E.FactionData(id)
    local f = session.factions[id] or { gain = 0, turnInGain = 0, looted = {} }
    local h = (store.history or {})[id] or {}
    local list = I.TurnIns(id) or {}
    local looted, held, allLooted, itemNames = f.looted or {}, {}, {}, {}
    for itemID in pairs(T.ItemIDs(list)) do
        held[itemID] = I.Held(itemID)
        allLooted[itemID] = (h.looted and h.looted[itemID] or 0) + (looted[itemID] or 0)
        itemNames[itemID] = ItemInfo(itemID)
    end
    local value, sAfter, left, perItem = T.Value(list, held, data and data.currentStanding, store.observed)
    local toNext = L.Remaining(data)
    local elapsed = S.Elapsed(store, now)
    local allElapsed, allGain = (h.seconds or 0) + elapsed, (h.gain or 0) + f.gain
    local minutes = Number(Settings().recentMinutes) or 10
    local bank = store.bank
    return {
        data = data, start = StartOf(id), name = (data and data.name) or NameOf(id), observed = store.observed,
        elapsed = elapsed, allElapsed = allElapsed, gain = f.gain, allGain = allGain, recentMinutes = minutes,
        recentRate = L.RecentRate(session.samples[id], elapsed, minutes * 60),
        sessionRate = L.Rate(f.gain, elapsed), allRate = L.Rate(allGain, allElapsed),
        itemRate = L.ItemRate(f.gain, f.turnInGain, T.LootValue(list, looted, store.observed), elapsed),
        turnIns = list, hasTurnIns = #list > 0, held = held, looted = looted, allLooted = allLooted, itemNames = itemNames,
        value = value, valueToNext = math.min(value, toNext), sAfter = sAfter, perItem = perItem, left = left,
        killCap = (ns.Data.RepKillCaps or {})[id],
        bankState = L.BankState(bank and bank.seen, rt.seenThisLogin),
        bankAge = L.BankAge(bank and bank.seen, _G.time and _G.time()),
        also = Also(session, id),
    }
end

local function View()
    local m = RT.Model()
    if m then return ns.RepTrackerLines.View(m) end
    local elapsed = S.Elapsed(E.Store(), E.Now())
    return { summary = { ns.FarmLogic.ElapsedLine(elapsed) }, rows = {} }
end

local function Title()
    local session = RT.Current()
    if not (session and session.faction) then return "Reputation - waiting for a kill" end
    return "Reputation - " .. NameOf(session.faction) .. (session.manual and " (set)" or "")
end

function RT.MenuItems()
    local session = RT.Current()
    if not session then return {} end
    local items, listed, gained = {}, {}, {}
    local function Add(id, text)
        listed[id] = true
        items[#items + 1] = { text = text, isActive = session.manual and session.faction == id or false,
            onClick = function() RT.SetFaction(id) end }
    end
    for id, f in pairs(session.factions) do
        if (f.gain or 0) > 0 then gained[#gained + 1] = { id = id, gain = f.gain, name = NameOf(id) } end
    end
    table.sort(gained, function(a, b)
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.name < b.name
    end)
    for _, g in ipairs(gained) do Add(g.id, g.name) end
    if #items > 0 then items[#items + 1] = { divider = true } end
    local side = _G.UnitFactionGroup and _G.UnitFactionGroup("player")
    for _, faction in ipairs(ns.Data.RepFactions or {}) do
        if (faction.side == nil or faction.side == side) and not listed[faction.id] then Add(faction.id, NameOf(faction.id)) end
    end
    items[#items + 1] = { divider = true }
    items[#items + 1] = { text = "Automatic", isActive = not session.manual, onClick = function() RT.SetFaction(nil) end }
    return items
end

local function TitleClick(button, mouseButton)
    if mouseButton ~= "RightButton" and ns.Hub then
        local session = RT.Current()
        local faction = session and session.faction
        if ns.Hub.Open("reputation", faction and { faction = faction } or nil) then return end
    end
    menuAnchor = menuAnchor or _G.CreateFrame("Frame", nil, button:GetParent())
    menuAnchor:ClearAllPoints()
    menuAnchor:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    menuAnchor:SetSize(math.max(button:GetWidth() or 0, MENU_WIDTH), button:GetHeight() or 0)
    ns.UI.DropdownMenu(menuAnchor, RT.MenuItems())
end

local MODE = {
    label = "Reputation",
    pauseDetail = "Time and reputation are not counted while paused.",
    stopDetail = "Ends this reputation session.",
    titleVerb = "Open Reputation",
    titleDetail = { "Shows the tracked faction in Klausi's Little Helpers.", "Right-click: choose faction." },
    title = Title,
    view = View,
    titleClick = TitleClick,
    running = function() return RT.Current() ~= nil end,
    tick = function()
        local changed = E.Tick()
        if changed and ns.Hub then ns.Hub.Refresh() end
        return changed
    end,
    paused = function()
        local session = RT.Current()
        return session ~= nil and session.paused == true
    end,
    pause = function() RT.TogglePause() end,
    stop = function() RT.Stop() end,
}
RT.MODE = MODE

local function HubToday()
    local session = RT.Current()
    local id = session and session.faction
    if not id or not I.TurnIns(id) then return end
    local model = RT.Model()
    local value = model and ns.RepTrackerLines.HeldValue(model)
    if not value or value <= 0 then return end
    return { { text = "+" .. ns.UI.FormatNumber(value) .. " rep in held hand-in items (" .. model.name .. ")",
        color = "green", section = "reputation", target = { faction = id } } }
end

local function HubState()
    local session = RT.Current()
    if not session then return end
    if session.paused then return "Paused", "grey" end
    return "Tracking", "green"
end

local function HubRunning()
    local session = RT.Current()
    if not session then return end
    local suffix = session.paused and " (paused)" or ""
    if not session.faction then return { text = "Rep tracking" .. suffix, section = "helpers" } end
    return { text = "Rep: " .. NameOf(session.faction) .. suffix, section = "reputation", target = { faction = session.faction } }
end

function RT.ResetFaction()
    local session = RT.Current()
    local history = E.Store().history
    if session and session.faction and history then history[session.faction] = nil end
    Refresh()
end

function RT.ResetAll()
    E.Store().history = nil
    Refresh()
end

ns.RegisterFeature({
    key = KEY,
    title = "Rep Tracker",
    tab = "helpers",
    description = "Tracks a reputation farm: rep per hour, turn-in items and time to the next standing.",
    help = "/klh repfarm or Start on the Helpers page starts and stops a session. The first faction that gains"
        .. " reputation from a kill is tracked; /klh repfarm <faction>, Track this faction on a Rep Finder faction"
        .. " page or a right-click on the title picks one. Held items include the bank once you have opened it.",
    commands = { "repfarm" },
    alwaysOn = true,
    optional = { "Questie" },
    optionalReason = { Questie = "turn-in values" },
    defaults = { recentMinutes = 10, idleMinutes = 5 },
    launcher = { text = "Toggle rep tracking", onClick = RT.Toggle },
    hub = {
        today = HubToday,
        helper = {
            state = HubState,
            running = function() return RT.Current() ~= nil end,
            toggle = function() RT.Toggle() end,
            open = function()
                local session = RT.Current()
                local faction = session and session.faction
                ns.Hub.Open("reputation", faction and { faction = faction } or nil)
            end,
        },
        running = HubRunning,
    },
    enable = function()
        if enabled or not _G.CreateFrame then return end
        enabled = true
        ns.UI.Watcher.RegisterMode("rep", MODE)
        ns.RegisterSlashCommand("repfarm", RT.Toggle)
        ns.RepTrackerRoute.Register()
        E.Enable()
        E.Login()
        if RT.Current() then ns.UI.Watcher.Refresh() end
    end,
    options = function()
        return {
            recentMinutes = {
                type = "range", order = 1, min = 5, max = ns.RepTrackerState.MAX_RECENT_MINUTES, step = 1, name = "Rate window (minutes)",
                desc = "Rep per hour and the times to the next standing use the reputation gained in this many recent minutes.",
                get = function() return Settings().recentMinutes end,
                set = function(_, v)
                    Settings().recentMinutes = v
                    if RT.Current() then ns.UI.Watcher.Refresh() end
                end,
            },
            idleMinutes = {
                type = "range", order = 2, min = 0, max = 60, step = 1, name = "Pause after idle minutes (0 = never)",
                desc = "Pause a rep session after this many minutes without a reputation gain or a looted turn-in item.",
                get = function() return Settings().idleMinutes end,
                set = function(_, v) Settings().idleMinutes = v end,
            },
            resetFaction = {
                type = "execute", order = 3, name = "Reset this faction's history",
                desc = "Clear the tracked faction's reputation history on this character.",
                confirm = true, confirmText = "Clear this faction's reputation history on this character?",
                disabled = function()
                    local session = RT.Current()
                    return not (session and session.faction)
                end,
                func = function() RT.ResetFaction() end,
            },
            resetAll = {
                type = "execute", order = 4, name = "Reset all rep history",
                desc = "Clear the reputation history of every faction on this character.",
                confirm = true, confirmText = "Clear all reputation history on this character?",
                func = function() RT.ResetAll() end,
            },
        }
    end,
    onReset = function()
        ns.UI.Watcher.Place()
    end,
})
