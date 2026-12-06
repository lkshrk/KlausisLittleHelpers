local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
for _, f in ipairs({ "Style", "TopFrame", "HideToggle" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end

local calls = {}
local handlers = { onHideFinished = function() calls.hide = (calls.hide or 0) + 1 end }
env.atlases["ui-questtracker-tracker-check"] = {}
local t = ns.RepFinder.UI.HideFinishedToggle(UIParent, handlers)
eq(t.pressed, nil, "the icon carries the state: never pressed")
eq(t.icon.shown, true); eq(t.template, "UIMenuButtonStretchTemplate", "a button like its neighbours")
ok(t.icon:GetParent() ~= t, "the icon lives on a child frame so EUI restrips keep it")
eq(t.icon.atlas, nil, "never the done check, which means completed elsewhere")
eq(t.icon.colorTexture ~= nil, true, "a plain dot without either eye"); eq(t.icon.width, 6); eq(t.icon.height, 6)
eq(t.icon.alpha, ns.UI.IDLE_ALPHA, "idle while completed factions show")
t:SetState(true); eq(t.icon.colorTexture ~= nil, true); eq(t.icon.alpha, 1, "full while they hide")
env.atlases["socialqueuing-icon-eye"] = {}; env.atlases["transmog-icon-hidden"] = {}
t:SetState(false)
eq(t.icon.atlas, "socialqueuing-icon-eye", "an open eye while completed show")
local ew, eh = ns.UI.Textures.DrawDims("completedShown", 14)
eq(t.icon.width, ew); eq(t.icon.height, eh); eq(eh, 14); eq(ew, 13, "the eye keeps its 24x25 aspect")
eq(t.icon.alpha, ns.UI.IDLE_ALPHA, "idle alpha while completed show"); eq(t.pressed, nil)
t:SetState(true)
eq(t.icon.atlas, "transmog-icon-hidden", "a crossed-out eye while completed hide")
eq(t.icon.width, 17); eq(t.icon.height, 14, "the hidden icon keeps its 36x30 aspect")
eq(t.pressed, nil, "not pressed while on"); eq(t.icon.alpha, 1, "full alpha on")
env.Fire(t, "OnLeave")
eq(t.icon.alpha, 1, "stays full after hover")
env.Fire(t, "OnEnter")
eq(env.tooltip.lines[1].left, "Hide completed"); ok(env.tooltip.lines[1].r > env.tooltip.lines[1].b, "gold title")
eq(env.tooltip.lines[2].left, "Exalted and completed factions are hidden."); ok(env.tooltip.lines[2].r < 0.9, "grey line")
env.Fire(t, "OnLeave")
t:SetState(false)
eq(t.icon.alpha, ns.UI.IDLE_ALPHA)
env.Fire(t, "OnEnter")
eq(env.tooltip.lines[2].left, "Exalted and completed factions are shown.", "the two states worded in parallel")
env.Fire(t, "OnLeave")
env.Fire(t, "OnClick"); eq(calls.hide, 1, "a click reaches onHideFinished")

env.Restore()
