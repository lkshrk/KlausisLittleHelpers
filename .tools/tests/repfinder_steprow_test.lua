local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/State.lua"); addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Features/RepFinder/Map.lua")
for _, f in ipairs({ "Style", "QuestRow", "StepRow" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end
local UIR = ns.RepFinder.UI

local picked
local step = UIR.StepRow(UIParent, { onSelect = function(r) picked = r.id end })
eq(step.height, 18, "18 px chain steps"); eq(step.arrow, nil, "no > glyph")
eq(step.mark.width, 14); eq(step.mark.height, 14)
eq(anchor(step.mark, "CENTER")[3], "LEFT"); eq(anchor(step.mark, "CENTER")[4], 7, "one 14 px marker box at x 0"); eq(anchor(step.mark, "CENTER")[5], 0)
eq(anchor(step.num, "LEFT")[4], 14); eq(step.num.width, 14); eq(step.num.justifyH, "RIGHT", "a right-aligned number box")
eq(anchor(step.title, "LEFT")[4], 31, "the name at 31")
eq(anchor(step.rep, "RIGHT")[4], -10, "the rep edge"); eq(step.rep.justifyH, "RIGHT")
eq(step.rep.font[2], 10, "10 pt step rep")

local stepFm = { faction = { id = 576, name = "Timbermaw Hold" }, recs = { [7] = { id = 7, name = "S", rep = 50, level = 40, canStart = true } } }
step:Update({ id = 7, name = "S", state = "done", rep = 50 }, 1, stepFm, { selected = {} })
eq(step.markKind, "done"); eq(step.mark.file, "Interface\\RaidFrame\\ReadyCheck-Ready", "the ready check without either atlas")
eq(step.mark.width, 14)
eq(step.num.text, "1."); eq(step.title.text, "S"); eq(step.title.alpha, 1, "no extra alpha"); eq(step.title.textColor[1], 0.5, "done steps in the grey colour"); eq(step.num.textColor[1], 0.5)
eq(step.rep.text, "+50"); eq(step.rep.textColor[1], 0.5, "a done step's rep in grey")
env.Fire(step, "OnClick"); eq(picked, 7, "a faction step selects its quest")
env.tooltip.shown = false; env.Fire(step, "OnEnter"); eq(env.tooltip.shown, false, "a plain step that fits has no tooltip"); env.Fire(step, "OnLeave")
local savedDiff = rawget(_G, "GetQuestDifficultyColor")
_G.GetQuestDifficultyColor = function(level) return level >= 58 and { r = 1, g = 0.5, b = 0.25 } or { r = 0.25, g = 0.75, b = 0.25 } end
step:Update({ id = 7, name = "S", state = "current", rep = 50 }, 1, { faction = stepFm.faction, recs = { [7] = { id = 7, name = "S", rep = 50, level = 40, questLevel = 58, canStart = true } } }, { selected = { [576] = 7 } })
eq(step.hlColor[2], 0.5, "a step's selection colour follows the quest level"); _G.GetQuestDifficultyColor = savedDiff
local longStep = string.rep("Very long step ", 6)
stepFm.recs[9] = { id = 9, name = longStep, rep = 50, level = 40, canStart = true }
step:Update({ id = 9, name = longStep, state = "todo", rep = 50 }, 2, stepFm, { selected = {} })
env.Fire(step, "OnEnter"); eq(env.tooltip.shown, true, "a cut plain step names itself on hover")
eq(env.tooltip.lines[1].left, longStep); eq(#env.tooltip.lines, 1); env.Fire(step, "OnLeave")
env.atlases["achievementcompare-GreenCheckmark"] = {}
step:Update({ id = 7, name = "S", state = "done", rep = 50 }, 1, stepFm, { selected = {} })
eq(step.mark.atlas, "achievementcompare-GreenCheckmark"); eq(step.mark.width, 9); eq(step.mark.height, 11, "the green check at its native 9x11")
env.atlases["ui-questtracker-tracker-check"] = {}
step:Update({ id = 7, name = "S", state = "done", rep = 50 }, 1, stepFm, { selected = {} })
eq(step.mark.atlas, "ui-questtracker-tracker-check", "the tracker check first"); eq(step.mark.width, 14); eq(step.mark.height, 14, "drawn 14 below its native 19")

step:Update({ id = 8, name = "T", state = "todo", rep = 150 }, 3, stepFm, { selected = {} })
eq(step.markKind, "todo"); eq(step.mark.colorTexture[1], 0.5, "a grey dot without the nub atlas"); eq(step.mark.width, 4); eq(step.mark.height, 4)
eq(step.num.text, "3."); eq(step.rep.text, "+150"); eq(step.rep.textColor[2], 1, "a todo step's rep in green")
picked = nil; env.Fire(step, "OnClick"); eq(picked, nil, "a step without a record does nothing")
env.Fire(step, "OnEnter"); eq(step.hl.shown, false, "an inert step does not light up")
eq(env.tooltip.lines[1].left, "T", "an inert step's tooltip names it"); eq(env.tooltip.lines[2].left, "+150 reputation")
env.Fire(step, "OnLeave"); eq(env.tooltip.shown, false)
env.atlases["ui-questtracker-objective-nub"] = {}
step:Update({ id = 8, name = "T", state = "todo", rep = 0 }, 10, stepFm, { selected = {} })
eq(step.mark.atlas, "ui-questtracker-objective-nub"); eq(step.mark.width, 14)
eq(step.num.text, "10."); eq(anchor(step.title, "LEFT")[4], 31, "two-digit numbers do not push the name")
eq(step.rep.text, "+0"); eq(step.rep.textColor[1], 0.5, "+0 in grey")
step:Update({ id = 8, name = "T", state = "todo", rep = -50 }, 3, stepFm, { selected = {} })
eq(step.rep.text, "-50"); eq(step.rep.textColor[1], 1); eq(step.rep.textColor[2], 0.1, "a loss in red")
step:Update({ id = 8, name = "T", state = "todo" }, 3, stepFm, { selected = {} })
eq(step.rep.text, "?"); eq(step.rep.textColor[1], 0.5, "unknown in grey")
env.Fire(step, "OnEnter"); eq(env.tooltip.lines[2].left, "No reward data"); env.Fire(step, "OnLeave")

step:Update({ id = 7, name = "S", state = "current", rep = 50 }, 2, stepFm, { selected = { [576] = 7 } }, 7)
eq(step.markKind, "current"); eq(step.mark.file, "Interface\\GossipFrame\\AvailableQuestIcon", "the current step shows its quest icon")
eq(step.mark.width, 14); eq(step.title.alpha, 1, "the current step is white"); eq(step.num.alpha, 1)
eq(step.hl.shown, false, "the representative's step stays unlit: its row carries the selection")
step:Update({ id = 7, name = "S", state = "current", rep = 50 }, 2, stepFm, { selected = { [576] = 7 } }, 6)
eq(step.hl.shown, true, "a selected step other than the representative is highlighted")
env.Fire(step, "OnEnter"); eq(env.tooltip.shown, false, "a selectable step needs no tooltip"); env.Fire(step, "OnLeave")
stepFm.recs[7].inProgress = true
step:Update({ id = 7, name = "S", state = "current", rep = 50 }, 2, stepFm, { selected = {} })
eq(step.mark.file, "Interface\\GossipFrame\\ActiveQuestIcon", "in the log: the ? icon"); eq(step.mark.desaturated, true, "grey until complete")
stepFm.recs[7].complete = true
step:Update({ id = 7, name = "S", state = "current", rep = 50 }, 2, stepFm, { selected = {} })
eq(step.mark.desaturated, false, "gold when ready to turn in"); stepFm.recs[7].complete = nil
stepFm.recs[7].inProgress = nil

stepFm.recs[9] = { id = 9, name = "U", rep = 200, level = 40, canStart = false }
step:Update({ id = 9, name = "U", state = "todo", rep = 200, ownGate = true, gateReason = "Requires Honored" }, 3, stepFm, { selected = {} })
eq(step.markKind, "gate"); eq(step.mark.file, "Interface\\LFGFrame\\UI-LFG-ICON-LOCK", "an own gate shows the lock"); eq(step.mark.width, 14)
env.Fire(step, "OnEnter"); eq(env.tooltip.lines[1].left, "U"); eq(env.tooltip.lines[2].left, "Requires Honored", "the gate in the tooltip"); env.Fire(step, "OnLeave")
step:Update({ id = 8, name = "T", state = "todo", rep = 150 }, 3, stepFm, { selected = {} })
eq(step.markKind, "todo", "a recycled gate step shows the nub"); eq(step.mark.atlas, "ui-questtracker-objective-nub")
step:Update({ id = 7, name = "S", state = "done", rep = 50 }, 1, stepFm, { selected = {} })
eq(step.mark.atlas, "ui-questtracker-tracker-check", "a recycled step shows the check again")

eq(step.loss.shown, false)
step:Update({ id = 8, name = "T", state = "todo", rep = 100, losses = { { id = 92, name = "Magram Clan Centaur", amount = 100 } } }, 3, stepFm, { selected = {} })
eq(step.loss.shown, true, "a step lowering another faction shows the warning"); eq(step.loss.width, 12); eq(step.loss.height, 12)
eq(anchor(step.loss, "RIGHT")[2], step.rep); eq(anchor(step.loss, "RIGHT")[4], -3)
eq(step.repSlot.shown, false); eq(step.repSlot.text, "+00,000"); eq(step.repSlot.font[2], 10, "the slot in the step's small role")
eq(step.rep.width, 35, "a fixed rep column")
step:Update({ id = 8, name = "T", state = "todo", rep = 10725, losses = { { id = 92, name = "Magram Clan Centaur", amount = 100 } } }, 3, stepFm, { selected = {} })
eq(step.rep.width, 35, "a wider rep keeps the warning in the same column")
eq(anchor(step.loss.icon, "CENTER")[2], step.loss); eq(anchor(step.loss.icon, "CENTER")[5], 0)
eq(anchor(step.title, "RIGHT")[2], step.loss, "the name stops before the warning"); eq(anchor(step.title, "RIGHT")[4], -6)
env.Fire(step.loss, "OnEnter"); eq(env.tooltip.lines[1].left, "Lowers reputation"); eq(env.tooltip.lines[2].left, "Magram Clan Centaur -100"); env.Fire(step.loss, "OnLeave")
step:Update({ id = 8, name = "T", state = "todo", rep = 100 }, 3, stepFm, { selected = {} })
eq(step.loss.shown, false); eq(anchor(step.title, "RIGHT")[2], step.rep, "the name stops before the rep")

step:Update({ id = 8, name = "T", state = "todo", rep = 100 }, nil, stepFm, { selected = {} })
eq(step.num.text, "", "branch steps carry no number")

stepFm.extra = { [10] = { id = 10, name = "Assault", rep = 0, level = 30, outside = true, canStart = true } }
step:Update({ id = 10, name = "Assault", state = "todo", rep = 0 }, 2, stepFm, { selected = {} })
eq(step.inert, false, "an outside step with a record is clickable")
env.Fire(step, "OnClick"); eq(picked, 10, "it selects the outside record")
env.Fire(step, "OnEnter"); eq(step.hl.shown, true, "and lights up on hover"); env.Fire(step, "OnLeave")

local also = UIR.AlsoLabel(UIParent)
eq(also.height, 18); eq(also.label.text, "Also unlocks"); eq(anchor(also.label, "LEFT")[4], 31, "at the step name x")
eq(also.label.font[2], 10); eq(also.label.textColor[1], 0.5, "grey")
also:SetRowWidth(292); eq(also.width, 292)
env.Restore()
