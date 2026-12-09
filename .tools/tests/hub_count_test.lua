local F = assert(loadfile(".tools/tests/frames.lua"))()
F.Install()
local errors = {}
_G.geterrorhandler = function() return function(e) errors[#errors + 1] = tostring(e) end end
_G.UISpecialFrames = {}
ns.LABEL = "Klausi's Little Helpers"
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ZoneHeader", "EmptyState", "Window" }) do addon("Core/UI/" .. f .. ".lua") end
local HF = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))()
local fx = HF.Install({ noToday = true, noHelpers = true })
local Hub = ns.Hub

local function Section(id, count)
    return {
        id = id, group = "go", order = 10, title = id, count = count,
        build = function(host, w, h)
            local page = CreateFrame("Frame", nil, host)
            page:SetAllPoints(host)
            page:SetSize(w, h)
            return page
        end,
        show = function() end,
    }
end

local function Line(title)
    for _, line in ipairs(Hub.Frame().rail.lines) do
        if line:IsShown() and line.title.text == title then return line end
    end
end

fx.Register(Section("numeric", function() return 5 end))
fx.Register(Section("badstyle", function() return "x", {} end))
fx.Register(Section("throws", function() error("count failed") end))
fx.Register(Section("done", function() return "9/9", "done" end))
fx.Register(Section("empty", function() return "", "done" end))
Hub.Open("numeric")

local numeric, bad, throws, done, empty = Line("numeric"), Line("badstyle"), Line("throws"), Line("done"), Line("empty")
eq(numeric.count:IsShown(), false, "a numeric count draws nothing")
eq(bad.count:IsShown(), true); eq(bad.count:GetText(), "x"); eq(bad.doneIcon:IsShown(), false)
local r, g, b = ns.UI.Style.Color("grey")
ok(bad.count.textColor[1] == r and bad.count.textColor[2] == g and bad.count.textColor[3] == b, "a bad style is grey")
eq(throws.count:IsShown(), false, "a throwing count draws no count")
eq(#errors, 1, "only the throwing count reached the handler")
eq(done.doneIcon:IsShown(), true); eq(done.count:IsShown(), false)
eq(empty.doneIcon:IsShown(), false, "done without text draws no check"); eq(empty.count:IsShown(), false)
