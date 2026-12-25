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

local db, settings, printed, spec = { global = {}, char = {} }, {}, {}, nil
local addonNS = { Data = {}, Hub = { Frame = function() end } }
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
local BN = addonNS.BossNotes
local W = BN.Window

local function Fire(event, ...) frames.FireEvent(event, ...) end
local function Enter(map) instance = map; Fire("PLAYER_ENTERING_WORLD") end
local function Click(button) frames.Fire(button, "OnClick") end


local function Set(key, value)
    local option = spec.options()[key]
    option.set(nil, value)
    eq(option.get(), value, key .. " is stored")
end
local function Title() local f = W.Frame(); return f and f:IsShown() and f.title:GetText() or nil end
local function Fresh() Enter(0); db.char, settings.BossNotes = {}, {}; spec.onReset() end

for key, value in pairs(spec.defaults) do eq(spec.options()[key].get(), value, key .. ": default") end
for key, option in pairs(spec.options()) do ok(option.type == "header" or spec.defaults[key] ~= nil, key .. " has a default") end
eq(spec.alwaysOn, nil, "off until switched on"); eq(spec.defaults.enabled, nil)
addonNS.IsRunning = function() return true end
spec.enable()

Enter(2981)
eq(Title(), nil, "no window while the boss has no note")
BN.SetNote(3344, "Two"); eq(Title(), nil)
BN.Step(1); eq(Title(), "Ancient of Decay (2/13)"); eq(W.Reason(), "It is on screen. Drag its title bar to move it.")
local f = W.Frame()
Click(f.next); eq(Title(), "Time-Lost Battalion (3/13)", "a boss picked with the arrows stays visible without a note"); eq(f.area:IsShown(), false)
Fire("PLAYER_ENTERING_WORLD"); eq(Title(), "Time-Lost Battalion (3/13)", "after a loading screen too")
Fire("ENCOUNTER_START", 3337); eq(Title(), nil, "a pulled boss without a note hides it"); eq(W.Reason(), "This boss has no note yet.")
BN.ShowWindow(); eq(printed[#printed], "This boss has no note yet.")
Set("hideEmpty", false); eq(Title(), "Bandalar, Summit Guardian (1/13)", "the setting shows the name again")
Fire("ENCOUNTER_END", 3337, "x", 3, 20, 0)

Fresh(); BN.SetNote(3344, ""); BN.SetNote(3337, ""); Enter(2981); BN.Step(1); eq(Title(), "Ancient of Decay (2/13)")
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 1); frames.RunTimers()
eq(BN.Current().boss.id, 3344); eq(Title(), nil, "the same boss coming up by itself is not a pick")
Fresh(); Set("follow", false); Enter(2981); frames.RunTimers(); eq(Title(), nil)
BN.Step(1); Fire("PLAYER_ENTERING_WORLD"); eq(Title(), "Ancient of Decay (2/13)", "a pick stays with following off, after a loading screen too")
Set("follow", true)

Fresh(); BN.SetNote(3337, "One")
Set("autoOpen", false); Enter(2981)
eq(Title(), nil, "stays closed on its own"); eq(BN.IsClosed(), true); eq(W.Reason(), nil, "the page can open it")
Fire("ENCOUNTER_START", 3337); eq(Title(), nil); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 0)
BN.ShowWindow(); eq(Title(), "Bandalar, Summit Guardian (1/13)")
Fire("PLAYER_ENTERING_WORLD"); eq(Title(), "Bandalar, Summit Guardian (1/13)", "opened once, it stays open for the visit")
Fresh(); Enter(2981); eq(BN.IsClosed(), false)
Set("autoOpen", false); ok(Title(), "turning it off leaves the open window"); Click(f.close); Set("autoOpen", true); eq(Title(), nil, "a closed window stays closed")

Fresh(); settings.BossNotes.hideEmpty = false
Set("follow", false); Enter(2981); frames.RunTimers()
Fire("ENCOUNTER_START", 3344); eq(Title(), "Bandalar, Summit Guardian (1/13)", "a pull does not move it"); Fire("ENCOUNTER_END", 3344, "x", 3, 20, 1)
Fire("ENCOUNTER_START", 3337); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 1); frames.RunTimers()
eq(Title(), "Bandalar, Summit Guardian (1/13)", "nor does its own kill")
Click(f.next); eq(Title(), "Ancient of Decay (2/13)", "the arrows do"); eq(BN.Char().visit.manual, nil, "the tracking is left alone")
Set("follow", true); eq(Title(), "Time-Lost Battalion (3/13)", "following again jumps to the next living boss"); eq(BN.Char().visit.pinned, nil)
Set("follow", false); Fire("ENCOUNTER_START", 3345); Fire("ENCOUNTER_END", 3345, "x", 3, 20, 1); eq(Title(), "Time-Lost Battalion (3/13)", "switched off mid-raid it stays at once")
settings.BossNotes = { hideEmpty = false }; spec.onReset(); ok(Title() ~= "Time-Lost Battalion (3/13)", "a profile reset follows again")

Fresh(); BN.SetNote(3337, "One"); Enter(2981)
Set("fight", "hide"); eq(f:IsShown(), true)
Fire("ENCOUNTER_START", 3337); eq(f:IsShown(), false); eq(W.Reason(), "Your settings hide it during a boss fight.")
Fire("ENCOUNTER_END", 3337, "x", 3, 20, 0); eq(f:IsShown(), true, "back after the fight"); eq(f:GetAlpha(), 1)
Set("fight", "fade"); Fire("ENCOUNTER_START", 3337); eq(f:IsShown(), true); eq(f:GetAlpha(), addonNS.UI.DISABLED_ALPHA)
Fire("ENCOUNTER_END", 3337, "x", 3, 20, 0); eq(f:GetAlpha(), 1)
Set("fight", "show"); Fire("ENCOUNTER_START", 3337); eq(f:GetAlpha(), 1); Fire("ENCOUNTER_END", 3337, "x", 3, 20, 0)

local function Mouse() return f.titleBar.mouse, f.grip:IsShown() end
eq(select(1, Mouse()), true); eq(select(2, Mouse()), true)
Fire("PLAYER_REGEN_DISABLED"); combat = true; eq(select(1, Mouse()), false, "in combat clicks pass the title bar"); eq(select(2, Mouse()), false, "no grip"); eq(W.Reason(), "It is on screen. It is locked while you are in combat.")
Click(f.close); eq(f:IsShown(), false, "the buttons still work"); BN.ShowWindow()
Set("combatLock", false); eq(select(1, Mouse()), true); eq(select(2, Mouse()), true, "off: movable in combat too")
Set("combatLock", true); eq(select(2, Mouse()), false); combat = false; Fire("PLAYER_REGEN_ENABLED"); eq(select(1, Mouse()), true); eq(select(2, Mouse()), true, "free again after combat")
f.GetLeft, f.GetTop = function() return 5 end, function() return 500 end
local finished, finish = 0, f.FinishDrag
f.FinishDrag = function(self) finished = finished + 1; finish(self) end
frames.Fire(f.titleBar, "OnDragStart"); Fire("PLAYER_REGEN_DISABLED"); eq(finished, 1, "a drag ends when combat starts")
Fire("PLAYER_REGEN_ENABLED"); Fire("PLAYER_REGEN_DISABLED"); eq(finished, 1, "only a drag"); Fire("PLAYER_REGEN_ENABLED")
f.FinishDrag = finish

_G.STANDARD_TEXT_FONT = "Fonts\\Other.TTF"
local _, size = f.text:GetFont(); eq(size, 12); eq((f.text:GetFont()), addonNS.UI.ClientFontPath())
Set("fontSize", 18); eq(select(2, f.text:GetFont()), 18)
Set("font", "interface"); eq(select(2, f.text:GetFont()), 18, "the size goes with either font")
Set("font", "game"); eq((f.text:GetFont()), addonNS.UI.ClientFontPath())

local alpha
f.fill.SetColorTexture = function(_, _, _, _, a) alpha = a end
Set("opacity", 0.8); eq(alpha, 0.8); Set("opacity", 0); eq(alpha, 0)
settings.BossNotes = {}; spec.onReset(); eq(alpha, addonNS.UI.GLASS_ALPHA, "a profile reset repaints it"); eq(select(2, f.text:GetFont()), 12)

Enter(0); Set("fight", "hide"); Set("autoOpen", false); BN.StartPreview()
eq(f:IsShown(), true, "the preview ignores the settings that hide the window")
Set("fontSize", 20); eq(select(2, f.text:GetFont()), 20, "and shows a change at once")

BN.StopPreview(); settings.BossNotes = {}; spec.onReset(); BN.SetNote(3337, "One"); Enter(2981); ok(Title())
spec.disable()
eq(Title(), nil, "off: the window goes"); eq(BN.InRaid(), false); eq(f.events.PLAYER_REGEN_DISABLED, nil, "a hidden window listens to nothing")
Fire("ZONE_CHANGED"); Fire("PLAYER_ENTERING_WORLD"); Fire("ENCOUNTER_START", 3337); frames.RunTimers(); eq(Title(), nil, "and nothing brings it back")
combat, _G.IsPlayerInWorld = true, function() return true end
spec.enable(); eq(Title(), "Bandalar, Summit Guardian (1/13)", "switched on inside a raid it opens at once"); eq(f.titleBar.mouse, false, "locked when shown in combat")
combat = false; Fire("PLAYER_REGEN_ENABLED"); eq(f.titleBar.mouse, true)
spec.disable(); BN.StartPreview(); spec.disable(); eq(BN.Preview(), nil, "switching off ends a preview")
_G.IsPlayerInWorld = nil

addonNS.features.BossNotes, addonNS.IsRunning = spec, function() return false end
addonNS.RunCommand("notes show"); eq(printed[#printed], "Boss Notes is off. Turn it on under /klh settings."); eq(Title(), nil)
