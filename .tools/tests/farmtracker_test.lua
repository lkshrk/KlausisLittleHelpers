local names = { "CreateFrame", "UIParent", "GetBuildInfo", "C_AddOns", "geterrorhandler", "LibStub", "KLH", "SlashCmdList",
    "SLASH_KLH1", "C_Timer", "GetTime", "GetProfessions", "GetProfessionInfo", "C_SpellBook", "Enum", "IsFishingLoot", "GetNumLootItems",
    "GetLootSlotInfo", "GetLootSlotLink", "GetLootSlotType", "GetLootSourceInfo", "GetRealZoneText", "GetSubZoneText",
    "GetMoney", "print", "issecretvalue", "GOLD_AMOUNT", "SILVER_AMOUNT", "COPPER_AMOUNT", "YOU_LOOT_MONEY",
    "ERR_FISH_ESCAPED", "ERR_FISH_NOT_HOOKED", "LOOT_MONEY_SPLIT", "YOU_LOOT_MONEY_GUILD", "LOOT_MONEY_SPLIT_GUILD", "LOOT_MONEY",
    "C_DateAndTime", "C_Map" }
local saved = {}
for _, k in ipairs(names) do saved[k] = rawget(_G, k) end

local frames, tickers = {}, {}
local function NewObject()
    local o = { events = {}, scripts = {}, shown = true, points = {}, texts = {} }
    return setmetatable(o, { __index = function(_, k)
        local fn = ({
            RegisterEvent = function(self, e) self.events[e] = true end,
            UnregisterEvent = function(self, e) self.events[e] = nil end,
            RegisterUnitEvent = function(self, e, unit) self.events[e] = unit end,
            SetScript = function(self, name, f) self.scripts[name] = f end,
            Show = function(self) self.shown = true end,
            Hide = function(self) self.shown = false end,
            SetShown = function(self, v) self.shown = v and true or false end,
            IsShown = function(self) return self.shown end,
            SetText = function(self, s) self.text = s end,
            GetText = function(self) return self.text end,
            ClearAllPoints = function(self) self.points = {} end,
            SetPoint = function(self, p, rel, rp, x, y) self.points[#self.points + 1] = { p, rel, rp, x, y } end,
            GetLeft = function() return 120 end,
            GetTop = function() return 700 end,
            GetStringWidth = function(self) return #(self.text or "") * 6 end,
            SetJustifyH = function(self, j) self.justify = j end,
            SetTextColor = function(self, r, g, b) self.rgb = { r, g, b } end,
            SetHeight = function(self, h) self.height = h end,
            SetWidth = function(self, w) self.width = w end,
            SetSize = function(self, w, h) self.width, self.height = w, h end,
            CreateFontString = function(self) local f = NewObject(); self.texts[#self.texts + 1] = f; return f end,
            CreateTexture = function() return NewObject() end,
        })[k]
        return fn or function() end
    end })
end
_G.UIParent = NewObject()
_G.CreateFrame = function(kind, _, parent)
    local f = NewObject()
    f.kind, f.parent = kind, parent
    frames[#frames + 1] = f
    return f
end
_G.GetBuildInfo = function() return "12.0.1", "1", "", 120001 end
_G.C_AddOns = { IsAddOnLoaded = function() return false end }
_G.geterrorhandler = function() return function(e) error(e, 0) end end
_G.SlashCmdList = {}
local printed
_G.print = function(msg) printed = msg end
local fakeDB = { char = {}, global = {}, profile = { features = {} } }
_G.LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return fakeDB end } end end
local timers = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = { fn = fn } end, NewTicker = function(_, fn)
    local t = { fn = fn }
    t.Cancel = function(self) self.cancelled = true end
    tickers[#tickers + 1] = t
    return t
end }

local now, money, zone, subzone = 1000, 5000, "Darkshore", "Auberdine"
local loot = { fishing = false, slots = {}, sources = nil }
_G.GetTime = function() return now end
_G.GetMoney = function() return money end
_G.GetRealZoneText = function() return zone end
_G.GetSubZoneText = function() return subzone end
_G.GetProfessions = function() return 1, nil, nil, 4, nil end
_G.GetProfessionInfo = function(i)
    if i == 4 then return "Fishing", 0, 300, 300, 1, 0, 356, 22 end
    return "Mining", 0, 100, 150, 1, 0, 186, 0
end
_G.Enum = { SpellBookSpellBank = { Player = 0 } }
_G.C_SpellBook = {
    GetSpellBookItemName = function(i, bank) if i == 1 and bank == 0 then return "Fishing" end end,
    GetSpellBookItemType = function(i) if i == 1 then return 1, 0, 999001 end end,
}
_G.IsFishingLoot = function() return loot.fishing end
_G.GetNumLootItems = function() return #loot.slots end
_G.GetLootSlotType = function(i) return loot.slots[i].type or 1 end
_G.GetLootSlotLink = function(i)
    local s = loot.slots[i]
    if s.id then return "|cffffffff|Hitem:" .. s.id .. "::::|h[" .. s.name .. "]|h|r" end
end
_G.GetLootSlotInfo = function(i)
    local s = loot.slots[i]
    return 0, s.name, s.qty or 1, nil, s.quality or 1
end
_G.GetLootSourceInfo = nil
_G.GOLD_AMOUNT, _G.SILVER_AMOUNT, _G.COPPER_AMOUNT = "%d Gold", "%d Silver", "%d Copper"
_G.YOU_LOOT_MONEY, _G.LOOT_MONEY_SPLIT = "You loot %s", "Your share of the loot is %s."
_G.YOU_LOOT_MONEY_GUILD = "You loot %s (%s deposited to guild bank)"
_G.LOOT_MONEY_SPLIT_GUILD = "Your share of the loot is %s. (%s deposited to guild bank)"
_G.LOOT_MONEY = "%s loots %s."
local hooks, repairCost, buyback = {}, 0, {}
_G.hooksecurefunc = function(name, fn) hooks[name] = fn end
_G.GetRepairAllCost = function() return repairCost, repairCost > 0 end
_G.GetBuybackItemInfo = function(i) return "Item", 1, buyback[i] end
local panelFills, borders, washes, tip = {}, {}, {}, nil
local colours = { gold = { 1, 0.82, 0 }, white = { 1, 1, 1 }, green = { 0.1, 1, 0.1 }, grey = { 0.5, 0.5, 0.5 } }

local good, problem = pcall(function()
    addon("Core/Core.lua")
    ns.UI = {
        Accent = function() return 0, 1, 0 end,
        Palette = { bg = { 0.1, 0.2, 0.3 }, line = { 0.2, 0.3, 0.4 },
            panel = { 0.3, 0.4, 0.5 }, lineSoft = { 0.4, 0.5, 0.6 }, text2 = { 0.7, 0.8, 0.9 } },
        WATCHER_ALPHA = 0.7,
        Textures = { Apply = function() return false end },
        EDGE_ALPHA = 0.8,
        Style = { Text = function(parent, role, color)
            local fs = parent:CreateFontString()
            fs.role, fs.color = role, color or "white"
            return fs
        end, Color = function(name) local c = colours[name]; return c[1], c[2], c[3] end },
        HoverWash = function(frame)
            local t = frame:CreateTexture()
            t.parent, t.layer = frame, "HIGHLIGHT"
            washes[frame] = t
            return t
        end,
        ShowLinesTooltip = function(owner, lines) tip = { owner = owner, lines = lines } end,
        Font = function(parent, size, r, g, b)
            local fs = parent:CreateFontString()
            fs.fontSize, fs.rgb = size, { r, g, b }
            return fs
        end,
        Solid = function(parent, layer, r, g, b, a)
            local t = parent:CreateTexture()
            t.parent, t.layer, t.rgba = parent, layer, { r, g, b, a }
            return t
        end,
        Fill = function(parent, layer, shade, alpha)
            local t = parent:CreateTexture()
            t.parent, t.layer, t.shade, t.fillAlpha = parent, layer, shade, alpha
            panelFills[#panelFills + 1] = t
            return t
        end,
        Border = function() end,
        Edge = function(frame, shade, alpha) borders[#borders + 1] = { frame, shade, alpha } end,
        FormatMoney = function(c) return tostring(c) .. "c" end,
        ShowTooltip = function() end,
        HideTooltip = function() end,
        TextWidth = function(fs) return fs:GetStringWidth() end,
    }
    addon("Core/UI/WatcherParts.lua")
    addon("Core/UI/Watcher.lua")
    addon("Core/GlobalPatterns.lua")
    addon("Features/FarmTracker/FarmTrackerLogic.lua")
    addon("Features/FarmTracker/FarmTrackerLoot.lua")
    addon("Features/FarmTracker/FarmTrackerFishing.lua")
    addon("Features/FarmTracker/FarmTrackerSales.lua")
    addon("Features/FarmTracker/FarmTrackerOptions.lua")
    addon("Features/FarmTracker/FarmTracker.lua")
    addon("Features/FarmTracker/FarmTrackerHub.lua")
    local spec = ns.features.FarmTracker
    ok(spec ~= nil, "registers")
    eq(spec.page, "tracking"); eq(spec.pageOrder, 2); ok(spec.alwaysOn, "always on"); eq(spec.title, "Farm Tracker")
    eq(spec.launcher.text, "Toggle farming")
    eq(ns.GetSettings("FarmTracker").fishIdleMinutes, 10)

    local loader = frames[1]
    loader.scripts.OnEvent(loader, "PLAYER_LOGIN")
    local events = find(frames, nil, nil, function(f) return f.events.LOOT_READY end)
    ok(events ~= nil, "listens for loot")
    eq(events.events.UNIT_SPELLCAST_CHANNEL_START, "player", "listens for the player's casts only")
    ok(events.events.ZONE_CHANGED and events.events.PLAYER_LOGOUT and events.events.LOOT_OPENED
        and events.events.CHAT_MSG_MONEY and events.events.SPELLS_CHANGED, "listens for zones, logout, loot and money")
    eq(events.events.PLAYER_MONEY, nil, "money changes alone are not loot")
    local notified = 0
    ns.NotifyOptionsChanged = function() notified = notified + 1 end
    local function fire(event, ...) events.scripts.OnEvent(events, event, ...) end
    local function rowText(name)
        local y, cells = nil, {}
        for _, fs in ipairs(ns.FarmTracker.Watcher().texts) do
            if fs.shown and fs.text and fs.text:find(name, 1, true) then y = fs.points[1][5] end
        end
        for _, fs in ipairs(ns.FarmTracker.Watcher().texts) do
            if fs.shown and fs.text and fs.points[1] and fs.points[1][5] == y then cells[#cells + 1] = fs end
        end
        table.sort(cells, function(a, b)
            local function x(fs) return fs.points[1][4] + (fs.points[1][3] == "TOPRIGHT" and ns.FarmTracker.Watcher().width or 0) end
            return x(a) < x(b)
        end)
        local out = {}
        for _, fs in ipairs(cells) do out[#out + 1] = fs.text end
        return table.concat(out)
    end
    local function shownText()
        local out = {}
        for _, fs in ipairs(ns.FarmTracker.Watcher().texts) do if fs.shown and fs.text then out[#out + 1] = fs.text end end
        return table.concat(out, " / ")
    end
    local function divider()
        for _, t in ipairs(panelFills) do if t.layer == "ARTWORK" and t.height == 1 then return t end end
    end
    local FT = ns.FarmTracker
    eq(FT.Current(), nil, "no session at login")
    local watcher = FT.Watcher()
    ok(watcher == nil or not watcher.shown, "watcher hidden without a session")

    fire("UNIT_SPELLCAST_CHANNEL_START", "target", "guid", 131474)
    eq(FT.Current(), nil, "other units ignored")
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 133)
    eq(FT.Current(), nil, "other spells ignored")
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 131476)
    local fish = FT.Current()
    ok(fish ~= nil and fish.kind == "fish", "casting Fishing starts a fishing session")
    ok(notified > 0, "a session start updates the options")
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 131474)
    eq(FT.Current(), fish, "the other channel ID keeps the session")
    eq(fish.areaKey, "fish:Darkshore:Auberdine")
    watcher = FT.Watcher()
    ok(watcher and watcher.shown, "watcher shown on start")
    eq(watcher.width, 280, "compact watcher uses 280 minimum width")
    local back, title = panelFills[1], panelFills[2]
    eq(back and back.parent, watcher, "watcher background is a themed fill")
    eq(back.shade, "bg", "in the shared background shade")
    eq(back.fillAlpha, 0.7, "and stays translucent")
    eq(borders[1] and borders[1][1], watcher, "the border is a themed edge"); eq(borders[1][2], "line"); eq(borders[1][3], ns.UI.EDGE_ALPHA)
    eq(panelFills[3].layer, "BORDER", "the title line"); eq(panelFills[3].shade, "lineSoft"); eq(panelFills[3].fillAlpha, ns.UI.EDGE_ALPHA)
    eq(title.shade, "panel", "the title strip is one shade lighter")
    eq(title.fillAlpha, 0.7, "the title strip stacks over the background at its own alpha")
    eq(watcher.texts[1].role, "body", "watcher heading uses window typography")
    eq(watcher.texts[1].rgb[1], ns.UI.Palette.text2[1], "watcher heading uses window text color")
    local controls = {}
    for _, f in ipairs(frames) do if f.kind == "Button" and f.parent == watcher and f ~= watcher.titleButton then controls[#controls + 1] = f end end
    eq(#controls, 3, "watcher has three controls")
    eq(controls[3].shown, false, "the switch hides while one mode runs")
    for _, control in ipairs(controls) do
        eq(control.width, 14, "control hitbox remains compact")
        ok(control.scripts.OnEnter and control.scripts.OnLeave, "control has hover and tooltip handlers")
        eq(control.texts[1].color, "white", "control glyph uses neutral color")
        local hover = washes[control]
        ok(hover and hover.layer == "HIGHLIGHT", "hover highlights control with the shared wash")
    end
    controls[2].scripts.OnEnter(controls[2])
    eq(tip.lines[1].left, "Pause"); ok(tip.lines[1].gold, "pause verb is gold")
    eq(tip.lines[2].left, "Time and loot are not counted while paused."); ok(tip.lines[2].grey)
    controls[1].scripts.OnEnter(controls[1])
    eq(tip.lines[1].left, "Stop"); ok(tip.lines[1].gold, "stop verb is gold")
    eq(tip.lines[2].left, "Ends this farming or fishing session."); ok(tip.lines[2].grey)
    ok(shownText():find("Fishing - Auberdine", 1, true), "header shows fishing subzone")
    FT.TogglePause()
    ok(shownText():find("Fishing - Auberdine (Paused)", 1, true), "header shows paused state")
    FT.TogglePause()
    subzone = string.rep("Long", 40)
    FT.TogglePause()
    ok(watcher.width >= 6 + (string.len("Fishing - ") + #subzone) * 6 + 34,
        "long header clears controls")
    subzone = "Auberdine"
    FT.TogglePause()
    ok(#tickers == 1 and not tickers[1].cancelled, "ticker runs")

    loot.fishing = true
    loot.slots = { { id = 6289, name = "Raw Longjaw Mud Snapper", quality = 1, qty = 1 },
        { id = 6358, name = "Oily Blackmouth", quality = 1, qty = 2 } }
    fire("LOOT_READY", true)
    fire("LOOT_READY", false)
    fire("LOOT_CLOSED")
    local areas = fakeDB.global.FarmTracker.areas
    local area = areas["fish:Darkshore:Auberdine"]
    ok(area ~= nil, "area stored in global")
    eq(area.items[6289].count, 1, "recorded once despite two LOOT_READY")
    eq(area.items[6358].count, 2)
    eq(area.items[6358].name, "Oily Blackmouth"); eq(area.items[6358].quality, 1)
    eq(fish.items[6358].count, 2, "session counts too")

    now = now + 30
    tickers[1].fn()
    local shown = shownText()
    ok(shown:find("Skill: / Elapsed: / Failed: / Totals:", 1, true), "labels in order: " .. shown)
    ok(shown:find("300+22 / 00:00:30 / 0 / 3", 1, true), "values in order: " .. shown)
    for _, fs in ipairs(watcher.texts) do
        if fs.shown and fs.text == "300+22" then eq(fs.rgb[2], colours.green[2]); eq(fs.rgb[1], colours.green[1], "skill value is green") end
    end
    local labels, values = {}, {}
    for _, fs in ipairs(watcher.texts) do
        local pt = fs.points[1]
        if fs.shown and fs.text and pt then
            if fs.color == "gold" then labels[pt[5]] = fs
            elseif pt[1] == "TOPRIGHT" and pt[5] >= -67 then values[pt[5]] = fs end
        end
    end
    for y, value in pairs(values) do
        local pt = value.points[1]
        ok(y <= -25, "summary starts below the title line")
        eq(pt[3], "TOPRIGHT", "summary values anchored to right edge")
        eq(pt[4], -6, "summary values end one pad from the right edge, like the rows")
        eq(value.justify, "RIGHT", "summary values right justified")
        ok(watcher.width + pt[4] - value:GetStringWidth() >= 6 + labels[y]:GetStringWidth() + 6,
            "summary value clears label")
    end
    ok(divider() and divider().shown, "divider shown above item rows")
    eq(divider().shade, "lineSoft"); eq(divider().fillAlpha, ns.UI.EDGE_ALPHA)
    eq(rowText("Oily Blackmouth"), "|cffffffffOily Blackmouth|r(2 : 66.7%, 2 : 66.7%)")
    eq(rowText("Raw Longjaw Mud Snapper"), "|cffffffffRaw Longjaw Mud Snapper|r(1 : 33.3%, 1 : 33.3%)")
    local rowsByY, nameRight = {}, 0
    for _, fs in ipairs(watcher.texts) do
        local pt = fs.points[1]
        if fs.shown and pt and pt[1] == "TOPRIGHT" and pt[5] < -67 then
            rowsByY[pt[5]] = rowsByY[pt[5]] or {}
            table.insert(rowsByY[pt[5]], watcher.width + pt[4])
            eq(fs.justify, "RIGHT", "cells are right-justified")
        elseif fs.shown and pt and fs.text and fs.text:find("^|cffffffff") then
            nameRight = math.max(nameRight, pt[4] + fs:GetStringWidth())
        end
    end
    local edgeRows = {}
    for _, edges in pairs(rowsByY) do table.sort(edges); edgeRows[#edgeRows + 1] = edges end
    eq(#edgeRows, 2, "two item rows")
    eq(#edgeRows[1], 9, "nine cells per row")
    for j = 1, 9 do eq(edgeRows[1][j], edgeRows[2][j], "column " .. j .. " shares a right edge") end
    ok(edgeRows[1][1] - 6 >= nameRight, "columns start right of the widest name")
    eq(edgeRows[1][9], watcher.width - 6, "last column ends one pad from right edge")

    local lines = ns.FarmLogic.Lines
    ns.FarmLogic.Lines = function()
        return { { label = string.rep("L", 50), value = string.rep("V", 60) },
            { name = string.rep("N", 90), cells = { string.rep("9", 40) } } }
    end
    tickers[1].fn()
    ok(watcher.width > 280, "long content expands watcher")
    local label, value, name, cell
    for _, fs in ipairs(watcher.texts) do
        if fs.shown then
            if fs.text == string.rep("L", 50) then label = fs
            elseif fs.text == string.rep("V", 60) then value = fs
            elseif fs.text == string.rep("N", 90) then name = fs
            elseif fs.text == string.rep("9", 40) then cell = fs end
        end
    end
    ok(watcher.width - 6 - value:GetStringWidth() >= 12 + label:GetStringWidth(), "long summary clears label")
    ok(watcher.width + cell.points[1][4] - cell:GetStringWidth() >= 14 + name:GetStringWidth(),
        "long item name clears numeric cell")
    ns.FarmLogic.Lines = lines
    tickers[1].fn()

    subzone = "Auberdine Docks"
    fire("ZONE_CHANGED")
    eq(FT.Current(), nil, "a subzone change ends fishing")
    eq(area.seconds, 30, "seconds merged into the area")
    eq(watcher.shown, false, "watcher hidden on end")
    ok(tickers[1].cancelled, "ticker stops")

    subzone = "Auberdine"
    loot.fishing, loot.slots = true, { { id = 6289, name = "Raw Longjaw Mud Snapper", quality = 1, qty = 1 } }
    fire("LOOT_READY")
    fish = FT.Current()
    ok(fish and fish.kind == "fish", "fishing loot without a session starts one")
    eq(area.items[6289].count, 2, "same area survives a new session")
    fire("LOOT_CLOSED")
    now = now + 10
    tickers[#tickers].fn()
    ok(shownText():find("00:00:10 (00:00:40)", 1, true), "area clock adds the running session: " .. shownText())

    now = now + 600
    tickers[#tickers].fn()
    eq(FT.Current(), nil, "ten idle minutes end fishing")
    eq(area.seconds, 640)

    SlashCmdList.KLH("farm")
    local farm = FT.Current()
    ok(farm and farm.kind == "farm", "/klh farm starts farming")
    eq(farm.areaKey, "farm:Darkshore")
    ok(watcher.shown, "watcher shown for farming")
    eq(divider().shown, false, "no divider without item rows")

    loot.fishing = false
    loot.slots = { { type = 2, name = "12 Copper" },
        { id = 2589, name = "Linen Cloth", quality = 1, qty = 3 },
        { id = 2589, name = "Linen Cloth", quality = 1, qty = 1 } }
    _G.GetLootSourceInfo = function(i)
        if i == 1 then return "Creature-1", 12 end
        if i == 2 then return "Creature-1", 3 end
        return "Creature-2", 1
    end
    fire("LOOT_READY", true)
    money = money + 12
    fire("PLAYER_MONEY")
    fire("CHAT_MSG_MONEY", "You loot 12 Copper")
    fire("LOOT_READY", false)
    fire("LOOT_CLOSED")
    local farea = areas["farm:Darkshore"]
    eq(farea.attempts, 2, "two loot sources count two attempts")
    eq(farm.attempts, 2)
    eq(farea.items[2589].count, 4); eq(farea.items[2589].drops, 2, "both corpses dropped cloth")
    eq(farea.gold, 12, "gold gained while looting"); eq(farm.gold, 12)
    eq(farea.items[0], nil, "money slots are not items")
    fire("CHAT_MSG_MONEY", "Your share of the loot is 1 Silver, 5 Copper.")
    eq(farm.gold, 117, "a group share without a loot window counts"); eq(farea.gold, 117)
    money = money + 500
    fire("PLAYER_MONEY")
    eq(farm.gold, 117, "a vendor sale is not counted")
    fire("CHAT_MSG_MONEY", "Bob loots 3 Gold.")
    eq(farm.gold, 117, "another player's loot is not counted")
    _G.issecretvalue = function() return true end
    fire("CHAT_MSG_MONEY", "You loot 1 Gold")
    _G.issecretvalue = nil
    eq(farm.gold, 117, "secret money text is skipped")

    _G.GetLootSourceInfo = nil
    loot.slots = { { id = 2589, name = "Linen Cloth", quality = 1, qty = 1 } }
    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    eq(farea.attempts, 3, "one attempt per window without source info")

    now = now + 4
    loot.fishing = true
    loot.slots = { { id = 6289, name = "Raw Longjaw Mud Snapper", quality = 1, qty = 1 } }
    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    eq(FT.Current(), farm, "fished loot while farming keeps farming")
    eq(farea.items[6289], nil, "fished loot never counts for farming")
    eq(area.items[6289].count, 2, "nor for fishing")
    eq(farea.attempts, 3)
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 7620)
    eq(FT.Current(), farm, "a Fishing cast while farming is ignored")

    now = now + 5
    SlashCmdList.KLH("farm")
    eq(FT.Current(), nil, "/klh farm while farming stops it")
    eq(farea.seconds, 9, "farming seconds merged")
    eq(watcher.shown, false)
    loot.fishing = false
    loot.slots = { { id = 2589, name = "Linen Cloth", quality = 1, qty = 1 } }
    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    eq(farea.attempts, 3, "no loot counts outside a session")

    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 999001)
    fish = FT.Current()
    ok(fish and fish.kind == "fish", "the spellbook's Fishing spell starts fishing")
    fire("LOOT_READY")
    fire("CHAT_MSG_MONEY", "You loot 5 Copper")
    fire("LOOT_CLOSED")
    eq(fish.items[2589], nil, "fishing ignores other loot")
    eq(fish.gold, 0, "fishing ignores gold")
    eq(area.items[2589], nil); eq(area.gold or 0, 0)
    eq(farea.attempts, 3, "other loot while fishing does not count for farming")
    tickers[#tickers].fn()
    for _, fs in ipairs(watcher.texts) do
        ok(not (fs.shown and fs.text and fs.text:find("Gold:")), "fishing shows no gold row")
    end

    printed = nil
    SlashCmdList.KLH("farm")
    eq(FT.Current(), fish, "/klh farm while fishing keeps fishing")
    ok(printed and printed:find("Farm Tracker: a fishing session is running; stop it first %(the stop button on the watcher%)%."),
        "explains why: " .. tostring(printed))
    spec.launcher.onClick()
    eq(FT.Current(), fish, "the launcher while fishing keeps fishing")
    FT.Stop()
    eq(FT.Current(), nil, "stop ends fishing")

    spec.launcher.onClick()
    ok(FT.Current() and FT.Current().kind == "farm", "launcher starts farming")
    eq(FT.Current().attempts, 0, "a new session starts empty")
    eq(areas["farm:Darkshore"].attempts, 3, "area keeps its history")
    spec.launcher.onClick()
    eq(FT.Current(), nil, "launcher again stops farming")
    spec.launcher.onClick()

    local args = spec.options(ns.GetSettings("FarmTracker"))
    eq(args.fishIdleMinutes.min, 1); eq(args.fishIdleMinutes.max, 60); eq(args.fishIdleMinutes.step, 1)
    args.fishIdleMinutes.set(nil, 2)
    eq(args.fishIdleMinutes.get(), 2)
    ok(args.resetArea.confirm, "reset asks first")
    eq(args.resetArea.disabled(), false)
    args.resetArea.func()
    eq(areas["farm:Darkshore"].attempts or 0, 0, "reset clears the area")
    eq(next(areas["farm:Darkshore"].items or {}), nil)
    ok(areas["fish:Darkshore:Auberdine"].items[6289] ~= nil, "other areas untouched")

    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    eq(FT.Current().attempts, 1)
    now = now + 7
    zone = "Ashenvale"
    fire("ZONE_CHANGED_NEW_AREA")
    local moved = FT.Current()
    ok(moved and moved.kind == "farm" and moved.areaKey == "farm:Ashenvale", "a zone change restarts farming there")
    eq(moved.attempts, 0, "the new session starts empty")
    eq(areas["farm:Darkshore"].seconds, 7, "old area keeps its seconds")
    eq(areas["farm:Darkshore"].attempts, 1)
    now = now + 3
    fire("PLAYER_LOGOUT")
    eq(areas["farm:Ashenvale"].seconds, 3, "logout merges seconds")
    now = now + 2
    fire("PLAYER_LOGOUT")
    eq(areas["farm:Ashenvale"].seconds, 5, "no double counting after a merge")

    _G.issecretvalue = function() return true end
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 131474)
    eq(FT.Current().kind, "farm", "secret spell IDs are ignored")
    _G.issecretvalue = nil

    watcher.scripts.OnDragStop(watcher)
    local point = ns.GetSettings("Watcher").point
    eq(point.point, "TOPLEFT"); eq(point.x, 120); eq(point.y, 700)

    local stop = find(frames, nil, nil, function(f) return f.kind == "Button" and f.parent == watcher end)
    ok(stop ~= nil, "stop button exists")
    stop.scripts.OnClick(stop)
    eq(FT.Current(), nil, "stop button ends the session")
    eq(args.resetArea.disabled(), true, "reset disabled without a session")

    local function active()
        local n = 0
        for _, t in ipairs(tickers) do if not t.cancelled then n = n + 1 end end
        return n
    end

    local reads = 0
    local realCount = _G.GetNumLootItems
    _G.GetNumLootItems = function() reads = reads + 1; return realCount() end
    loot.fishing = false
    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    eq(reads, 0, "loot without a session is never read")
    _G.GetNumLootItems = realCount

    fire("SPELLS_CHANGED")
    _G.C_SpellBook.GetSpellBookItemType = function(i) if i == 1 then return 1, 0, 999002 end end
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 999002)
    ok(FT.Current() and FT.Current().kind == "fish", "the spellbook ID is looked up again after SPELLS_CHANGED")
    local before = notified
    FT.Stop()
    ok(notified > before, "a session end updates the options")

    SlashCmdList.KLH("farm")
    farm = FT.Current()
    local aarea = areas["farm:Ashenvale"]
    local baseAttempts = aarea.attempts
    loot.slots = { { type = 2, name = "5 Copper" },
        { id = 2589, name = "Linen Cloth", quality = 1, qty = 2 },
        { type = 2, name = "3 Copper" } }
    _G.GetLootSourceInfo = function(i)
        if i == 3 then return "Creature-B", 3 end
        return "Creature-A", 1
    end
    fire("LOOT_READY")
    fire("CHAT_MSG_MONEY", "You loot 5 Copper")
    money = money + 8
    fire("PLAYER_MONEY")
    fire("CHAT_MSG_MONEY", "You loot 3 Copper")
    fire("LOOT_CLOSED")
    eq(farm.attempts, 2, "two corpses, two attempts")
    eq(farm.gold, 8, "each coin message credits once, nothing again on money or close")
    tickers[#tickers].fn()
    eq(rowText("Linen Cloth"), "|cffffffffLinen Cloth|r(2 : 50.0%, 2 : 50.0%)", "farm drop % per source")

    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    eq(farm.attempts, 2, "a re-opened corpse adds no attempt")
    eq(farm.items[2589].count, 2, "nor items")
    eq(aarea.attempts, baseAttempts + 2)

    loot.slots = { { id = 2589, name = "Linen Cloth", quality = 1, qty = 1 } }
    _G.GetLootSourceInfo = function() return "Item-0-0-1", 1 end
    fire("LOOT_READY")
    fire("CHAT_MSG_MONEY", "You loot 10 Copper")
    fire("LOOT_CLOSED")
    eq(farm.attempts, 2, "loot from a bag item never counts")
    eq(farm.items[2589].count, 2); eq(farm.gold, 8, "nor its gold")

    _G.GetLootSourceInfo = nil
    fire("LOOT_READY")
    eq(farm.attempts, 3)
    fire("LOOT_OPENED", false, true)
    fire("CHAT_MSG_MONEY", "You loot 4 Copper")
    fire("LOOT_CLOSED")
    eq(farm.attempts, 2, "isFromItem undoes the window")
    eq(farm.items[2589].count, 2); eq(aarea.items[2589].count, 2); eq(farm.gold, 8)
    fire("LOOT_OPENED", false, true)
    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    eq(farm.attempts, 2, "isFromItem before LOOT_READY skips the window")

    _G.GetLootSourceInfo = function() return "Creature-C", 1 end
    fire("LOOT_READY")
    zone = "Felwood"
    fire("ZONE_CHANGED_NEW_AREA")
    local felwood = FT.Current()
    ok(felwood ~= farm and felwood.areaKey == "farm:Felwood", "zone change mid-loot restarts farming")
    eq(active(), 1, "one ticker after a zone restart")
    fire("CHAT_MSG_MONEY", "You loot 20 Copper")
    fire("LOOT_CLOSED")
    eq(farm.gold, 8, "gold goes to the running session's current area")
    eq(aarea.gold, 8)
    eq(felwood.gold, 20); eq(areas["farm:Felwood"].gold, 20)
    FT.Stop()

    loot.fishing = true
    _G.GetLootSourceInfo = function() return "GameObject-Pool", 1 end
    loot.slots = { { id = 6289, name = "Raw Longjaw Mud Snapper", quality = 1, qty = 1 } }
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 131476)
    fish = FT.Current()
    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    eq(fish.items[6289].count, 2, "a fishing pool's GUID is not deduplicated")
    fire("CHAT_MSG_MONEY", "Your share of the loot is 9 Silver.")
    eq(fish.gold, 0, "fishing never counts gold")
    fire("LOOT_READY")
    args.resetArea.func()
    fire("LOOT_OPENED", false, true)
    fire("LOOT_CLOSED")
    eq(areas["fish:Felwood:Auberdine"].attempts, 0, "late item classification cannot undo reset area")
    local fresh = FT.Current()
    ok(fresh and fresh.kind == "fish" and fresh.areaKey == "fish:Felwood:Auberdine", "reset restarts the fishing session")
    eq(next(areas["fish:Felwood:Auberdine"].items), nil, "reset clears the fishing area")
    eq(active(), 1, "one ticker after a reset")
    local resetAll = args.resetAllAreas
    ok(resetAll and resetAll.confirm == true and resetAll.confirmText, "reset all requires confirmation")
    local global = ns.GetDB().global
    global.FarmTracker.unrelated = "keep"
    global.unrelated = "keep"
    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    local beforeCancel = areas["fish:Felwood:Auberdine"]
    local function respondToConfirm(accepted)
        if not resetAll.confirm or accepted then resetAll.func() end
    end
    respondToConfirm(false)
    eq(areas["fish:Felwood:Auberdine"], beforeCancel, "cancel leaves area history unchanged")
    eq(beforeCancel.items[6289].count, 1, "cancel preserves recorded loot")
    eq(FT.Current(), fresh, "cancel leaves session unchanged")
    fire("LOOT_READY")
    respondToConfirm(true)
    fire("LOOT_OPENED", false, true)
    fire("LOOT_CLOSED")
    eq(areas["fish:Felwood:Auberdine"].attempts, 0, "late item classification cannot undo reset all")
    local restarted = FT.Current()
    ok(restarted and restarted ~= fresh and restarted.kind == fresh.kind and restarted.areaKey == fresh.areaKey,
        "reset all restarts the active session in the same area")
    eq(next(areas["fish:Felwood:Auberdine"].items), nil)
    for key in pairs(areas) do eq(key, restarted.areaKey, "only the new active area remains") end
    eq(active(), 1, "reset all keeps one ticker")
    eq(global.FarmTracker.unrelated, "keep")
    eq(global.unrelated, "keep")
    fire("LOOT_READY")
    fire("LOOT_CLOSED")
    eq(areas["fish:Felwood:Auberdine"].attempts, 1, "subsequent loot records after reset")
    FT.Stop()
    resetAll.func()
    eq(next(areas), nil, "reset all without a session clears every area")
    eq(FT.Current(), nil, "reset all does not start a session")
    eq(active(), 0, "reset all without a session leaves ticker stopped")
    loot.fishing = false
    _G.GetLootSourceInfo = nil
    FT.ToggleFarming()
    ok(shownText():find("Farming - Felwood", 1, true), "farming header uses zone")
    local paused = FT.Current()
    now = now + 10
    FT.TogglePause()
    now = now + 30
    fire("CHAT_MSG_MONEY", "You loot 1 Gold")
    eq(paused.gold, 0, "paused money ignored")
    FT.TogglePause()
    now = now + 5
    FT.Stop()
    eq(areas[paused.areaKey].seconds, 15, "paused time excluded")
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 7620)
    _G.ERR_FISH_ESCAPED = "Escaped locally"
    fire("UI_INFO_MESSAGE", 0, "Escaped locally")
    fire("UI_ERROR_MESSAGE", 0, "Escaped locally")
    eq(FT.Current().failed, 1, "one failure per cast")
    local fishSession = FT.Current()
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 7620)
    fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "cast", 7620)
    now = now + 3
    fire("UI_ERROR_MESSAGE", 0, "Escaped locally")
    eq(fishSession.failed, 1, "late failure ignored")
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 7620)
    FT.TogglePause()
    fire("UI_INFO_MESSAGE", 0, "Escaped locally")
    eq(fishSession.failed, 1, "paused failure ignored")
    FT.TogglePause()
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 7620)
    _G.ERR_FISH_NOT_HOOKED = "Localized failure"
    fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "cast", 7620)
    fire("UI_ERROR_MESSAGE", 0, "Localized failure")
    eq(fishSession.failed, 2, "localized post-stop failure counted")
    eq(areas[fishSession.areaKey].failed, 2, "area failures accumulated")
    FT.Stop()

    do
        FT.ResetAllAreas()
        loot.fishing = false
        SlashCmdList.KLH("farm")
        local s = FT.Current()
        local function Window(guid, slots, cleared, late)
            loot.slots = slots
            _G.GetLootSourceInfo = function(i) return guid, slots[i].qty or 1 end
            fire("LOOT_READY")
            if late then fire("LOOT_CLOSED") end
            for i = 1, cleared or #slots do fire("LOOT_SLOT_CLEARED", i) end
            if not late then fire("LOOT_CLOSED") end
        end
        local function Ore(n) return { id = 10620, name = "Thorium Ore", quality = 1, qty = n } end
        Window("GameObject-Vein", { Ore(2) })
        eq(s.items[10620].count, 2)
        Window("GameObject-Vein", { Ore(2), { id = 12363, name = "Arcane Crystal", quality = 2, qty = 1 } })
        eq(s.items[10620].count, 4, "a second hit on the same vein counts")
        eq(s.items[12363].count, 1, "and what only it gave")
        eq(s.attempts, 1, "one vein is one source")
        eq(s.items[10620].drops, 1, "that dropped ore once"); eq(s.items[12363].drops, 1)
        Window("GameObject-Vein", { Ore(3) }, 0)
        eq(s.items[10620].count, 7)
        Window("GameObject-Vein", { Ore(3) })
        eq(s.items[10620].count, 7, "ore left behind with full bags is not counted twice")
        Window("GameObject-Vein", { Ore(1) }, nil, true)
        Window("GameObject-Vein", { Ore(1) })
        eq(s.items[10620].count, 9, "a slot cleared just after the window closed was taken")

        Window("Creature-Beast", { { id = 2589, name = "Linen Cloth", quality = 1, qty = 1 } })
        Window("Creature-Beast", { { id = 8170, name = "Rugged Leather", quality = 1, qty = 2 } })
        eq(s.items[8170].count, 2, "skinning a looted corpse counts"); eq(s.attempts, 2)
        Window("GameObject-Herb", { { id = 13464, name = "Golden Sansam", quality = 1, qty = 3 } })
        eq(s.items[13464].count, 3, "a herb counts"); eq(s.attempts, 3)
        eq(areas[s.areaKey].items[10620].count, 9, "the area history agrees")
    end

    do
        local s = FT.Current()
        local function Pay(copper) money = money + copper; fire("PLAYER_MONEY") end
        local function Visit(fn) fire("MERCHANT_SHOW"); fn(); fire("MERCHANT_CLOSED"); now = now + 2; for _, t in ipairs(timers) do t.fn() end; timers = {} end
        s.gold = 0
        Visit(function() Pay(300); Pay(200) end)
        eq(s.gold, 500, "sales count"); eq(areas[s.areaKey].gold, 500)
        eq(events.events.PLAYER_MONEY, nil, "money is only watched at a merchant")
        Visit(function() Pay(-400) end)
        eq(s.gold, 500, "a purchase takes nothing away")
        repairCost = 100
        Visit(function() hooks.RepairAllItems(false); Pay(250); Pay(-100) end)
        eq(s.gold, 750, "a repair billed on its own")
        Visit(function() hooks.RepairAllItems(false); Pay(150) end)
        eq(s.gold, 1000, "a repair hidden in the same change as a sale")
        Visit(function() hooks.RepairAllItems(false); Pay(-60) end)
        eq(s.gold, 1040, "also when the repair was the larger part")
        Visit(function() hooks.RepairAllItems(false); Pay(-100) end)
        eq(s.gold, 1040, "a repair alone")
        Visit(function() hooks.RepairAllItems(true); Pay(20) end)
        eq(s.gold, 1060, "a guild repair hides nothing")
        buyback[1] = 30
        Visit(function() Pay(30); hooks.BuybackItem(1); Pay(-30) end)
        eq(s.gold, 1060, "an item bought back was not sold")
        Visit(function() hooks.BuybackItem(1); Pay(-30) end)
        eq(s.gold, 1060, "one sold on an earlier visit changes nothing")
        Visit(function() fire("CHAT_MSG_MONEY", "Your share of the loot is 7 Copper."); Pay(7) end)
        eq(s.gold, 1067, "a loot share at the merchant counts once")
        s.gold = 1000
        Visit(function() hooks.RepairAllItems(false); Pay(-130); Pay(20) end)
        eq(s.gold, 1020, "a repair billed together with a purchase is not added to a later sale")
        Visit(function() Pay(30); hooks.BuybackItem(1); Pay(-50) end)
        eq(s.gold, 1020, "nor does a purchase hide an item bought back")
        s.gold = 1067
        FT.TogglePause()
        Visit(function() Pay(500) end)
        FT.TogglePause()
        Visit(function() Pay(5) end)
        eq(s.gold, 1072, "nothing while paused, and it is not caught up later")
        FT.Stop()
        Visit(function() Pay(500) end)
        eq(FT.Current(), nil, "a sale starts no session")
    end

    do
        FT.ResetAllAreas()
        ok(args.keepZones and args.keepZones.type == "toggle", "zone option")
        eq(args.keepZones.get(), false, "off by default")
        args.keepZones.set(nil, true)
        eq(args.keepZones.get(), true)
        zone, subzone = "Azshara", "Shore"
        SlashCmdList.KLH("farm")
        local s = FT.Current()
        local function Take(guid, n)
            loot.slots = { { id = 14047, name = "Runecloth", quality = 1, qty = n } }
            _G.GetLootSourceInfo = function() return guid, n end
            fire("LOOT_READY"); fire("LOOT_SLOT_CLEARED", 1); fire("LOOT_CLOSED")
        end
        Take("Creature-Z1", 2)
        now = now + 10
        zone = ""
        fire("ZONE_CHANGED_NEW_AREA")
        eq(s.areaKey, "farm:Azshara", "no zone name yet while loading")
        zone = "Winterspring"
        fire("ZONE_CHANGED_NEW_AREA")
        eq(FT.Current(), s, "the session goes on in another zone")
        eq(s.items[14047].count, 2, "and keeps its loot")
        ok(shownText():find("Farming - Winterspring", 1, true), "the title follows")
        ok(shownText():find("Runecloth", 1, true), "rows stay on screen")
        Take("Creature-Z2", 3)
        now = now + 5
        eq(rowText("Runecloth"), "|cffffffffRunecloth|r(5 : 100.0%, 5 : 100.0%)", "all-time covers the zones visited")
        eq(areas["farm:Azshara"].items[14047].count, 2, "each zone keeps its own history")
        eq(areas["farm:Winterspring"].items[14047].count, 3)
        FT.TogglePause()
        zone = "Felwood"
        fire("ZONE_CHANGED_NEW_AREA")
        eq(FT.Current(), s, "a paused session survives too")
        now = now + 50
        FT.TogglePause()
        now = now + 1
        FT.Stop()
        eq(areas["farm:Azshara"].seconds, 10); eq(areas["farm:Winterspring"].seconds, 5); eq(areas["farm:Felwood"].seconds, 1)

        fire("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 7620)
        local f = FT.Current()
        subzone = "Far Shore"
        fire("ZONE_CHANGED")
        tickers[#tickers].fn()
        eq(FT.Current(), f, "fishing goes on at another shore")
        subzone = "Third Shore"
        fire("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 7620)
        eq(FT.Current(), f, "also when the cast comes before the zone event"); eq(f.areaKey, "fish:Felwood:Third Shore")
        now = now + 3600
        tickers[#tickers].fn()
        eq(FT.Current(), nil, "idle still ends it")
        args.keepZones.set(nil, false)
        FT.ResetAllAreas()
        _G.GetLootSourceInfo, subzone = nil, "Auberdine"
    end

    do
        local EVENT = "fish:Stranglethorn Vale:Fishing Extravaganza"
        local clock, map = { weekday = 1, hour = 13, minute = 59 }, 1434
        _G.C_DateAndTime = { GetCurrentCalendarTime = function() return clock end }
        _G.C_Map = { GetBestMapForUnit = function() return map end }
        local function Cast(id) fire("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", id or 18248) end
        local function Tick() tickers[#tickers].fn() end
        zone, subzone = "Stranglethorn Vale", "The Savage Coast"
        Cast()
        eq(FT.Current().areaKey, "fish:Stranglethorn Vale:The Savage Coast", "before the start it is ordinary fishing")
        clock.hour = 14
        Tick()
        eq(FT.Current(), nil, "the start closes the ordinary session")
        SlashCmdList.KLH("farm")
        local farming = FT.Current()
        Cast(133)
        eq(FT.Current(), farming, "another spell leaves farming alone")
        Cast()
        local s = FT.Current()
        eq(s.kind, "fish", "a cast at the event takes over from farming"); eq(s.areaKey, EVENT)
        ok(shownText():find("Fishing Extravaganza", 1, true), "the title names the event")
        subzone = "Southern Savage Coast"
        fire("ZONE_CHANGED")
        now = now + 3000
        Tick()
        eq(FT.Current(), s, "neither the next shore nor a long walk ends it")
        FT.TogglePause()
        Cast()
        eq(FT.Current(), s, "a pause is kept"); eq(s.paused, true)
        FT.TogglePause()
        clock.hour = 16
        Tick()
        eq(FT.Current(), nil, "it ends with the event")
        ok(areas[EVENT].seconds >= 3000, "with a history of its own")
        clock.hour = 15
        Cast()
        eq(FT.Current().areaKey, EVENT)
        zone, map = "Duskwood", 1431
        fire("ZONE_CHANGED_NEW_AREA")
        eq(FT.Current(), nil, "leaving the zone ends it")
        zone, map = "Northern Stranglethorn", 50
        Cast(131474)
        s = FT.Current()
        eq(s.areaKey, EVENT, "retail has the contest too")
        zone, map = "The Cape of Stranglethorn", 210
        fire("ZONE_CHANGED_NEW_AREA")
        Tick()
        eq(FT.Current(), s, "one session for both halves of the coast")
        FT.Stop()
        zone, map, clock.weekday = "Stranglethorn Vale", 1434, 2
        Cast()
        eq(FT.Current().areaKey, "fish:Stranglethorn Vale:Southern Savage Coast", "not on a Monday")
        FT.Stop()
        clock.weekday = 1
        args.keepZones.set(nil, true)
        Cast()
        s = FT.Current()
        clock.hour = 16
        now = now + 60
        Tick()
        eq(FT.Current(), s, "kept going, the idle limit counts again")
        now = now + 3600
        Tick()
        eq(FT.Current(), nil)
        args.keepZones.set(nil, false)
        FT.ResetAllAreas()
        _G.C_DateAndTime, _G.C_Map, zone, subzone = nil, nil, "Felwood", "Auberdine"
    end

    local W = ns.UI.Watcher
    local rep = { label = "Reputation", pauseDetail = "", stopDetail = "", on = true }
    function rep.title() return "Reputation" end
    function rep.view() return { summary = {}, rows = {} } end
    function rep.running() return rep.on end
    function rep.paused() return false end
    function rep.pause() end
    function rep.stop() rep.on = false end
    W.RegisterMode("rep", rep)
    zone = "Darkshore"
    SlashCmdList.KLH("farm")
    eq(W.Shown(), "farm", "a farming start the user asks for shows farming")
    W.Started("rep")
    eq(W.Shown(), "rep")
    local farmBefore = FT.Current()
    zone = "Ashenvale"
    fire("ZONE_CHANGED_NEW_AREA")
    ok(FT.Current() ~= farmBefore and FT.Current().areaKey == "farm:Ashenvale", "the zone change restarts farming")
    eq(W.Shown(), "rep", "an automatic farm restart keeps the shown mode")
    args.resetArea.func()
    eq(W.Shown(), "rep", "a reset restart keeps the shown mode")
    args.resetAllAreas.func()
    eq(W.Shown(), "rep", "a reset-all restart keeps the shown mode")
    rep.on = false
    W.Refresh()
    eq(W.Shown(), "farm", "the stopped rep mode hands over to farming")
    FT.Stop()
    eq(W.Shown(), nil)

    FT.ToggleFarming()
    local titleButton = FT.Watcher().titleButton
    ok(titleButton and titleButton.shown, "the farm title is a button")
    local hubCalls, priorHub = {}, ns.Hub
    ns.Hub = { Open = function(section, target) hubCalls[#hubCalls + 1] = { section, target }; return true end }
    titleButton.scripts.OnClick(titleButton, "LeftButton")
    titleButton.scripts.OnClick(titleButton, "RightButton")
    eq(#hubCalls, 2, "title opens Tracking: a left and a right click each open the hub")
    for i = 1, 2 do eq(hubCalls[i][1], "helpers"); eq(hubCalls[i][2], nil) end
    ns.Hub = nil
    titleButton.scripts.OnClick(titleButton, "LeftButton")
    eq(#hubCalls, 2, "without the hub the click does nothing")
    ns.Hub = priorHub
    FT.Stop()
    local hub = spec.hub
    setfenv(assert(loadfile(".tools/tests/hub_contract_guard.lua")), getfenv(1))()(hub)
    local function State() local text, color = hub.helper.state(); return text, color end
    if FT.Current() then FT.Stop() end
    eq(State(), nil, "hub: no state without a session")
    eq(hub.helper.running(), false, "hub: not running")
    eq(hub.running(), nil, "hub: no running entry")
    local refreshed = 0
    ns.Hub = { Refresh = function() refreshed = refreshed + 1 end }
    local function Changes(fn, msg)
        local was = refreshed
        fn()
        ok(refreshed > was, msg)
    end
    Changes(function() hub.helper.toggle() end, "hub: refreshed on start")
    ok(FT.Current() and FT.Current().kind == "farm", "hub: toggle starts farming")
    local text, color = State()
    eq(text, "Farming"); eq(color, "green")
    eq(hub.helper.running(), true)
    local entry = hub.running()
    eq(entry.text, "Farming"); eq(entry.section, "helpers"); eq(entry.icon, "hubFarming")
    eq(entry.detail, "0 items", "hub: nothing looted yet")
    eq(spec.hub.helper.hint, "Starts when you fish. Press Start to farm.")
    loot.fishing, loot.slots = false, { { id = 2589, name = "Linen Cloth", quality = 1, qty = 1 } }
    Changes(function() fire("LOOT_READY"); fire("LOOT_CLOSED") end, "hub: refreshed when a loot window counts")
    eq(hub.running().detail, "1 item", "hub: the count in the session, singular")
    loot.slots = { { id = 2589, name = "Linen Cloth", quality = 1, qty = 2 } }
    fire("LOOT_READY"); fire("LOOT_CLOSED")
    eq(hub.running().detail, "3 items")
    Changes(function() FT.TogglePause() end, "hub: refreshed on pause")
    text, color = State()
    eq(text, "Paused"); eq(color, "grey")
    eq(hub.running().text, "Farming"); eq(hub.running().detail, "Paused")
    Changes(function() FT.TogglePause() end, "hub: refreshed on resume")
    Changes(function() hub.helper.toggle() end, "hub: refreshed on stop")
    eq(FT.Current(), nil, "hub: toggle stops farming")
    fire("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 131474)
    ok(FT.Current() and FT.Current().kind == "fish", "hub: a cast starts fishing")
    text, color = State()
    eq(text, "Fishing"); eq(color, "green")
    eq(hub.running().text, "Fishing", "hub: the running entry follows the kind")
    eq(hub.running().detail, "0 catches"); eq(hub.running().icon, "hubFishing")
    loot.fishing, loot.slots = true, { { id = 6289, name = "Raw Longjaw Mud Snapper", quality = 1, qty = 1 } }
    Changes(function() fire("LOOT_READY"); fire("LOOT_CLOSED") end, "hub: refreshed on a catch")
    eq(hub.running().detail, "1 catch", "hub: singular")
    fire("LOOT_READY"); fire("LOOT_CLOSED")
    eq(hub.running().detail, "2 catches")
    FT.TogglePause()
    eq(hub.running().text, "Fishing"); eq(hub.running().detail, "Paused")
    FT.TogglePause()
    printed = nil
    hub.helper.toggle()
    eq(FT.Current(), nil, "hub: toggle stops a fishing session")
    eq(printed, nil, "hub: no stop-it-first message")
    ns.Hub = nil
    ok(spec.help:find("Tracking page", 1, true), "help names the Tracking page")
end)

for _, k in ipairs(names) do _G[k] = saved[k] end
if not good then error(problem, 0) end
