local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton", "Window" }) do addon("Core/UI/" .. f .. ".lua") end
local UI, P = ns.UI, ns.UI.Palette
local function near(a, b, msg) ok(math.abs(a - b) < 1e-6, (msg or "near") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local settings = { Demo = { windowPoint = "broken" } }
ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
_G.UISpecialFrames = { "GameMenuFrame" }
local back, hidden, shownCount = true, 0, 0
local w = ns.UI.Window({ name = "KLHDemoWindow", title = "Rep Finder", settingsKey = "Demo",
    onEscape = function() return back end, onHide = function() hidden = hidden + 1 end,
    onShow = function() shownCount = shownCount + 1 end })
eq(w.dontSavePosition, true, "named window opts out of the client layout cache")
eq(shownCount, 0, "building the window does not call onShow")
eq(w.width, 850); eq(w.height, 590); eq(w.shown, false); eq(w.scale, nil, "an unscaled window keeps its scale")
local scaled = ns.UI.Window({ scale = 0.8, width = 1000, height = 700 })
eq(scaled:GetScale(), 0.8, "scale applies to the whole window"); eq(scaled.width, 1000); eq(scaled.height, 700)
eq(w.points[1][1], "CENTER", "malformed saved point centres the window")
ok(w.body ~= nil and w.title.text == "Rep Finder")
eq(w.close.template, "UIPanelCloseButtonNoScripts", "unskinned close is Blizzard's")
eq(w.strata, "MEDIUM", "below the world map (HIGH)"); eq(w.toplevel, true); eq(w.movable, true); eq(w.clamped, true); eq(_G.KLHDemoWindow, w)
eq(w.titleBar.height, 40); eq(w.titleBar.parent, w); eq(w.body.parent, w)
eq(select(2, w.title:GetFont()), 12, "body title"); near(w.title.textColor[1], P.text2[1], "title colour")
eq(w.titleBar.drag[1], "LeftButton"); eq(w.close.width, 24)
local function solid(f, color)
    for _, c in ipairs(f.children) do
        if c.colorTexture and c.layer == "BACKGROUND" and c.colorTexture[1] == color[1] and c.colorTexture[2] == color[2] then return c end
    end
end
ok(solid(w, P.bg), "window background"); ok(solid(w.titleBar, P.panel), "title bar background")
local line
for _, c in ipairs(w.titleBar.children) do
    if c.colorTexture and c.colorTexture[1] == P.lineSoft[1] then line = c end
end
ok(line, "title bar bottom line")
w:Show(); eq(w.keyboard, true); eq(w.propagate, true); eq(shownCount, 1, "onShow runs on show")
env.Fire(w, "OnKeyDown", "ESCAPE"); eq(w.propagate, false); eq(w.shown, true, "escape went back one level"); eq(hidden, 0)
env.Fire(w, "OnKeyDown", "W"); eq(w.propagate, true)
back = nil; env.Fire(w, "OnKeyDown", "ESCAPE"); eq(w.shown, false); eq(hidden, 1)
w:Show(); env.combat = true; w.propagate = "untouched"
env.Fire(w, "OnKeyDown", "ESCAPE"); eq(w.propagate, "untouched", "no keyboard calls in combat"); eq(w.shown, true)
env.Fire(w, "OnKeyDown", "W"); eq(w.propagate, "untouched", "other keys in combat do nothing")
w:Hide(); w.keyboard = nil; local shownBefore = shownCount; w:Show(); eq(w.keyboard, nil, "showing in combat skips the keyboard calls"); eq(w.shown, true)
eq(shownCount, shownBefore + 1, "onShow runs in combat too")
env.combat = false
w:Hide(); w:Show(); eq(w.keyboard, true, "out of combat the keyboard is enabled again")
w.GetPoint = function() return "TOPLEFT", UIParent, "TOPLEFT", 100, -50 end
env.Fire(w.titleBar, "OnDragStart"); eq(w.moving, true)
env.Fire(w.titleBar, "OnDragStop")
eq(w.moving, false)
local saved = settings.Demo.windowPoint
eq(saved[1], "TOPLEFT"); eq(saved[2], "TOPLEFT"); eq(saved[3], 100); eq(saved[4], -50); eq(#saved, 4)
w.GetPoint = nil
settings.Demo.windowPoint = { "BOTTOM", "BOTTOM", 0, 40 }; w:RestorePosition(); eq(w.points[#w.points][1], "BOTTOM")
eq(#w.points, 1, "restoring replaces the old anchor"); eq(w.points[1][5], 40)
for _, bad in ipairs({ { "NOPE", "NOPE", 1, 2 }, { "TOP", "TOP", "1", 2 }, { "TOP" }, 5, {} }) do
    settings.Demo.windowPoint = bad; w:RestorePosition(); eq(w.points[1][1], "CENTER", "bad saved point centres")
    eq(#w.points, 1)
end
local before = hidden
env.Fire(w.close, "OnClick"); eq(w.shown, false); eq(hidden, before + 1, "onHide runs on close")
w:Toggle(); eq(w.shown, true); w:Toggle(); eq(w.shown, false)
w:SetTitle("Other"); eq(w.title.text, "Other")

-- keyboard must never rest swallowed
local function swallowed(f) return f.keyboard == true and f.propagate == false end
back = true; w:Show(); env.Fire(w, "OnKeyDown", "ESCAPE"); eq(w.propagate, false, "swallowed while handling")
env.RunTimers(); eq(w.propagate, true, "handled escape restores propagation next frame")
w:Hide(); eq(w.keyboard, false, "hide out of combat disables the keyboard")
back = true; w:Show(); env.Fire(w, "OnKeyDown", "ESCAPE"); env.combat = true; env.RunTimers()
ok(w.propagate == false, "timer cannot call keyboard APIs in combat")
w:Hide(); eq(w.keyboard, true, "hiding in combat cannot touch the keyboard")
env.combat = false; env.FireEvent("PLAYER_REGEN_ENABLED")
ok(not swallowed(w), "leaving combat clears the stale state"); eq(w.keyboard, false, "hidden window drops the keyboard after combat")
env.combat = true; w:Show(); env.combat = false; env.FireEvent("PLAYER_REGEN_ENABLED")
eq(w.keyboard, true); eq(w.propagate, true, "window shown in combat gets its keyboard after combat")
w:Hide(); w:Show(); ok(not swallowed(w), "hide/show cycle"); w:Hide(); ok(not swallowed(w))

local createFrame = _G.CreateFrame
local keyboardCalls = 0
_G.CreateFrame = function(...)
    local frame = createFrame(...)
    if select(2, ...) == "KLHQuietTestWindow" then
        for _, name in ipairs({ "RegisterEvent", "EnableKeyboard", "SetPropagateKeyboardInput" }) do
            local original = frame[name]
            frame[name] = function(self, ...)
                keyboardCalls = keyboardCalls + 1
                return original(self, ...)
            end
        end
    end
    return frame
end
local quiet = UI.Window({ name = "KLHQuietTestWindow", keyboard = false, settingsKey = "Route",
    defaultPoint = { "TOPRIGHT", "TOPRIGHT", -80, -260 }, closeTooltip = "Hide the window. The route keeps going." })
_G.CreateFrame = createFrame
quiet:Show(); ok(quiet.keyboard ~= true); eq(quiet:GetScript("OnKeyDown"), nil)
local function Special(name)
    local n = 0
    for _, v in ipairs(_G.UISpecialFrames) do if v == name then n = n + 1 end end
    return n
end
env.combat = false
eq(Special("KLHDemoWindow"), 0, "out of combat Escape stays the window's own")
env.Fire(w, "OnEvent", "PLAYER_REGEN_DISABLED"); env.Fire(w, "OnEvent", "PLAYER_REGEN_DISABLED")
eq(Special("KLHDemoWindow"), 1, "in combat the game's Escape closes it, listed once")
eq(quiet:IsEventRegistered("PLAYER_REGEN_DISABLED"), false, "a window without keyboard handling does not watch combat")
env.combat = true
local quietFought = UI.Window({ name = "KLHQuietCombatWindow", keyboard = false, settingsKey = "Demo" })
quietFought:Show()
env.combat = false
eq(Special("KLHQuietCombatWindow"), 0, "and is never listed, even when built in combat")
env.Fire(w, "OnEvent", "PLAYER_REGEN_ENABLED")
eq(Special("KLHDemoWindow"), 0, "and leaves the list after combat")
eq(Special("GameMenuFrame"), 1, "the game's own entries stay")
env.combat = true
local fought = ns.UI.Window({ name = "KLHCombatTestWindow", settingsKey = "Demo" })
eq(Special("KLHCombatTestWindow"), 1, "a window first built in combat closes on Escape in that fight")
env.combat = false
env.Fire(fought, "OnEvent", "PLAYER_REGEN_ENABLED")
eq(Special("KLHCombatTestWindow"), 0)
eq(quiet.points[1][1], "TOPRIGHT"); eq(quiet.points[1][4], -80); eq(quiet.points[1][5], -260)
env.Fire(quiet.close, "OnEnter"); eq(env.tooltip.text, "Hide the window. The route keeps going.")
quiet.keyboard = nil; quiet:Hide(); eq(quiet.keyboard, nil, "quiet hide never touches keyboard")
eq(quiet:IsEventRegistered("PLAYER_REGEN_ENABLED"), false, "quiet window does not register regeneration")
env.combat = true; quiet:Show(); quiet:Hide(); quiet:Show()
eq(quiet.keyboard, nil, "quiet window avoids keyboard calls in combat")
env.combat = false; env.FireEvent("PLAYER_REGEN_ENABLED")
eq(quiet.keyboard, nil, "quiet window avoids keyboard calls after regeneration")
quiet:Hide(); eq(quiet.keyboard, nil, "quiet window remains keyboard-free after regeneration")
eq(keyboardCalls, 0, "quiet window never registers events or changes keyboard input")
UI.SkinMedia = function(rel) return "Skin\\" .. rel end
local sk = UI.Window({ name = "KLHSkinnedWindow", title = "x", width = 300, height = 200 })
eq(sk.width, 300); eq(sk.height, 200)
eq(sk.close.template, nil); eq(sk.close.icon.file, "Skin\\icons\\eui-close.png", "skinned close is an IconButton")
local skTip = UI.Window({ closeTooltip = "Hide the window. The route keeps going." })
_G.GameTooltip:Hide()
env.tooltip.text = "stale"
env.Fire(skTip.close, "OnEnter")
eq(env.tooltip.shown, true, "skinned close shows tooltip")
eq(env.tooltip.owner, skTip.close, "tooltip belongs to the skinned close")
eq(env.tooltip.text, "Hide the window. The route keeps going.", "skinned close supplies tooltip text")
env.Fire(skTip.close, "OnLeave"); eq(env.tooltip.shown, false, "skinned close hides tooltip")
sk:Show(); eq(sk.shown, true); env.Fire(sk, "OnKeyDown", "ESCAPE"); eq(sk.shown, false, "no onEscape hides")
sk:Show(); sk:Hide(); eq(sk.shown, false, "no onHide is fine")
ok(sk.points[1][1] == "CENTER", "no settings key centres")
eq(UI.Window({}).dontSavePosition, nil, "unnamed window leaves the layout cache alone")
env.Fire(sk.titleBar, "OnDragStop")
eq(settings[""], nil, "no settings key saves nothing")
eq(sk.settings, nil, "no onSettings, no gear")
local opened = 0
local geared = UI.Window({ title = "g", onSettings = function() opened = opened + 1 end })
local gear = geared.settings
ok(gear ~= nil, "onSettings adds a gear"); eq(gear.parent, geared.titleBar)
eq(gear.icon.file, "Skin\\icons\\cogs.png", "skinned gear is EUI's cogs")
eq(gear.width, geared.close.width, "gear as large as the close button")
local gp = gear.points[1]
eq(gp[1], "RIGHT"); eq(gp[2], geared.close); eq(gp[3], "LEFT", "gear sits left of the close button")
env.Fire(gear, "OnEnter"); ok(env.tooltip.shown ~= false, "the gear has a tooltip"); env.Fire(gear, "OnLeave"); eq(env.tooltip.shown, false)
env.Fire(gear, "OnClick"); eq(opened, 1, "gear click calls onSettings")
UI.SkinMedia = nil
env.atlases["GM-icon-settings"] = { width = 16, height = 16 }
eq(UI.Window({ onSettings = function() end }).settings.icon.atlas, "GM-icon-settings", "unskinned gear uses Blizzard's settings atlas")
env.atlases["GM-icon-settings"] = nil
eq(UI.Window({ onSettings = function() end }).settings.icon.file, "Interface\\WorldMap\\GEAR_64GREY", "gear falls back to the world map gear")
local slim = UI.Window({ title = "s", titleHeight = 26, onSettings = function() end })
eq(slim.titleBar.height, 26, "a window can ask for a slim title bar"); eq(slim.titleBar:GetHeight(), 26)
ok(slim.close.width <= 26 and slim.settings.width <= 26, "the title buttons fit a slim bar")
env.Restore()
