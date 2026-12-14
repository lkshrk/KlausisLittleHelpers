addon("Core/UI.lua")
addon("Core/UI/Palette.lua")
addon("Core/UI/Style.lua")
local UI = ns.UI
ns.Waypoints = { Provider = function() return {} end }
_G.InCombatLockdown = function() return false end
local lines = UI.PinTooltip("Mason Connery", { x = 0.478, y = 0.552 }, 900)
eq(lines[1].left, "Mason Connery"); eq(lines[1].gold, true)
eq(lines[2].left, "47.8, 55.2" .. UI.Style.SEP .. "15 min away"); eq(lines[2].grey, nil)
eq(lines[3].left, "Click to mark on the map."); eq(lines[3].grey, true)
lines = UI.PinTooltip("NPC", { x = 0, y = 1 }, math.huge)
eq(lines[2].left, "0.0, 100.0")
lines = UI.PinTooltip("NPC", { x = -1, y = 1 }, 120)
eq(lines[2].left, "2 min away")
lines = UI.PinTooltip("NPC", { x = 0.5 }, -1)
eq(#lines, 2); eq(lines[2].left, "Click to mark on the map.")
_G.issecretvalue = function(v) return v == 0.123 end
lines = UI.PinTooltip("NPC", { x = 0.123, y = 0.5 }, 0.123)
eq(#lines, 2)
_G.InCombatLockdown = function() return true end
lines = UI.PinTooltip("NPC", nil, 120)
eq(#lines, 2); eq(lines[2].left, "No map location known.")
ns.Waypoints.Provider = function() return nil end
lines = UI.PinTooltip("NPC", { x = 0.5, y = 0.5 })
eq(lines[3].left, "No waypoint addon or game waypoint to mark with."); eq(lines[4].left, "Runs after combat.")
