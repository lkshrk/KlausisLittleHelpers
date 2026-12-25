local _, ns = ...

local UI = ns.UI
local BN = ns.BossNotes
local W = {}
BN.Window = W

local WIDTH, TITLE_H, TOOL, GAP, PAD = 300, 26, 16, 4, 8
local MAX_NOTE_H = 240
local GRIP, EDGE = 16, 2
local BESIDE = 8
local MIN_W, MIN_H, MAX_W, MAX_H = 200, 80, 900, 800

local frame, shown, sizing, moving, combat

local function Shown()
    return BN.Preview() or BN.Current()
end

local function Step(delta)
    if BN.Preview() then BN.StepPreview(delta) else BN.Step(delta) end
end

local function Close()
    if BN.Preview() then BN.StopPreview() else BN.SetClosed(true) end
end

local function Tool(icon, tooltip, onClick)
    return UI.IconButton(frame.titleBar, { icon = icon, size = TOOL, iconSize = TOOL - 4, tooltip = tooltip, onClick = onClick })
end

local HIDDEN = {
    none = "No boss left in this raid.",
    empty = "This boss has no note yet.",
    fight = "Your settings hide it during a boss fight.",
}

--- Without a place of its own the preview starts beside the main window, and the raid window then opens there too.
local function ClearOfHub()
    local hub = ns.Hub.Frame()
    if ns.GetSettings("BossNotes").windowPoint or not (hub and hub:IsShown()) then return end
    local left, right, top, bottom = hub:GetLeft(), hub:GetRight(), hub:GetTop(), hub:GetBottom()
    local w, h = frame:GetSize()
    local x, y = frame:GetLeft(), frame:GetTop()
    if not (left and x) or x >= right or x + w <= left or y <= bottom or y - h >= top then return end
    if right + BESIDE + w <= UIParent:GetWidth() then
        x, y = right + BESIDE, top
    elseif left - BESIDE - w >= 0 then
        x, y = left - BESIDE - w, top
    elseif bottom - BESIDE - h >= 0 then
        x, y = right - w, bottom - BESIDE
    elseif top + BESIDE + h <= UIParent:GetHeight() then
        x, y = right - w, top + BESIDE + h
    else
        return
    end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    frame:FinishDrag()
end

local function Hidden()
    if BN.Preview() then return nil end
    local current = BN.Current()
    if not current then return "none" end
    if BN.IsClosed() then return "closed" end
    if current.note == "" and not current.stepped and BN.Setting("hideEmpty") then return "empty" end
    if BN.InFight() and BN.Setting("fight") == "hide" then return "fight" end
end

local function Locked()
    return combat and BN.Setting("combatLock")
end

local function BuildTitle()
    frame.prev = Tool("stepPrev", "Previous boss", function() Step(-1) end)
    frame.prev:SetPoint("LEFT", frame.titleBar, "LEFT", GAP, 0)
    frame.title:ClearAllPoints()
    frame.title:SetPoint("LEFT", frame.prev, "RIGHT", GAP, 0)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetWordWrap(false)
    frame.edit = Tool("noteEdit", "Edit note", function()
        local current = Shown()
        if current then ns.Hub.Open("bossnotes", { encounter = current.boss.id }) end
    end)
    frame.edit:SetPoint("RIGHT", frame.close, "LEFT", -GAP, 0)
    frame.next = Tool("stepNext", "Next boss", function() Step(1) end)
    frame.next:SetPoint("LEFT", frame.title, "RIGHT", GAP, 0)
    frame.titleBar:SetScript("OnEnter", function(self)
        local current = Shown()
        if current and UI.IsCut(frame.title) then UI.ShowTooltip(self, current.boss.name) end
    end)
    frame.titleBar:SetScript("OnLeave", function() UI.HideTooltip() end)
end

local function BuildNote()
    frame.area = UI.ScrollArea(frame.body)
    frame.area:SetPoint("TOPLEFT", frame.body, "TOPLEFT", PAD, -PAD)
    frame.area.thumb:SetColorTexture(unpack(UI.Palette.text2))
    frame.text = UI.Style.Text(frame.area.content, "plain")
    frame.text:SetPoint("TOPLEFT", frame.area.content, "TOPLEFT", 0, 0)
    frame.text:SetJustifyH("LEFT")
    frame.text:SetJustifyV("TOP")
    frame.text:SetWordWrap(true)
end

local function PinTopLeft()
    moving = nil
    local left, top = ns.Plain.Number(frame:GetLeft()), ns.Plain.Number(frame:GetTop())
    if not (left and top) then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

local function SavedSize()
    local size = ns.GetSettings("BossNotes").windowSize
    local w, h = type(size) == "table" and size[1], type(size) == "table" and size[2]
    if type(w) ~= "number" or type(h) ~= "number" then return nil end
    return math.max(MIN_W, math.min(w, MAX_W)), math.max(MIN_H, math.min(h, MAX_H))
end

local function Layout()
    local w, h = frame:GetSize()
    local _, _, _, closeX = frame.close:GetPoint(1)
    local tools = -closeX + frame.close:GetWidth() + 2 * (GAP + TOOL) + GAP
    local room = math.max(1, w - 2 * GAP - TOOL - tools)
    frame.title:SetWidth(math.min(math.ceil(UI.TextWidth(frame.title)), room))
    if not frame.area:IsShown() then return end
    frame.area:SetSize(w - PAD - EDGE, math.max(1, h - TITLE_H - PAD - GRIP))
    frame.area.content:SetWidth(frame.area:ContentWidth())
    frame.text:SetWidth(frame.area:ContentWidth())
    frame.area:SetContentHeight(frame.text:GetStringHeight())
end

local function StopSizing()
    if not sizing then return end
    local from = sizing
    sizing = nil
    frame:FinishDrag()
    local w, h = frame:GetSize()
    -- The client lifts a window below the smallest height as soon as sizing starts.
    local sameHeight = math.abs(h - from[2]) < 1 or from[2] < MIN_H and math.abs(h - MIN_H) < 1
    if sameHeight and math.abs(w - from[1]) < 1 then return W.Update() end
    ns.GetSettings("BossNotes").windowSize = { w, h }
    Layout()
end

local function BuildGrip()
    frame:SetResizable(true)
    frame:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
    frame.grip = UI.IconButton(frame, { icon = "resizeGrip", size = GRIP, iconSize = GRIP, idleAlpha = UI.IDLE_ALPHA, tooltip = "Drag to resize" })
    frame.grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    frame.grip:SetFrameLevel(frame.area:GetFrameLevel() + 10)
    frame.grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        sizing = { frame:GetSize() }
        frame:StartSizing("BOTTOMRIGHT")
    end)
    frame.grip:SetScript("OnMouseUp", StopSizing)
    frame.grip:SetScript("OnHide", StopSizing)
    frame:SetScript("OnSizeChanged", function()
        if sizing then Layout() end
    end)
end

local function Build()
    frame = UI.Window({ name = "KLHBossNotesWindow", width = WIDTH, height = TITLE_H, titleHeight = TITLE_H, alpha = UI.GLASS_ALPHA,
        keyboard = false, settingsKey = "BossNotes", defaultPoint = { "TOPRIGHT", "TOPRIGHT", -260, -220 },
        onDragStart = function() moving = true end, onDragStop = PinTopLeft })
    frame.close:SetScript("OnClick", Close)
    BuildTitle()
    BuildNote()
    BuildGrip()
    UI.OnLooksChanged(W.Update)
    frame:HookScript("OnShow", function()
        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    end)
    frame:HookScript("OnHide", function()
        if moving then frame:FinishDrag() end
        frame:UnregisterEvent("PLAYER_REGEN_DISABLED")
        frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
    end)
    -- InCombatLockdown is still false while PLAYER_REGEN_DISABLED fires.
    frame:SetScript("OnEvent", function(_, event)
        combat = event == "PLAYER_REGEN_DISABLED"
        if combat and moving and Locked() then frame:FinishDrag() end
        W.Update()
    end)
end

local function Fit()
    if sizing then return Layout() end
    local w, h = SavedSize()
    w = w or WIDTH
    if not frame.area:IsShown() then
        h = TITLE_H
    elseif not h then
        frame.text:SetWidth(w - PAD - EDGE - frame.area.gutter)
        h = TITLE_H + PAD + math.min(frame.text:GetStringHeight(), MAX_NOTE_H) + GRIP
    end
    frame:SetSize(w, h)
    Layout()
end

local function Style()
    UI.Style.SetSized(frame.text, BN.Setting("font") == "game" and "plain" or "body", BN.Setting("fontSize"))
    frame:SetGlass(BN.Setting("opacity"))
    frame.titleBar:EnableMouse(not Locked())
    local faded = not BN.Preview() and BN.InFight() and BN.Setting("fight") == "fade"
    frame:SetAlpha(faded and UI.DISABLED_ALPHA or 1)
end

local function SetNote(note)
    frame.text:SetText(BN.Rendered(note))
    frame.area:SetShown(note ~= "")
    frame.grip:SetShown(note ~= "" and not Locked())
    Fit()
end

function W.Frame()
    return frame
end

function W.IsShown()
    return frame ~= nil and frame:IsShown()
end

--- Why the raid window cannot be brought back now; nil when it can.
function W.Reason()
    local hidden = Hidden()
    if hidden then return HIDDEN[hidden] end
    return Locked() and "It is on screen. It is locked while you are in combat." or "It is on screen. Drag its title bar to move it."
end

W.Locked = Locked

function W.Raise()
    if not frame then return end
    ClearOfHub()
    frame:Raise()
end

function W.Update()
    local current = Shown()
    if not current or Hidden() then
        if frame then frame:Hide() end
        return
    end
    if not frame then Build() end
    if not frame:IsShown() then combat = _G.InCombatLockdown() and true or false end
    frame:SetTitle(current.boss.name .. " (" .. current.index .. "/" .. current.total .. ")")
    Style()
    SetNote(current.note)
    if shown ~= current.boss.id then
        shown = current.boss.id
        frame.area:ScrollToTop()
    end
    frame:Show()
end

function W.Restore()
    if not frame then return end
    frame:RestorePosition()
    Fit()
end

function W.Reset()
    local settings = ns.GetSettings("BossNotes")
    settings.windowPoint, settings.windowSize = nil, nil
    W.Restore()
    if frame and BN.Preview() then ClearOfHub() end
end

function BN.ShowWindow()
    if not BN.InRaid() then
        if not BN.StartPreview() then ns.Print("No raid bosses to show.") end
    else
        if BN.Current() then BN.SetClosed(false) end
        local hidden = Hidden()
        if hidden then ns.Print(HIDDEN[hidden]) end
    end
end
