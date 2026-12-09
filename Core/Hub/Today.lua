local _, ns = ...
local UI = ns.UI

local Today = {}
ns.HubToday = Today

local function Live()
    local list = {}
    for _, e in ipairs(ns.Hub.Entries()) do
        if ns.IsRunning(e.key) and not ns.EnableFailed(e.key) then list[#list + 1] = e end
    end
    return list
end

local function Compute()
    local ready = {}
    for _, e in ipairs(Live()) do
        local good, lines = ns.Hub.Call(e.hub.today)
        if good and type(lines) == "table" then
            for _, raw in ipairs(lines) do
                local line = ns.HubContract.Line(raw)
                if line then ready[#ready + 1] = line end
            end
        end
    end
    return ready
end

function Today.Ready()
    return ns.Hub.Memo("today.ready", Compute)
end

function Today.Collect()
    return Today.Ready(), ns.Hub.Running()
end

local TITLES = { ready = "Ready now", running = "Active" }
local NOTHING_RUNNING = "Nothing active."
local TICK, MINUTE = 1, 60

function Today.ResetText()
    local api = _G.C_DateAndTime
    local get = api and api.GetSecondsUntilDailyReset
    if not get then return nil end
    local seconds = ns.Plain.Number(get())
    if not seconds or seconds < 0 then return nil end
    return "Daily reset in " .. UI.Minutes(math.max(1, math.ceil(seconds / MINUTE)))
end

local function ResetFrame(page)
    local L = UI.Layout
    local f = CreateFrame("Frame", nil, page.band)
    f:SetHeight(L.SMALL_ICON)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("LEFT", f, "LEFT", 0, 0)
    if UI.Textures.Apply(f.icon, "upcoming") then
        f.icon:SetSize(UI.Textures.DrawDims("upcoming", L.SMALL_ICON))
        f.icon:SetDesaturated(true)
        f.icon:SetVertexColor(UI.Style.Color("grey"))
    else
        f.icon:Hide()
    end
    f.text = UI.Style.Text(f, "small", "grey")
    f.text:SetWordWrap(false)
    if f.icon:IsShown() then
        f.text:SetPoint("LEFT", f.icon, "RIGHT", L.ROW_GAP, 0)
    else
        f.text:SetPoint("LEFT", f, "LEFT", 0, 0)
    end
    return f
end

local function UpdateReset(page)
    local f, text = page.reset, Today.ResetText()
    page.resetElapsed = 0
    f:SetShown(text ~= nil)
    if text then
        f.text:SetText(text)
        local w = UI.TextWidth(f.text)
        f.text:SetWidth(w)
        f:SetWidth((f.icon:IsShown() and f.icon:GetWidth() + UI.Layout.ROW_GAP or 0) + w)
    end
    page.band:Layout()
end

local function Slots(running, ready)
    local function Tracks(n)
        return n == 0 and 1 or math.ceil((30 + n * 40) / 70)
    end
    local tracks = math.min(5, Tracks(running))
    return { { "running", { 0, 12, 0, tracks } }, { "ready", { 0, 12, tracks, math.min(6 - tracks, Tracks(ready)) } } }
end

local function Arrange(page, running, ready)
    local byName, list = {}, {}
    local slots = Slots(running, ready)
    page.gridTracks = slots[2][2][3] + slots[2][2][4]
    for _, s in ipairs(slots) do
        local name, slot = s[1], s[2]
        local panel = page.built[name]
        if not panel then
            panel = UI.Panel(page, { slot = slot, title = TITLES[name], scroll = true })
            panel.gridName = name
            page.built[name] = panel
        else
            panel:Place(unpack(slot))
        end
        panel:Show()
        byName[name], list[#list + 1] = panel, panel
    end
    page.panels, page.byName = list, byName
    return byName
end

local function FillRunning(page, panel, entries)
    Today.FillRunning(panel, entries)
    panel:SetEmpty(#panel.rows == 0 and { heading = NOTHING_RUNNING } or nil)
    page.runningCount = #entries
end

local function Draw(page)
    local ready, running = Today.Collect()
    local panels = Arrange(page, #running, #ready)
    UpdateReset(page)
    page.band:SetSummary(#ready > 0 and (#ready .. " ready now") or "Nothing ready", #running > 0 and (#running .. " active") or "nothing active")
    if #ready > 0 then
        Today.FillReady(panels.ready, ready)
        panels.ready:SetEmpty(nil)
    else
        panels.ready:Stack({})
        panels.ready:SetCount("0")
        panels.ready:SetEmpty({ heading = "Nothing ready." })
    end
    FillRunning(page, panels.running, running)
end

local function Tick(page, elapsed)
    page.resetElapsed = page.resetElapsed + (elapsed or 0)
    if page.resetElapsed >= MINUTE then
        page.resetElapsed = 0
        ns.Hub.Call(UpdateReset, page)
    end
    page.elapsed = page.elapsed + (elapsed or 0)
    if page.elapsed < TICK then return end
    page.elapsed = 0
    if page.runningCount == 0 then return end
    local good = ns.Hub.Call(ns.Hub.Pass, function()
        local entries = ns.Hub.Running()
        if #entries ~= page.runningCount then return ns.Hub.Refresh() end
        FillRunning(page, page.byName.running, entries)
    end)
    if not good then page.runningCount = 0 end
end

local function Build(host, width, height)
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host)
    page:SetSize(width, height)
    page.built, page.panels, page.byName = {}, {}, {}
    page.elapsed, page.runningCount, page.resetElapsed = 0, 0, 0
    page.band = UI.TitleBand(page)
    page.band:SetTitle("Dashboard")
    page.reset = ResetFrame(page)
    page.band:SetActions({ page.reset })
    page:SetScript("OnUpdate", Tick)
    page:SetScript("OnHide", function(self) self.elapsed = 0 end)
    return page
end

function Today.Count()
    local ready = Today.Ready()
    if #ready > 0 then return tostring(#ready), "white" end
end

Today.SECTION = {
    id = "today", group = "go", order = 10, title = "Dashboard", icon = "hubToday",
    build = Build,
    count = Today.Count,
    show = Draw,
    refresh = Draw,
}

ns.Hub.RegisterSection(Today.SECTION, nil)
