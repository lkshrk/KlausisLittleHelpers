local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
local function Load(withEUI)
    ns = { Data = {} }
    register = nil
    _G.EllesmereUI = withEUI and { RegisterSkin = function(_, fn) register = fn end } or nil
    addon("Core/UI.lua"); addon("Core/Theme.lua")
    for _, f in ipairs({ "Palette", "Textures", "Style", "SearchBox", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "IconButton", "ScrollArea", "Section", "RequirementLine" }) do
        addon("Core/UI/" .. f .. ".lua")
    end
    ns.RepFinder = nil
end
local function FlatParts(button)
    local shown = {}
    for _, r in ipairs(button.children) do
        if r.colorTexture and (r.layer == "BACKGROUND" or r.layer == "BORDER" or r.layer == "HIGHLIGHT") and r.shown ~= false then
            shown[r.layer] = (shown[r.layer] or 0) + 1
        end
    end
    return ("fill %d, border %d, wash %d"):format(shown.BACKGROUND or 0, shown.BORDER or 0, shown.HIGHLIGHT or 0)
end
local FLAT = "fill 1, border 4, wash 1"
local function Buttons()
    local bare = CreateFrame("Button", nil, UIParent)
    ns.UI.FlatButton(bare)
    return { ["text button"] = ns.UI.Style.Button(UIParent, { text = "Quests" }), ["search box"] = ns.UI.SearchBox(UIParent, 100, 22, "Search"), ["bare button"] = bare }
end

Load(false)
for name, b in pairs(Buttons()) do eq(FlatParts(b), FLAT, name .. " is flat without EUI") end
local plain = ns.UI.Style.Button(UIParent, { text = "Quests" })
for _, k in ipairs({ "Left", "Middle", "Right" }) do eq(plain[k].alpha, 0, "the template art " .. k .. " gives way to the flat look") end
eq(plain.Text.alpha, 1, "the label stays")
eq(rawget(plain, "pressedFill"), nil, "no fill until it is pressed")
plain:SetPressed(true); eq(plain.pressedFill:IsShown(), true, "the pressed one is filled")
plain:SetPressed(false); eq(plain.pressedFill:IsShown(), false, "and drops the fill when released")

Load(true)
local early = Buttons()
early["text button"]:SetPressed(true)
for name, b in pairs(early) do eq(FlatParts(b), FLAT, name .. " is flat until EUI registers") end
register({ GetAccentColor = function() return 0.6, 0.4, 0.3 end, GetPanelColor = function() return 0.08, 0.08, 0.08, 0.92 end })
for name, b in pairs(early) do eq(FlatParts(b), FLAT, name .. " built early stays flat with EUI") end
for name, b in pairs(Buttons()) do eq(FlatParts(b), FLAT, name .. " built late is flat too") end
eq(early["text button"].pressedFill:IsShown(), true, "the pressed fill stays")
eq(early["text button"].pressedFill.colorTexture[1], 0.6, "in EUI's accent")

Load(true)
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua"); addon("Features/RepFinder/State.lua")
addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Features/RepFinder/Map.lua"); addon("Features/RepFinder/Vendors.lua"); addon("Features/RepFinder/RewardItems.lua"); addon("Features/RepFinder/MapMarks.lua"); setfenv(assert(loadfile(".tools/tests/repfinder_givers_load.lua")), getfenv(1))()
for _, f in ipairs({ "Style", "Crest", "TopFrame", "QuestRow", "StepRow", "QuestList", "ItemEntry", "DetailBody", "DetailMapButton", "DetailPage", "VendorLine", "RewardsPage", "PageActions", "WritLink", "FactionPage" }) do
    addon("Features/RepFinder/UI/" .. f .. ".lua")
end
ns.GetSettings = function() return { collapsed = {} } end
local R = ns.RepFinder
local page = R.UI.FactionPage(UIParent, setmetatable({}, { __index = function() return function() end end }))
register({})
local q = { id = 100, name = "Q100", rep = 100, requirements = {}, items = {}, chain = {}, giver = { name = "G", zone = "Felwood" }, canStart = true }
page:Update({ faction = { id = 576, name = "Timbermaw Hold", icon = "x" }, standing = { label = "Neutral", reaction = 4, cur = 1, max = 3000 },
    recs = { [100] = q }, total = 1, done = 0, available = 1, groups = { zones = { { name = "Felwood", quests = { q } } }, repeatable = {}, later = {} } },
    { selected = { [576] = 100 }, expanded = {} })
eq(page.questsButton.highlightLocked, true, "Quests shows pressed on the quests view")
eq(page.rewardsButton.highlightLocked, false)
env.Fire(page.rewardsButton, "OnClick")
eq(page.questsButton.highlightLocked, false, "the pressed state follows the view to Rewards")
eq(page.rewardsButton.highlightLocked, true)
env.Fire(page.questsButton, "OnClick")
eq(page.questsButton.highlightLocked, true, "and back to Quests")

_G.EllesmereUI = nil
env.Restore()
