local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "FilterButton", "Menu" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI
local function Anchor(f, point) for _, pt in ipairs(f.points) do if pt[1] == point then return pt end end end

local menus, tips, picked = {}, {}, {}
local realDropdown, realTip = UI.DropdownMenu, UI.ShowLinesTooltip
UI.DropdownMenu = function(anchor, items) menus[#menus + 1] = { anchor = anchor, items = items } end
UI.ShowLinesTooltip = function(_, lines) tips[#tips + 1] = lines end

local CHOICES = {
    { key = "mine", text = "My professions", short = "Mine", disabled = true },
    { key = "all", text = "All professions", short = "All" },
    { divider = true },
    { key = 165, text = "Leatherworking", button = "Leatherworking", right = "3 notes" },
}
local built = 0
local b = UI.FilterButton(UIParent, { label = "Profession", arrow = true, choices = function() built = built + 1; return CHOICES end,
    onPick = function(key) picked[#picked + 1] = key end, detail = function(key) return key == "all" and "Every profession." or nil end })
eq(b.bandDropdown, true, "a band knows it as a dropdown"); eq(b:GetHeight(), 22); eq(b.label, "Profession")
b:SetState("all")
eq(b.text, "Profession: All", "the label and the short form of the choice"); eq(b.filterKey, "all")
local width = b:GetWidth()
eq(width, 5 * #"Profession: Mine" + 24 + 16, "as wide as its widest choice, the padding and the arrow")
b:SetState("mine"); eq(b.text, "Profession: Mine"); eq(b:GetWidth(), width, "one width for every choice")
b:SetState(165); eq(b.text, "Leatherworking", "a choice may name the whole button"); eq(b:GetWidth(), width)
b:SetState("gone"); eq(b.filterKey, "mine", "an unknown key falls back to the first choice")
ok(b.arrow:IsShown(), "without the atlas the arrow draws from its file")
local label = b:GetFontString()
eq(Anchor(label, "CENTER")[4], -8, "the label is centred in the room left of the arrow"); ok(label.width <= width - 24 - 16)
eq(Anchor(b.arrow, "RIGHT")[4], -12)

for _, spec in pairs(UI.Textures.NAMES) do
    if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
end
b:SetState("all")
ok(b.arrow:IsShown(), "the arrow at the right"); eq(b.arrow.file or b.arrow.texture, "Interface\\ChatFrame\\ChatFrameExpandArrow"); ok(b.arrow.klhRotated, "pointing down, where the menu opens"); eq(b.arrow:GetAlpha(), UI.IDLE_ALPHA); ok(b.arrow:GetWidth() <= 12)
ok(b.arrow:GetParent() == b.faceFrame, "on the button's face, so a restrip keeps it")

env.Fire(b, "OnClick")
local items = menus[1].items
eq(menus[1].anchor, b); eq(#items, 4)
eq(items[1].text, "My professions", "the menu shows the full text"); eq(items[1].disabled, true); eq(items[1].isActive, false)
eq(items[2].isActive, true); eq(items[3].divider, true); eq(items[3].text, nil); eq(items[4].text, "Leatherworking"); eq(items[4].right, "3 notes", "with its right-hand text"); eq(items[1].right, nil)
items[4].onClick()
eq(picked[1], 165); eq(b.filterKey, "all", "the owner sets the state")

env.Fire(b, "OnEnter")
eq(tips[1][1].left, "Profession"); eq(tips[1][1].gold, true); eq(tips[1][2].left, "All professions"); eq(tips[1][2].grey, true)
eq(tips[1][3].left, "Every profession."); eq(tips[1][3].grey, true)
b:SetState(165)
env.Fire(b, "OnEnter")
eq(#tips[2], 2, "no detail, no third line"); eq(tips[2][2].left, "Leatherworking")
ok(built > 2, "a choices function is read again on each use")

local plain = UI.FilterButton(UIParent, { label = "Show", min = 150, max = 220, choices = { { key = "a", text = "A" }, { key = "b", text = ("B"):rep(60) } },
    onPick = function() end })
eq(plain.arrow, nil, "no arrow unless asked")
plain:SetState("a")
eq(plain.text, "Show: A"); eq(plain:GetWidth(), 220, "capped at its maximum")
local narrow = UI.FilterButton(UIParent, { label = "Show", min = 150, max = 220, choices = { { key = "a", text = "A" } }, onPick = function() end })
narrow:SetState("a")
eq(narrow:GetWidth(), 150, "never under its minimum")
local empty = UI.FilterButton(UIParent, { label = "Show", choices = {}, onPick = function() end })
empty:SetState("a")
eq(empty.text, "Show", "no choices: the bare label"); eq(empty.filterKey, nil)

local same = {}
local short = UI.FilterButton(UIParent, { label = "A", group = same, choices = { { key = "a", text = "x" } }, onPick = function() end })
local long = UI.FilterButton(UIParent, { label = "A", group = same, choices = { { key = "a", text = ("x"):rep(30) } }, onPick = function() end })
local alone = UI.FilterButton(UIParent, { label = "A", choices = { { key = "a", text = "x" } }, onPick = function() end })
short:SetState("a"); long:SetState("a"); alone:SetState("a")
eq(#same, 2); eq(short:GetWidth(), long:GetWidth(), "buttons of one group share the widest one's width")
ok(alone:GetWidth() < long:GetWidth(), "a button outside the group keeps its own width")
local growing = { { key = "a", text = "x" } }
local pair = {}
local first = UI.FilterButton(UIParent, { label = "A", group = pair, choices = function() return growing end, onPick = function() end })
local second = UI.FilterButton(UIParent, { label = "A", group = pair, choices = { { key = "a", text = "x" } }, onPick = function() end })
first:SetState("a"); second:SetState("a")
local before = first:GetWidth()
growing[1].text = ("x"):rep(30)
second:SetState("a")
ok(second:GetWidth() > before, "a member's longer choice widens the group")
eq(first:GetWidth(), second:GetWidth(), "every member is refit, not only the one set")

UI.DropdownMenu, UI.ShowLinesTooltip = realDropdown, realTip
env.Restore()
