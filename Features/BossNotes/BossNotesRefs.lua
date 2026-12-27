local _, ns = ...

local UI = ns.UI
local BN = ns.BossNotes
local T = ns.BossNotesText
local P = ns.Plain

local roster, frame
local asked = { spell = {}, item = {} }

local function Paint(text, r, g, b)
    return "|cff" .. UI.HexCode(r, g, b) .. text .. "|r"
end

local function Icon(file)
    return file and ("|T" .. file .. ":0:0:0:0:64:64:5:59:5:59|t ") or ""
end

local function Ask(api, method, ...)
    local fn = api and api[method]
    if not fn then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return P.Value(value) end
end

local function Request(kind, api, method, id)
    if asked[kind][id] then return end
    asked[kind][id] = true
    Ask(api, method, id)
end

local function Member(list, name, group, class)
    name, class = P.Text(name), P.Text(class)
    if not name or name == "" then return end
    name = name:gsub(" ", "-")
    local member = { name = name:match("^[^%-]+") or name, full = name, group = P.Number(group), class = class }
    list[#list + 1] = member
    return member
end

local function UnitMember(list, unit)
    if not (_G.UnitExists and P.Flag(_G.UnitExists(unit)) and _G.UnitFullName) then return end
    -- Forever returns the surname where retail returns the realm.
    local name, second = _G.UnitFullName(unit)
    name, second = P.Text(name), P.Text(second)
    if name and (ns.IS_FOREVER or unit ~= "player") and second and second ~= "" then name = name .. "-" .. second end
    return Member(list, name, nil, _G.UnitClass and select(2, _G.UnitClass(unit)))
end

local function ReadRoster()
    local list, own = {}, {}
    local me = UnitMember(own, "player")
    if _G.IsInRaid and P.Flag(_G.IsInRaid()) and _G.GetRaidRosterInfo then
        for i = 1, _G.MAX_RAID_MEMBERS or 40 do
            local name, _, group, _, _, class = _G.GetRaidRosterInfo(i)
            local member = Member(list, name, group, class)
            if member and me and member.full == me.full then member.me = true end
        end
        list.raid = true
    else
        list[1] = me
        if me then me.me = true end
        for i = 1, 4 do UnitMember(list, "party" .. i) end
    end
    return list
end

--- Unreadable names during a fight keep the last roster.
function BN.Roster()
    if not roster or roster.old then
        local fresh = ReadRoster()
        if #fresh > 0 or not roster then roster = fresh else roster.old = nil end
    end
    return roster
end

local function ClassColor(class)
    local colors = _G.RAID_CLASS_COLORS
    local r, g, b = UI.Style.Unpack(class and colors and colors[class])
    if r then return r, g, b end
    return UI.Style.Color("white")
end

function BN.MemberText(member)
    return Paint(member.name, ClassColor(member.class))
end

local look = {}

function look.marker(i)
    return "|T" .. UI.Textures.Asset("raidMarker" .. i) .. ":0|t"
end

function look.spell(id)
    local api = _G.C_Spell
    local name = P.Text(Ask(api, "GetSpellName", id))
    if not name or name == "" then
        Request("spell", api, "RequestLoadSpellData", id)
        name = "Spell " .. id
    end
    return Icon(P.Number(Ask(api, "GetSpellTexture", id))) .. Paint(name, unpack(UI.Palette.repeatable))
end

function look.item(id)
    local api = _G.C_Item
    local name = P.Text(Ask(api, "GetItemNameByID", id))
    if not name or name == "" then
        Request("item", api, "RequestLoadItemDataByID", id)
        name = "Item " .. id
    end
    local r, g, b = UI.Style.QualityColor(Ask(api, "GetItemQualityByID", id))
    return Icon(P.Number(Ask(api, "GetItemIconByID", id))) .. Paint(name, r, g, b)
end

function look.group(n)
    local mine = false
    for _, member in ipairs(BN.Roster()) do mine = mine or member.me and member.group == n end
    return Paint("Group " .. n, UI.Style.Color(mine and "green" or "gold"))
end

function look.member(name)
    name = name:lower()
    for _, member in ipairs(BN.Roster()) do
        if member.name:lower() == name or member.full:lower() == name then
            if member.me then return Paint(member.name, UI.Style.Color("green")) end
            return BN.MemberText(member)
        end
    end
end

function look.stranger(name)
    return Paint(name, UI.Style.Color(BN.Roster().raid and "grey" or "white"))
end

function BN.Rendered(note)
    return T.Render(note, look)
end

local function SectionSpell(id)
    local info = Ask(_G.C_EncounterJournal, "GetSectionInfo", id)
    local spell = type(info) == "table" and P.Number(info.spellID)
    return spell and spell > 0 and spell or nil
end

function BN.LinkToken(link)
    link = P.Text(link)
    return link and T.FromLink(link, SectionSpell)
end

function BN.CursorToken()
    if not _G.GetCursorInfo then return nil end
    local kind, id, _, spell = _G.GetCursorInfo()
    kind, id, spell = P.Text(kind), P.Number(id), P.Number(spell)
    if kind == "item" and id then return "{item:" .. id .. "}" end
    if kind == "spell" and spell then return "{spell:" .. spell .. "}" end
end

local function OnEvent(_, event, id, success)
    if event == "GROUP_ROSTER_UPDATE" then
        if roster then roster.old = true end
    else
        id = P.Number(id)
        if not (id and P.Flag(success) and asked[event == "SPELL_DATA_LOAD_RESULT" and "spell" or "item"][id]) then return end
    end
    BN.Window.Update()
end

local EVENTS = { "GROUP_ROSTER_UPDATE", "SPELL_DATA_LOAD_RESULT", "ITEM_DATA_LOAD_RESULT" }

function BN.StartRefs()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", OnEvent)
    end
    if roster then roster.old = true end
    for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
end

function BN.StopRefs()
    if not frame then return end
    for _, event in ipairs(EVENTS) do frame:UnregisterEvent(event) end
end
