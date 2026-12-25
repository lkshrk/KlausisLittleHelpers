local F = assert(loadfile(".tools/tests/frames.lua"))()
local frames = F.Install()

local now, instance, combat = 1000, 0, false
_G.time = function() return now end
_G.InCombatLockdown = function() return combat end
_G.GetInstanceInfo = function() return "x", "raid", 3, "", 20, 0, false, instance end
_G.RequestRaidInfo = function() end
_G.C_RaidLocks = { IsEncounterComplete = function() return false end }
_G.GetSubZoneText = function() return "" end
_G.GetMinimapZoneText = function() return "" end
_G.C_Map = { GetAreaInfo = function() return nil end }

local db, settings, printed, opened, spec = { global = {}, char = {} }, { BossNotes = { hideEmpty = false } }, {}, {}, nil
local addonNS = { Data = {} }
addonInto("Core/Core.lua", addonNS)
addonNS.GetDB = function() return db end
addonNS.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
addonNS.Print = function(msg) printed[#printed + 1] = msg end
addonNS.RegisterFeature = function(s) spec = s end
for _, file in ipairs({ "UI", "Theme", "UI/Palette", "UI/Textures", "UI/Style", "UI/IconButton", "UI/Window", "UI/ScrollArea" }) do
    addonInto("Core/" .. file .. ".lua", addonNS)
end
for _, file in ipairs({ "Data/Bosses", "BossNotesLogic", "BossNotesState", "BossNotesSettings", "BossNotesRaids", "BossNotesRaid", "BossNotesPreview", "BossNotesText", "BossNotesRefs", "UI/NoteWindow", "BossNotes" }) do
    addonInto("Features/BossNotes/" .. file .. ".lua", addonNS)
end
local hub
addonNS.Hub = { Open = function(id, target) opened = { id, target } end, Frame = function() return hub end }
local BN = addonNS.BossNotes
local W = BN.Window

local function Fire(event, ...) frames.FireEvent(event, ...) end
local function Enter(map) instance = map; Fire("PLAYER_ENTERING_WORLD") end
local function Click(button) frames.Fire(button, "OnClick") end

spec.enable()
Enter(0)
W.Update()
eq(W.Frame(), nil, "no frame outside a raid")
eq(W.IsShown(), false)

Enter(2981)
local f = W.Frame()
ok(f and f:IsShown(), "shown in Hyjal")
eq(f.title:GetText(), "Bandalar, Summit Guardian (1/13)")
eq(f:GetWidth(), 300); eq(f:GetHeight(), 26, "title row only")
eq(f.area:IsShown(), false, "no note area without a note"); eq(f.grip:IsShown(), false, "nothing to resize")
eq(f.keyboard, nil, "no keyboard input")
eq(next(_G.UISpecialFrames or {}), nil, "Escape does not close it")
eq(f.points[1][1], "TOPRIGHT"); eq(f.points[1][4], -260); eq(f.points[1][5], -220)
eq(f.prev:GetWidth(), 16); eq(f.next:GetWidth(), 16); eq(f.edit:GetWidth(), 16)
eq(f.title.justifyH, "LEFT"); eq(f.title.wordWrap, false)
eq(f.title:GetWidth(), math.min(200, math.ceil(addonNS.UI.TextWidth(f.title))), "the title is as wide as its text")
eq(f.next.points[1][1], "LEFT"); eq(f.next.points[1][2], f.title, "the next arrow follows the name"); eq(f.next.points[1][4], 4)
f:SetTitle(string.rep("W", 200)); addonNS.BossNotes.Window.Restore()
eq(f.title:GetWidth(), 200, "a long name stops before the edit icon")
W.Update()

local function Tip(owner)
    frames.tooltip.text = nil
    frames.Fire(owner, "OnEnter")
    local text = frames.tooltip.text
    frames.Fire(owner, "OnLeave")
    return text
end
eq(Tip(f.prev), "Previous boss"); eq(Tip(f.next), "Next boss"); eq(Tip(f.edit), "Edit note")
eq(Tip(f.titleBar), nil, "a title that fits has no tooltip")
f.title:SetWidth(40)
eq(Tip(f.titleBar), "Bandalar, Summit Guardian", "a cut title names the boss")
W.Update()

BN.SetNote(3337, "Tank left")
eq(f.area:IsShown(), true); eq(f.text:GetText(), "Tank left")
ok(f.text:GetStringHeight() > 0)
eq(f.area:GetHeight(), f.text:GetStringHeight())
eq(f:GetHeight(), 26 + 8 + f.text:GetStringHeight() + 16, "room for the grip below the note")
eq(f.grip:IsShown(), true)

BN.SetNote(3337, string.rep("x", 2840))
eq(f.text:GetStringHeight(), 612)
eq(f.area:GetHeight(), 240); eq(f:GetHeight(), 26 + 8 + 240 + 16)
f.area:SetScroll(10000)
eq(f.area:GetScroll(), 372, "scrolls")
Fire("ZONE_CHANGED")
frames.RunTimers()
eq(f.area:GetScroll(), 372, "a zone change keeps the place")

Click(f.next)
eq(BN.Current().index, 2)
ok(f.title:GetText():find("(2/13)", 1, true))
eq(f.area:GetScroll(), 0, "a new boss starts at the top")
Click(f.prev)
eq(f.title:GetText(), "Bandalar, Summit Guardian (1/13)")

Click(f.edit)
eq(opened[1], "bossnotes"); eq(opened[2].encounter, 3337)

combat = true
BN.SetNote(3337, "In combat")
eq(f.text:GetText(), "In combat"); eq(f:IsShown(), true)
f:Hide(); W.Update()
eq(f:IsShown(), true, "shown again in combat")
eq(BN.IsClosed(), false, "a programmatic hide is not a close")
combat = false

Click(f.close)
eq(f:IsShown(), false); eq(BN.IsClosed(), true)
Fire("ENCOUNTER_START", 3337)
Fire("ENCOUNTER_END", 3337, "x", 3, 20, 1)
eq(f:IsShown(), false, "a kill does not bring it back")
BN.ShowWindow()
eq(f:IsShown(), true); eq(BN.IsClosed(), false)

settings.BossNotes.windowPoint = { "TOPLEFT", "TOPLEFT", 10, -20 }
spec.onReset()
eq(f.points[1][1], "TOPLEFT"); eq(f.points[1][4], 10)
settings.BossNotes = { hideEmpty = false }
spec.onReset()
eq(f.points[1][1], "TOPRIGHT")

local function Drag(point, left, top)
    frames.Fire(f.titleBar, "OnDragStart")
    f:ClearAllPoints()
    f:SetPoint(point, _G.UIParent, point, 33, 44)
    f.GetLeft = function() return left end
    f.GetTop = function() return top end
    frames.Fire(f.titleBar, "OnDragStop")
    return settings.BossNotes.windowPoint
end
local function Anchor()
    local point, rel, relPoint, x, y = f:GetPoint(1)
    eq(rel, _G.UIParent); eq(f:GetNumPoints(), 1)
    return point .. " " .. relPoint .. " " .. x .. " " .. y
end
for _, point in ipairs({ "CENTER", "BOTTOMRIGHT" }) do
    local id = BN.Current().boss.id
    BN.SetNote(id, "short")
    local saved = Drag(point, 120, 700)
    eq(table.concat(saved, " "), "TOPLEFT BOTTOMLEFT 120 700", point)
    local height = f:GetHeight()
    BN.SetNote(id, string.rep("x", 2840))
    ok(f:GetHeight() > height, "the note grew")
    eq(Anchor(), "TOPLEFT BOTTOMLEFT 120 700", "the top stays")
    f:ClearAllPoints()
    f:RestorePosition()
    eq(Anchor(), "TOPLEFT BOTTOMLEFT 120 700", "restored")
end
for _, missing in ipairs({ { nil, 700 }, { 120, nil } }) do
    eq(table.concat(Drag("CENTER", missing[1], missing[2]), " "), "CENTER CENTER 33 44", "anchor left alone")
end
settings.BossNotes = { hideEmpty = false }
spec.onReset()

local raid = BN.RaidFor(2981)
for _, boss in ipairs(raid.bosses) do
    Fire("ENCOUNTER_START", boss.id)
    Fire("ENCOUNTER_END", boss.id, "x", 3, 20, 1)
end
eq(BN.Current(), nil)
eq(f:IsShown(), false, "no boss left")
BN.ShowWindow()
eq(printed[#printed], "No boss left in this raid.")
eq(f:IsShown(), false)

db.char = {}
Enter(2981)
eq(f:IsShown(), true)
Click(f.close)
Enter(0)
eq(f:IsShown(), false); eq(BN.IsClosed(), false)
db.char = {}
Enter(2981)
eq(f:IsShown(), true)
Enter(0)
eq(f:IsShown(), false, "leaving hides it")
Enter(2981)
eq(f:IsShown(), true, "leaving did not close it")

Enter(0)
local preview = BN.Preview
local function Title() return f.title:GetText() end
db.char, settings.BossNotes = {}, { hideEmpty = false }
spec.onReset()
eq(preview(), nil); eq(f:IsShown(), false)
local before = #printed
f.raised = nil
BN.ShowWindow()
eq(#printed, before, "outside a raid the command starts the preview")
eq(f:IsShown(), true); eq(f.raised, true, "in front of the hub"); eq(Title(), "Bandalar, Summit Guardian (1/13)", "nothing selected: the first boss")
eq(f.tag, nil, "no banner")
BN.SetNote(3337, "Real note")
eq(f.text:GetText(), "Real note", "an edit shows at once")
BN.SetNote(3337, "")
ok(f.text:GetText():find("Example note", 1, true), "without a note an example shows the size"); eq(f.area:IsShown(), true)
ok(f:GetHeight() > 26)

Click(f.next)
eq(Title(), "Ancient of Decay (2/13)"); eq(db.char.bossNotes and db.char.bossNotes.visit, nil, "the arrows leave the visit alone")
eq(BN.Char().selected, 3344, "the page opens on the same boss")
Click(f.prev); Click(f.prev)
eq(preview().index, 13, "the arrows wrap"); Click(f.next)
Click(f.edit)
eq(opened[1], "bossnotes"); eq(opened[2].encounter, 3337)

eq(table.concat(Drag("CENTER", 120, 700), " "), "TOPLEFT BOTTOMLEFT 120 700", "a drag in the preview is saved")
Drag("CENTER", 120, 1075)
Drag("CENTER", 120, 700)
Click(f.close)
eq(f:IsShown(), false); eq(preview(), nil, "the X ends the preview")

Enter(2981)
eq(f:IsShown(), true, "closing the preview did not close the raid window"); eq(BN.IsClosed(), false)
eq(Anchor(), "TOPLEFT BOTTOMLEFT 120 700", "the raid window opens where the preview was put")
W.Reset()
eq(settings.BossNotes.windowPoint, nil); eq(f.points[1][1], "TOPRIGHT", "back at the default place")
BN.StartPreview()
eq(preview(), nil, "no preview inside a raid")

Click(f.next)
local visit = BN.Char().visit
Click(f.close)
Enter(0)
BN.Char().selected = 3491
BN.ShowWindow()
eq(Title(), "Chillhowl (1/9)", "the last selected boss")
Click(f.next); Click(f.close)
eq(visit.closed, true, "the preview leaves the closed state alone"); eq(visit.picked, 3344)
BN.ShowWindow()
Enter(2981)
eq(preview(), nil, "entering a raid ends the preview"); eq(f:IsShown(), false, "a closed raid window stays closed")
BN.ShowWindow()
eq(Title(), "Ancient of Decay (2/13)", "the real boss")
Enter(0)
eq(f:IsShown(), false, "leaving the raid does not bring the preview back")

BN.ShowWindow()
Fire("ENCOUNTER_START", 1)
eq(preview(), nil, "a pull outside a known raid ends it too"); eq(f:IsShown(), false)

local raids = BN.Raids
BN.Raids = function() return {} end
BN.ShowWindow()
eq(printed[#printed], "No raid bosses to show."); eq(f:IsShown(), false)
BN.Raids = raids

do
    db.char, settings.BossNotes = {}, { hideEmpty = false }
    spec.onReset()
    BN.SetNote(3337, string.rep("x", 2840))
    BN.ShowWindow()
    local UI = addonNS.UI
    local path, size, flags = f.text:GetFont()
    eq(path, "Fonts\\FRIZQT__.TTF", "the game's own font, whatever a font addon set"); eq(size, 12); eq(flags, "")
    eq(f.fill.colorTexture[4], UI.GLASS_ALPHA, "a see-through background")
    eq(f.resizable, true); eq(table.concat(f.resizeBounds, " "), "200 80 900 800")
    eq(Tip(f.grip), "Drag to resize"); eq(f.grip.points[1][1], "BOTTOMRIGHT")

    local function Resize(w, h)
        frames.Fire(f.grip, "OnMouseDown", "LeftButton")
        eq(f.sizing, "BOTTOMRIGHT")
        f:SetSize(w, h)
        frames.Fire(f, "OnSizeChanged")
    end
    frames.Fire(f.grip, "OnMouseDown", "RightButton"); eq(f.sizing, nil, "only the left button resizes")
    Resize(500, 150)
    eq(f.area:GetWidth(), 490, "the note follows while dragging"); eq(f.area:GetHeight(), 100); eq(f.text:GetWidth(), f.area:ContentWidth()); eq(f.title:GetWidth(), math.min(400, math.ceil(UI.TextWidth(f.title))))
    eq(settings.BossNotes.windowSize, nil, "saved on release")
    BN.SetNote(3337, string.rep("y", 2840)); eq(f:GetWidth(), 500, "a redraw while dragging keeps the size")
    frames.Fire(f.grip, "OnMouseUp", "LeftButton")
    eq(f.sizing, nil); eq(table.concat(settings.BossNotes.windowSize, " "), "500 150"); ok(settings.BossNotes.windowPoint, "the place is saved with it")
    ok(f.text:GetStringHeight() > 100); eq(f.area.thumb:IsShown(), true, "a note that does not fit scrolls")
    f.area:SetScroll(10000); eq(f.area:GetScroll(), f.text:GetStringHeight() - 100)

    BN.SetNote(3337, "short")
    eq(f:GetHeight(), 150, "a chosen size stays for a short note"); eq(f.area.thumb:IsShown(), false); eq(f.area:GetScroll(), 0)
    Click(f.close); Enter(2981)
    eq(f:GetWidth(), 500, "the raid window has the size too"); eq(f:GetHeight(), 150)
    BN.SetNote(3337, ""); eq(f:GetHeight(), 26, "no note: the title row"); eq(f:GetWidth(), 500)
    BN.SetNote(3337, "short"); eq(f:GetHeight(), 150)

    Resize(400, 200); f.grip:Hide(); frames.Fire(f.grip, "OnHide")
    eq(f.sizing, nil, "hiding ends the drag"); eq(settings.BossNotes.windowSize[1], 400)
    for _, bad in ipairs({ "x", { "a", 1 }, { 300 } }) do
        settings.BossNotes.windowSize = bad; spec.onReset(); W.Update()
        eq(f:GetWidth(), 300, "a damaged size is ignored")
    end
    settings.BossNotes.windowSize = { 5, 9999 }; spec.onReset()
    eq(f:GetWidth(), 200); eq(f:GetHeight(), 800, "kept within the limits")
    W.Reset()
    eq(settings.BossNotes.windowSize, nil); eq(f:GetWidth(), 300); eq(f:GetHeight(), 26 + 8 + f.text:GetStringHeight() + 16, "fits the note again")
    local fitted = f:GetHeight()
    ok(fitted < 80, "a short note makes a window below the smallest height")
    for _, h in ipairs({ fitted, 80 }) do
        Resize(300, h); frames.Fire(f.grip, "OnMouseUp", "LeftButton")
        eq(settings.BossNotes.windowSize, nil, "a click on the grip without a drag saves no size"); eq(f:GetHeight(), fitted)
    end
    Enter(0)
end

do
    local left, top = 1040, 680
    f.GetLeft, f.GetTop = function() return left end, function() return top end
    local setPoint, screenW, screenH = f.SetPoint, _G.UIParent.GetWidth, _G.UIParent.GetHeight
    f.SetPoint = function(self, point, rel, relPoint, x, y)
        setPoint(self, point, rel, relPoint, x, y)
        if relPoint == "BOTTOMLEFT" then left, top = x, y end
    end
    local function Place(screen, box, shownHub)
        _G.UIParent.GetWidth, _G.UIParent.GetHeight = function() return screen[1] end, function() return screen[2] end
        hub = _G.CreateFrame("Frame")
        hub.left, hub.right, hub.top, hub.bottom = box[1], box[2], box[3], box[4]
        hub:SetShown(shownHub ~= false)
        BN.StopPreview()
        settings.BossNotes = { hideEmpty = false }
        spec.onReset()
        left, top = 1040, 680
        BN.StartPreview()
        return settings.BossNotes.windowPoint and Anchor()
    end
    local h
    eq(Place({ 1600, 900 }, { 325, 1275, 698, 202 }), "TOPLEFT BOTTOMLEFT 1283 698", "right of the main window")
    h = f:GetHeight()
    eq(Place({ 1600, 900 }, { 400, 1350, 698, 202 }), "TOPLEFT BOTTOMLEFT 92 698", "left when the right side is too narrow")
    eq(Place({ 1365, 768 }, { 207, 1157, 700, 204 }), "TOPLEFT BOTTOMLEFT 857 196", "below when neither side fits")
    eq(Place({ 1365, 768 }, { 207, 1157, 650, 54 }), "TOPLEFT BOTTOMLEFT 857 " .. 658 + h, "above when only that fits")
    eq(Place({ 1000, 520 }, { 25, 1100, 508, 12 }), nil, "no room at all: the usual place")
    eq(Place({ 1600, 900 }, { 25, 975, 698, 202 }), nil, "already beside it")
    eq(Place({ 1600, 900 }, { 325, 1275, 698, 202 }, false), nil, "a closed main window is not in the way")
    Place({ 1600, 900 }, { 325, 1275, 698, 202 })
    left, top = 1040, 680
    W.Reset()
    eq(Anchor(), "TOPLEFT BOTTOMLEFT 1283 698", "a reset during the preview keeps clear of it too")
    BN.StopPreview()
    settings.BossNotes.windowPoint = { "TOPLEFT", "BOTTOMLEFT", 1000, 600 }
    left, top = 1000, 600
    BN.StartPreview()
    eq(table.concat(settings.BossNotes.windowPoint, " "), "TOPLEFT BOTTOMLEFT 1000 600", "a place the user chose stays")
    BN.StopPreview()
    f.SetPoint, _G.UIParent.GetWidth, _G.UIParent.GetHeight, hub = nil, screenW, screenH, nil
end
