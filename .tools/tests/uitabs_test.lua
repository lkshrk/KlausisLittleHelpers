local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
local function Load(withEUI)
    ns = { Data = {} }
    register = nil
    _G.EllesmereUI = withEUI and { RegisterSkin = function(_, fn) register = fn end } or nil
    addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs({ "Palette", "Textures", "Style", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "Button", "IconButton", "ScrollArea", "Section", "RequirementLine" }) do
        addon("Core/UI/" .. f .. ".lua")
    end
end
local function Facade(opts)
    local S = { tabs = {}, buttons = {}, selection = {} }
    S.Button = function(b) S.buttons[b] = true end
    if opts.tabError then S.Tab = function() error("tab boom") end
    elseif not opts.noTab then S.Tab = function(b) S.tabs[b] = (S.tabs[b] or 0) + 1 end end
    if opts.selection then S.SetTabSelection = function(b, on) S.selection[b] = on end end
    return S
end

Load(false)
local bare = ns.UI.Style.Button(UIParent, { text = "Quests", tab = true })
bare:SetPressed(true)
eq(bare.highlightLocked, true, "without EUI a tab button keeps its pressed highlight")
eq(bare.Left.alpha, 1, "and its own art")
eq(bare.Text.alpha, 1, "and its own label")
eq(ns.UI.IsSkinnedTab(bare), false)

Load(true)
local UI = ns.UI
local early = UI.Style.Button(UIParent, { text = "Quests", tab = true })
local other = UI.Style.Button(UIParent, { text = "Rewards", tab = true })
local plain = UI.Style.Button(UIParent, { text = "Route" })
early:SetPressed(true)
other:SetPressed(false)
local S = Facade({ selection = true })
register(S)
eq(S.tabs[early], 1, "a tab button made before the skin becomes an EUI tab")
eq(S.buttons[early], nil, "and never an EUI button, whose skin would block the tab")
eq(S.buttons[plain], true, "a plain button stays an EUI button")
eq(S.tabs[plain], nil)
eq(S.selection[early], true, "the pressed tab shows selected at registration")
eq(S.selection[other], false, "the other tab shows unselected")
for _, k in ipairs({ "Left", "Middle", "Right" }) do eq(early[k].alpha, 0, "the template art " .. k .. " is hidden, since the template sets its texture again on show") end
ok(UI.IsSkinnedTab(early), "the button reports itself as a skinned tab")
eq(early.Text.alpha, 0, "the Blizzard label is hidden; EUI draws its own label in a font string of its own")
eq(early.highlightLocked, false, "a tab pressed before the skin drops its locked highlight")
early.Text:SetFontObject({})
early:SetEnabled(false); early:SetEnabled(true)
eq(early.Text.alpha, 0, "a font object swap or enable change leaves the Blizzard label hidden")
early:SetPressed(false)
other:SetPressed(true)
eq(S.selection[early], false, "selection follows SetPressed")
eq(S.selection[other], true)
eq(other.highlightLocked, false, "SetPressed on a skinned tab does not lock the highlight")
local late = UI.Style.Button(UIParent, { text = "Late", tab = true })
eq(S.tabs[late], 1, "a tab made while skinned becomes an EUI tab at once")
eq(S.selection[late], false, "unselected until pressed")
for _, k in ipairs({ "Left", "Middle", "Right" }) do eq(late[k].alpha, 0, "a tab made while skinned hides its template art " .. k) end
eq(late.Text.alpha, 0, "and its Blizzard label")

Load(true)
local old = ns.UI.Style.Button(UIParent, { text = "Rep", tab = true })
local oldOther = ns.UI.Style.Button(UIParent, { text = "Favor", tab = true })
old:SetPressed(true)
local S9 = Facade({})
register(S9)
eq(old.isSelected, true, "without SetTabSelection the pressed state drives EUI's own selection flag")
eq(oldOther.isSelected, false)
old:SetPressed(false)
oldOther:SetPressed(true)
eq(old.isSelected, false, "and follows SetPressed")
eq(oldOther.isSelected, true)
eq(S9.tabs[old], 3, "each change repaints the tab through S.Tab")

Load(true)
local noTab = ns.UI.Style.Button(UIParent, { text = "Rep", tab = true })
local S0 = Facade({ noTab = true })
register(S0)
eq(S0.buttons[noTab], true, "a skin without Tab skins the tab button as a button")
eq(ns.UI.IsSkinnedTab(noTab), false)
eq(noTab.Left.alpha, 1, "and leaves its art to the button skin")

Load(true)
local broken = ns.UI.Style.Button(UIParent, { text = "Rep", tab = true })
local SE = Facade({ tabError = true })
local reported = 0
local savedHandler = rawget(_G, "geterrorhandler")
_G.geterrorhandler = function() return function() reported = reported + 1 end end
register(SE)
_G.geterrorhandler = savedHandler
eq(SE.buttons[broken], true, "a tab skin that errors falls back to the button skin")
eq(reported, 1, "and its error is reported")
eq(ns.UI.IsSkinnedTab(broken), false, "and the button is not a skinned tab")
eq(broken.Text.alpha, 1, "keeping its Blizzard label")
broken:SetPressed(true)
eq(broken.highlightLocked, true, "and its pressed highlight")

Load(true)
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua"); addon("Features/RepFinder/State.lua")
addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Features/RepFinder/Map.lua"); addon("Features/RepFinder/Vendors.lua"); addon("Features/RepFinder/RewardItems.lua"); addon("Features/RepFinder/MapMarks.lua"); setfenv(assert(loadfile(".tools/tests/repfinder_givers_load.lua")), getfenv(1))()
for _, f in ipairs({ "Style", "Crest", "TopFrame", "QuestRow", "StepRow", "QuestList", "ItemEntry", "DetailBody", "DetailMapButton", "DetailPage", "VendorLine", "RewardsPage", "PageActions", "WritLink", "FactionPage" }) do
    addon("Features/RepFinder/UI/" .. f .. ".lua")
end
ns.GetSettings = function() return { collapsed = {} } end
local SR = Facade({ selection = true })
local R = ns.RepFinder
local page = R.UI.FactionPage(UIParent, setmetatable({}, { __index = function() return function() end end }))
register(SR)
local q = { id = 100, name = "Q100", rep = 100, requirements = {}, items = {}, chain = {}, giver = { name = "G", zone = "Felwood" }, canStart = true }
page:Update({ faction = { id = 576, name = "Timbermaw Hold", icon = "x" }, standing = { label = "Neutral", reaction = 4, cur = 1, max = 3000 },
    recs = { [100] = q }, total = 1, done = 0, available = 1, groups = { zones = { { name = "Felwood", quests = { q } } }, repeatable = {}, later = {} } },
    { selected = { [576] = 100 }, expanded = {} })
eq(SR.tabs[page.questsButton], nil, "Quests is a button like Factions, not an EUI tab")
eq(SR.buttons[page.questsButton], true); eq(SR.buttons[page.rewardsButton], true)
eq(page.questsButton.highlightLocked, true, "Quests shows pressed on the quests view")
eq(page.rewardsButton.highlightLocked, false)
env.Fire(page.rewardsButton, "OnClick")
eq(page.questsButton.highlightLocked, false, "the pressed state follows the view to Rewards")
eq(page.rewardsButton.highlightLocked, true)
env.Fire(page.questsButton, "OnClick")
eq(page.questsButton.highlightLocked, true, "and back to Quests")

_G.EllesmereUI = nil
env.Restore()
