local before = rawget(_G, "CreateFrame")
local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()

local parent = CreateFrame("Frame", "KLHFramesTestParent", UIParent)
eq(_G.KLHFramesTestParent, parent, "named frames become globals")
local child = CreateFrame("Button", nil, parent)
local log = {}
child:SetScript("OnHide", function() log[#log + 1] = "hide" end)
child:SetScript("OnShow", function() log[#log + 1] = "show" end)
parent:Hide()
eq(log[1], "hide", "hiding a parent fires OnHide on shown children"); eq(child:IsShown(), true); eq(child:IsVisible(), false)
child:Hide(); eq(#log, 1, "hiding an invisible frame fires nothing")
child:Show(); eq(#log, 1, "showing under a hidden parent fires nothing")
parent:Show(); eq(log[2], "show")

local clicks = 0
child:SetScript("OnClick", function() clicks = clicks + 1 end)
child:Click(); child:Disable(); child:Click()
eq(clicks, 1, "a disabled button ignores Click")
local entered = 0
child:SetScript("OnEnter", function() entered = entered + 1 end)
env.Fire(child, "OnEnter"); eq(entered, 0, "disabled buttons get no motion scripts")
child:SetMotionScriptsWhileDisabled(true); env.Fire(child, "OnEnter"); eq(entered, 1)
ok(not pcall(function() parent:SetText("x") end), "a plain frame has no SetText")

local fs = parent:CreateFontString(nil, "OVERLAY")
fs:SetText("abcdefghij"); eq(fs:GetStringWidth(), 50); eq(fs:GetStringHeight(), 12)
fs:SetWidth(20); eq(fs:GetStringHeight(), 36, "wraps to three lines")
fs:SetWordWrap(false); eq(fs:GetStringHeight(), 12)

local tex = parent:CreateTexture()
eq(tex.desaturated, nil, "a new texture records no desaturation")
ok(not pcall(function() tex:SetPoint("MIDDLE") end), "unknown anchor point errors")
ok(not pcall(function() tex:SetPoint("TOP", parent, "UP") end), "unknown relative point errors")
eq(child:IsObjectType("Button"), true); eq(child:IsObjectType("Frame"), true); eq(child:IsObjectType("Region"), true)
eq(child:IsObjectType("EditBox"), false); eq(tex:IsObjectType("Frame"), false)
tex:SetAtlas("a"); tex:SetTexture("f"); eq(tex.atlas, nil); eq(tex.file, "f")
tex:SetPoint("TOP", 1, 2); tex:SetPoint("TOP", 3, 4); eq(#tex.points, 1, "same anchor replaces")
local p, rel, rp, x, y = tex:GetPoint(1); eq(p, "TOP"); eq(rel, parent); eq(rp, "TOP"); eq(x, 3); eq(y, 4)

local got
parent:RegisterEvent("PLAYER_REGEN_ENABLED")
parent:SetScript("OnEvent", function(_, event, a) got = event .. a end)
env.FireEvent("PLAYER_REGEN_ENABLED", "!"); eq(got, "PLAYER_REGEN_ENABLED!")

local order = {}
C_Timer.After(0, function() order[#order + 1] = 1; C_Timer.After(0, function() order[#order + 1] = 2 end) end)
env.RunTimers(); eq(#order, 2, "timers queued while running also run")
order = {}
C_Timer.After(5, function() order[#order + 1] = "late" end)
C_Timer.After(1, function() order[#order + 1] = "early" end)
eq(env.timers[1].delay, 5, "timers keep their delay")
env.RunTimers(2); eq(table.concat(order, ","), "early", "advancing the clock runs only due timers")
eq(#env.timers, 1)
env.RunTimers(); eq(table.concat(order, ","), "early,late", "no argument runs the rest in due order")
local cancelled = C_Timer.NewTimer(1, function() order[#order + 1] = "cancelled" end)
cancelled:Cancel(); env.RunTimers(); eq(#order, 2, "a cancelled timer does not run")

eq(InCombatLockdown(), false); env.combat = true; eq(InCombatLockdown(), true)
ok(not pcall(function() parent:EnableKeyboard(true) end), "keyboard calls error in combat")
env.combat = false; parent:EnableKeyboard(true); eq(parent.keyboard, true)

GameTooltip:SetOwner(parent, "ANCHOR_RIGHT"); GameTooltip:SetText("hi"); GameTooltip:Show()
eq(env.tooltip.owner, parent); eq(env.tooltip.text, "hi"); eq(env.tooltip.shown, true)
GameTooltip:Hide(); eq(env.tooltip.shown, false)

ok(not pcall(F.Install), "a second Install before Restore errors")
eq(rawget(_G, "CreateFrame") ~= before, true, "the failed Install keeps the stub in place")

env.Restore()
eq(rawget(_G, "CreateFrame"), before, "Restore puts CreateFrame back")
eq(rawget(_G, "KLHFramesTestParent"), nil, "Restore removes created frame globals")

local hook = package.loaded[F.STATE_KEY].AfterFile
local again = assert(loadfile(".tools/tests/frames.lua"))().Install()
again.combat = true
CreateFrame("Frame", "KLHFramesTestLeak")
local broke = pcall(function() error("test died before Restore") end)
eq(broke, false)
hook()
eq(rawget(_G, "CreateFrame"), before, "the runner hook restores after a file that errored")
eq(rawget(_G, "KLHFramesTestLeak"), nil, "the runner hook removes leaked frame globals")
eq(rawget(_G, "InCombatLockdown"), nil, "the runner hook removes stubbed functions")
hook()
eq(rawget(_G, "CreateFrame"), before, "the hook is idempotent")
F.Install().Restore()
