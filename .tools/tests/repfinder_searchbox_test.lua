local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "SearchBox" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/Logic/Grouping.lua"); addon("Features/RepFinder/State.lua")
for _, f in ipairs({ "Style", "SearchBox" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local function Anchor(f, point) for _, pt in ipairs(f.points) do if pt[1] == point then return pt end end end

local searches = {}
local host = ns.RepFinder.UI.SearchBox(UIParent, function(t) searches[#searches + 1] = t end)
local box = host.box
eq(host.kind, "Button")
eq(box:GetParent(), host); eq(box.template, "SearchBoxTemplate"); eq(box.autoFocus, false); eq(box.maxLetters, 40)
local tl, br = Anchor(box, "TOPLEFT"), Anchor(box, "BOTTOMRIGHT")
eq(tl[2], host); eq(br[2], host); ok(tl[4] >= 0 and tl[5] <= 0 and br[4] <= 0 and br[5] >= 0, "the box sits inside the host")
eq(box.placeholder, nil, "the template's instructions are the placeholder")
eq(box.Instructions.text, "Search factions"); eq(box.Instructions.shown, true)
local function Size(fs) return fs.font and fs.font[2] or (fs.fontObject and fs.fontObject == _G.GameFontHighlight and 12) end
eq(Size(box), 12, "typed text is body"); eq(Size(box.Instructions), 12, "and so is the placeholder")
eq(box.textColor[1], (ns.UI.Style.Color("white"))); eq(box.Instructions.textColor[1], (ns.UI.Style.Color("grey")), "placeholder grey")
env.Fire(host, "OnClick"); eq(box:HasFocus(), true, "a click on the host focuses the box"); box:ClearFocus()
local boxEnter = 0
box:HookScript("OnEnter", function() boxEnter = boxEnter + 1 end)
env.Fire(box, "OnEnter"); eq(host.highlightLocked, true, "hovering the field lights the host")
eq(boxEnter, 1, "the box keeps its own OnEnter")
env.Fire(box, "OnLeave"); eq(host.highlightLocked, false, "and leaving it unlights the host")
box:SetText("tim"); env.Fire(box, "OnTextChanged", true)
eq(searches[1], "tim", "every change searches"); eq(box.Instructions.shown, false, "the template's handler still runs")
eq(box.clearButton.shown, true, "and shows the clear button")
box:SetFocus(); env.Fire(box, "OnEscapePressed")
eq(box.text, "", "Escape clears"); eq(searches[2], "", "and searches again"); eq(box:HasFocus(), false, "and releases focus")
env.Fire(box, "OnEscapePressed"); eq(#searches, 2, "Escape on an empty box does not search")
box:SetText("x"); env.Fire(box, "OnTextChanged", false); eq(#searches, 2, "programmatic changes do not search")
box:SetFocus(); box.clearButton:Click()
eq(box.text, ""); eq(searches[3], "", "the clear button searches again"); eq(box:HasFocus(), false)
eq(box.Instructions.shown, true); eq(box.clearButton.shown, false)
box:SetFocus(); box.clearButton:Click(); eq(#searches, 3, "the clear button on an empty box does not search")
host:Sync("Arg"); eq(box.text, "Arg", "Sync sets the text")
box:SetText("Arg "); host:Sync("Arg"); eq(box.text, "Arg ", "Sync keeps a trailing space")
host:Sync(nil); eq(box.text, "", "and clears")

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
local skinnedBox = ns.RepFinder.UI.SearchBox(UIParent, function() end)
local boxes, buttons = {}, {}
register({ EditBox = function(f) boxes[f] = true end, Button = function(f) buttons[f] = true end, Panel = function() end })
ok(buttons[skinnedBox], "EUI skins the search host as a button"); eq(boxes[skinnedBox.box], nil, "never as an edit box")
local sb = skinnedBox.box
eq(sb.Left.shown, false); eq(sb.Middle.shown, false); eq(sb.Right.shown, false, "template caps hide")
eq(sb.searchIcon.shown, true, "the magnifier stays"); eq(sb.clearButton:GetParent(), sb)
_G.EllesmereUI = nil

env.Restore()
