KLHSim = {}
local K = KLHSim
local errors = {}

A_Admin.SetManualClock(0)
-- The simulator has no icon list: ambush, vanish and two swords stand in for it.
function GetLooseMacroIcons() end
function GetLooseMacroItemIcons() end
function GetMacroIcons(list) for _, id in ipairs({ 132089, 132331 }) do list[#list + 1] = id end end
function GetMacroItemIcons(list) for _, id in ipairs({ 135274, 135276 }) do list[#list + 1] = id end end
-- The simulator gives plain frames this button method; the game does not.
getmetatable(CreateFrame("Frame")).__index.SetEnabled = nil

-- Lua cuts a long path from the left ("...lausisLittleHelpers/Features/..."), so only its end is matched.
local function Ours(text)
    text = text:gsub("Helpers/tests/", "")
    return text:find("Helpers[%w_]*/") or text:find("Libs/", 1, true) or text:find("%a%-3%.0/")
end

seterrorhandler(function(err)
    local text = tostring(err)
    if Ours(text) then errors[#errors + 1] = text end
end)

local ran = {}
debug.sethook(function()
    local info = debug.getinfo(2, "S")
    local lines = ran[info.source]
    if not lines then
        lines = {}
        ran[info.source] = lines
    end
    lines[info.linedefined] = true
end, "c")

--- Writes every KLH function that ran to the log, for scripts/ui-sim-coverage.py.
function K.WriteCoverage()
    debug.sethook()
    for source, lines in pairs(ran) do
        local file = source:match("/(KlausisLittleHelpers[%a_]*/.+%.lua)$")
        if file then
            for line in pairs(lines) do io.write("KLHRAN ", file, ":", line, "\n") end
        end
    end
    io.flush()
end

function K.Errors()
    local list = table.concat(errors, "\n")
    errors = {}
    return list
end

function K.Pump(seconds)
    for _ = 1, math.ceil((seconds or 1) / 0.05) do A_Admin.AdvanceTime(0.05) end
end

function K.True(value, what)
    if not value then error(what, 2) end
end

function K.Equal(expected, actual, what)
    if expected ~= actual then
        error(("%s: expected %s, got %s"):format(what, tostring(expected), tostring(actual)), 2)
    end
end

function K.Clean(what)
    local found = K.Errors()
    if found ~= "" then error(what .. ": " .. found, 2) end
end

local stubs, cleanups = {}, {}

function K.Stub(owner, key, value)
    stubs[#stubs + 1] = { owner, key, owner[key] }
    owner[key] = value
end

--- Runs fn when the test ends, also when it fails; the last one added runs first.
function K.Later(fn)
    cleanups[#cleanups + 1] = fn
end

--- Whether a visible page title below the frame reads exactly this.
function K.ShowsTitle(frame, text)
    for _, region in ipairs({ frame:GetRegions() }) do
        if region:IsObjectType("FontString") and region:IsVisible() and region:GetText() == text
            and select(2, region:GetFont()) > 13 then return true end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:IsVisible() and K.ShowsTitle(child, text) then return true end
    end
    return false
end

--- A test that cleans up and puts stubbed functions back even when it fails.
function K.Test(name, fn)
    test(name, function()
        K.Errors()
        local ok, err = pcall(fn)
        local undo = cleanups
        cleanups = {}
        for i = #undo, 1, -1 do
            local cleaned, problem = pcall(undo[i])
            if ok and not cleaned then ok, err = false, problem end
        end
        for i = #stubs, 1, -1 do stubs[i][1][stubs[i][2]] = stubs[i][3] end
        stubs = {}
        if not ok then error(err, 0) end
        K.Clean(name)
    end)
end

--- Lines printed to chat while fn runs.
function K.Printed(fn)
    local lines, original = {}, print
    print = function(...) lines[#lines + 1] = tostring((...)) end
    local ok, err = pcall(fn)
    print = original
    if not ok then error(err, 0) end
    return table.concat(lines, "\n")
end

--- Every shown frame below and including root.
function K.Walk(root, found)
    found = found or {}
    if root:IsShown() then
        found[#found + 1] = root
        for _, child in ipairs({ root:GetChildren() }) do K.Walk(child, found) end
    end
    return found
end

--- Hovers every shown frame below root; returns how many react.
function K.HoverAll(root, what)
    local hovered = 0
    for _, frame in ipairs(K.Walk(root)) do
        local enter, leave = frame:GetScript("OnEnter"), frame:GetScript("OnLeave")
        if enter then
            local ok, err = pcall(function()
                enter(frame, true)
                if leave then leave(frame, true) end
            end)
            K.True(ok, what .. ": " .. tostring(err))
            hovered = hovered + 1
        end
    end
    K.Clean(what)
    return hovered
end

function K.EnableBossNotes(on)
    KLH.GetSettings("BossNotes").enabled = on
    KLH.ApplyFeature("BossNotes")
    K.Pump(0.5)
end

function K.WaitForQuestie()
    for _ = 1, 120 do
        if not Questie or Questie.started then return end
        K.Pump(1)
    end
end

--- Leaves only these windows on the screen: first-run windows of other addons would cover them.
function K.Alone(...)
    local keep = {}
    for i = 1, select("#", ...) do keep[select(i, ...) or 0] = true end
    for _, child in ipairs({ UIParent:GetChildren() }) do
        if not keep[child] then child:SetAlpha(0) end
    end
end

function K.Open(page)
    K.WaitForQuestie()
    local settings = page:match("^settings%-(.+)$")
    if page:find("^bossnotes") or settings == "bossnotes" then K.EnableBossNotes(true) end
    if settings then
        KLH.OpenOptions(settings == "bossnotes" and KLH.OptionsPageId("BossNotes") or settings)
    else
        KLH.Hub.Open((page:gsub("%-window$", "")))
    end
    K.Pump(2)
    if page == "bossnotes-window" then
        KLH.RunCommand("notes show")
        K.Pump(0.5)
    end
end
