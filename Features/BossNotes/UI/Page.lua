local _, ns = ...
local UI = ns.UI
local BN = ns.BossNotes

local Find, First = ns.BossNotesLogic.Lookup, ns.BossNotesLogic.First

local DROPDOWN_W, TOOL, TOOL_ICON, INSET = 220, 20, 16, 8
local PLACEHOLDER = "Write your note for this boss. Shift-click or drag an ability or item to add it."

local function Default(raids)
    local current = BN.Current()
    return Find(raids, current and current.boss.id) or Find(raids, BN.Char().selected) or First(raids)
end

-- An old retail raid leaves BN.Raids with its last note; the raid on screen stays choosable.
local function Listed(owner)
    local raids = owner.raids
    local shown = owner.found and owner.found.raid
    if not shown or Find(raids, owner.found.boss.id) then return raids end
    local list = { unpack(raids) }
    list[#list + 1] = shown
    return list
end

local function Noted(raid)
    local count = 0
    for _, boss in ipairs(raid.bosses) do
        if BN.HasNote(boss.id) then count = count + 1 end
    end
    return count
end

local function NoteIcon()
    return "|T" .. UI.Textures.Asset("hubBossNotes") .. ":14|t"
end

local function RaidChoices(owner)
    local out = {}
    for _, raid in ipairs(Listed(owner)) do
        local count = Noted(raid)
        out[#out + 1] = { key = raid.map, text = raid.name, button = raid.name, right = count > 0 and UI.FormatNumber(count) .. " " .. NoteIcon() or "" }
    end
    return out
end

local function BossChoices(owner)
    local out, wing = {}, nil
    for _, boss in ipairs(owner.found and owner.found.raid.bosses or {}) do
        if wing and boss.wing ~= wing then out[#out + 1] = { divider = true } end
        wing = boss.wing
        out[#out + 1] = { key = boss.id, text = boss.name, button = boss.name, right = BN.HasNote(boss.id) and NoteIcon() or "" }
    end
    return out
end

local function WindowTool(owner)
    if BN.InRaid() then
        local reason = BN.Window.Reason()
        return "Show window", reason or "Opens the note window for this raid.", reason == nil
    elseif BN.Preview() then
        return "End preview", BN.Window.Locked() and "Hides the window. It is locked while you are in combat."
            or "Hides the window. Drag its title bar to move it, its bottom right corner to resize it.", true
    elseif not owner.found then
        return "Preview window", "No raid bosses to show.", false
    end
    return "Preview window", "Shows the raid window with this note, so you can move it to its place.", true
end

local function ClickWindowTool(owner)
    if BN.Preview() then
        BN.StopPreview()
    elseif BN.InRaid() then
        BN.ShowWindow()
    else
        BN.StartPreview(owner.found)
    end
end

local function DrawTools(owner)
    local _, _, active = WindowTool(owner)
    owner.preview:SetActive(active)
    owner.preview:SetPressed(BN.Preview() ~= nil)
    owner.reset:SetShown(BN.Window.IsShown())
end

local function Draw(owner, raids)
    owner.raids = raids
    local found, noted, total = owner.found, 0, 0
    for _, raid in ipairs(Listed(owner)) do
        noted, total = noted + Noted(raid), total + #raid.bosses
    end
    owner.band:SetSummary(("%s of %s bosses have a note"):format(UI.FormatNumber(noted), UI.FormatNumber(total)))
    owner.band.raid:SetState(found and found.raid.map)
    owner.band.boss:SetState(found and found.boss.id)
    DrawTools(owner)
end

local function Select(owner, found, raids)
    owner.empty:SetShown(not found)
    owner.note.body:SetShown(found ~= nil)
    local before = owner.found and owner.found.boss.id
    owner.found = found
    if found then
        local id, note = found.boss.id, BN.Note(found.boss.id)
        if before ~= id or owner.text:GetText() ~= note then owner.text:SetText(note) end
        BN.Char().selected = id
        BN.PreviewBoss(found)
    end
    Draw(owner, raids)
end

local function PickRaid(owner, map)
    if owner.found and owner.found.raid.map == map then return end
    for _, raid in ipairs(Listed(owner)) do
        if raid.map == map then
            local current = BN.Current()
            return Select(owner, Find({ raid }, current and current.boss.id) or First({ raid }), owner.raids)
        end
    end
end

local function PickBoss(owner, id)
    if not owner.found or owner.found.boss.id == id then return end
    Select(owner, Find({ owner.found.raid }, id), owner.raids)
end

local function Show(owner, target)
    local raids = BN.Raids()
    local wanted = Find(raids, target and target.encounter)
    local kept = owner.open and #raids > 0 and owner.found
    owner.open = true
    if kept and not wanted then return Draw(owner, raids) end
    Select(owner, wanted or Default(raids), raids)
end

local function Refresh(owner)
    local preview = BN.Preview()
    if preview and owner.found and preview.boss.id ~= owner.found.boss.id then return Select(owner, preview, BN.Raids()) end
    if owner.found then Draw(owner, BN.Raids()) else Show(owner) end
end

local function Type(owner, text)
    local id = owner.found.boss.id
    owner.skipDraw = BN.HasNote(id) == (ns.Trim(text) ~= "")
    ns.Hub.Call(BN.SetNote, id, text)
    owner.skipDraw = nil
end

local function BuildNote(owner)
    local G, L = UI.Grid, UI.Layout
    local note = CreateFrame("Frame", nil, owner)
    note.gridName = "note"
    G.Place(note, owner, 0, G.COLS, 0, G.TRACKS)
    note.body = CreateFrame("Frame", nil, note)
    note.body:SetSize(note:GetWidth(), note:GetHeight())
    note.body:SetPoint("TOPLEFT", note, "TOPLEFT", 0, 0)
    owner.note = note
    owner.text = UI.TextArea(note.body, note:GetWidth(), note:GetHeight(), {
        placeholder = PLACEHOLDER, foot = TOOL + INSET, onChange = function(text) Type(owner, text) end })
    owner.text:SetPoint("TOPLEFT", note.body, "TOPLEFT", 0, 0)
    owner.insert = BN.InsertBar(owner.text)
    owner.insert:SetPoint("BOTTOMLEFT", owner.text, "BOTTOMLEFT", INSET, INSET)

    local function Tool(icon, tooltip, onClick)
        return UI.IconButton(owner.text, { icon = icon, size = TOOL, iconSize = TOOL_ICON, idleAlpha = UI.IDLE_ALPHA, tooltip = tooltip, onClick = onClick })
    end
    owner.preview = Tool("noteWindow", function()
        local text, detail = WindowTool(owner)
        return { { left = text, gold = true }, { left = detail, grey = true } }
    end, function() ClickWindowTool(owner) end)
    owner.preview:SetPoint("BOTTOMRIGHT", owner.text, "BOTTOMRIGHT", -INSET, INSET)
    owner.reset = Tool("reset", { { left = "Reset window", gold = true }, { left = "Puts the window back to its first place and size.", grey = true } },
        function() BN.Window.Reset() end)
    owner.reset:SetPoint("RIGHT", owner.preview, "LEFT", -L.ROW_GAP, 0)
    owner.reset:Hide()

    owner.empty = UI.EmptyState(note, note:GetWidth())
    owner.empty:SetPoint("CENTER", note, "CENTER", 0, 0)
    owner.empty:Set({ heading = "No raid bosses to show" })
    owner.empty:Hide()
end

local function Build(host, width, height)
    local owner = CreateFrame("Frame", nil, host)
    owner:SetAllPoints(host)
    owner:SetSize(width, height)
    owner.raids = {}
    owner:SetScript("OnHide", function() owner.open = nil end)
    owner.band = UI.TitleBand(owner)
    owner.band:SetTitle("Boss Notes")
    local same = {}
    owner.band.raid = UI.FilterButton(owner.band, { label = "Raid", arrow = true, group = same, min = DROPDOWN_W, max = DROPDOWN_W,
        choices = function() return RaidChoices(owner) end, onPick = function(map) PickRaid(owner, map) end })
    owner.band.boss = UI.FilterButton(owner.band, { label = "Boss", arrow = true, group = same, min = DROPDOWN_W, max = DROPDOWN_W,
        choices = function() return BossChoices(owner) end, onPick = function(id) PickBoss(owner, id) end })
    owner.band:SetActions({ owner.band.boss, owner.band.raid })
    BuildNote(owner)

    BN.OnChanged(function()
        if owner:IsVisible() and not owner.skipDraw then Refresh(owner) end
    end)
    return owner
end

BN.HubSection = {
    id = "bossnotes", group = "tools", order = 20, title = "Boss Notes", icon = "hubBossNotes",
    build = Build,
    show = Show,
    refresh = Refresh,
}
