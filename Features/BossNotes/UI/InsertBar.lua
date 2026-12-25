local _, ns = ...

local UI = ns.UI
local BN = ns.BossNotes
local T = ns.BossNotesText

local SIZE, ICON = 20, 16

local function Tip(title, detail)
    return { { left = title, gold = true }, { left = detail, grey = true } }
end

local function GroupItems(area)
    local out = {}
    for n = 1, 8 do
        out[n] = { text = "Group " .. n, onClick = function() area:InsertWord("@group" .. n) end }
    end
    return out
end

local function MemberItems(area)
    local list, out, named = { unpack(BN.Roster()) }, {}, {}
    for _, member in ipairs(list) do named[member.name] = (named[member.name] or 0) + 1 end
    table.sort(list, function(a, b)
        if a.group ~= b.group then return (a.group or 0) < (b.group or 0) end
        return a.full < b.full
    end)
    for i, member in ipairs(list) do
        if i > 1 and list[i - 1].group ~= member.group then out[#out + 1] = { divider = true } end
        local name = named[member.name] > 1 and member.full or member.name
        out[#out + 1] = { text = BN.MemberText(setmetatable({ name = name }, { __index = member })), right = member.group and "Group " .. member.group or "",
            onClick = function() area:InsertWord("@" .. name) end }
    end
    return out
end

local function Links(area)
    local box = area.box
    local util = _G.ChatFrameUtil
    if util and util.InsertLink then
        hooksecurefunc(util, "InsertLink", function(link)
            if not (box:IsVisible() and box:HasFocus()) then return end
            local token = BN.LinkToken(link)
            if token then area:InsertWord(token) end
        end)
    end
    local function Drop()
        local token = BN.CursorToken()
        if not token then return end
        _G.ClearCursor()
        area:InsertWord(token)
    end
    box:SetScript("OnReceiveDrag", Drop)
    box:SetScript("OnMouseUp", Drop)
    area:SetScript("OnReceiveDrag", Drop)
    area:HookScript("OnClick", Drop)
end

--- A row of flat icons inside the text box `area`.
function BN.InsertBar(area)
    local bar = CreateFrame("Frame", nil, area)
    local gap, x = UI.Layout.ROW_GAP, 0
    local function Tool(opts)
        opts.size, opts.iconSize, opts.idleAlpha = SIZE, ICON, UI.IDLE_ALPHA
        local b = UI.IconButton(bar, opts)
        b:SetPoint("LEFT", bar, "LEFT", x, 0)
        x = x + SIZE + gap
        return b
    end
    bar.markers = {}
    for i, name in ipairs(T.MARKERS) do
        bar.markers[i] = Tool({ icon = "raidMarker" .. i, color = { 1, 1, 1 }, tooltip = Tip("Insert " .. name, "Adds {" .. name .. "} to the note."),
            onClick = function() area:InsertWord("{" .. name .. "}") end })
    end
    x = x + UI.Layout.GROUP_GAP
    bar.member = Tool({ icon = "player", tooltip = Tip("Add a player", "Shown in their class colour. You can type @Name too."),
        onClick = function(self) UI.DropdownMenu(self, MemberItems(area)) end })
    bar.group = Tool({ icon = "raidGroup", tooltip = Tip("Add a raid group", "You can type @group1 too."),
        onClick = function(self) UI.DropdownMenu(self, GroupItems(area)) end })
    bar:SetSize(x - gap, SIZE)
    Links(area)
    return bar
end
