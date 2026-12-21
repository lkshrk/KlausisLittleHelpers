local _, ns = ...
local E = {}
ns.IconSuitePicker = E
local JOB, UNIQUE = "KLH_IconEUI", "KLH_IconEUIUnique"
local ROOM = " \n "
local BOX_H, BOX_GAP = 24, 8
local PROMPTS = { plain = "Search icons", id = "Search or icon ID", name = "Search, icon ID or name" }

local eui, orig, list, full, allUnique, popup, box, session
local capturing, filtered = false, false
local query = ""

local function Copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

local function Fill(icons)
    for i = #list, 1, -1 do list[i] = nil end
    for i, icon in ipairs(icons) do list[i] = icon end
end

local function Restore()
    if not filtered then return end
    Fill(full)
    filtered = false
end

local function Provider(icons)
    return {
        GetNumIcons = function() return #icons end,
        GetIconByIndex = function(_, i) return icons[i] end,
    }
end

local function Redraw(lead)
    local opts = Copy(session.opts)
    opts.lead = lead
    local ok, handle = pcall(orig.show, opts)
    if ok then session.current = handle end
end

local function CustomID(text)
    text = (text or ""):match("^%s*(.-)%s*$")
    if text:match("^%d%d?%d?%d?%d?%d?%d?%d?%d?$") then
        local id = tonumber(text)
        return id > 0 and id or nil
    end
    if not session.customName or text == "" or type(_G.GetFileIDFromPath) ~= "function" then return nil end
    if not text:find("[\\/]") then text = "Interface\\Icons\\" .. text end
    return ns.Plain.Number(_G.GetFileIDFromPath(text))
end

local function Closed()
    if session and orig.shown(session.current) then return end
    ns.Async.Cancel(JOB)
    Restore()
    session = nil
    query = ""
    box:ClearFocus()
    box:SetText("")
end

local function Pick()
    local id = session and session.custom and CustomID(box:GetText())
    if not id then return end
    local onPick = session.opts.onPick
    orig.close(session.current)
    if session then Closed() end
    if onPick then onPick(id) end
end

local function Filtered(text)
    local S = ns.IconSearch
    session.names = session.names or S.Names()
    local icons = S.Filter(Provider(full), text, session.names, allUnique)
    local leads = {}
    if session.leadUnique then leads = S.Filter(Provider(session.opts.lead), text, session.names, session.leadUnique) end
    local typed = session.custom and CustomID(text)
    if typed then
        for _, found in ipairs({ icons, leads }) do
            for k = #found, 1, -1 do
                if found[k] == typed then table.remove(found, k) end
            end
        end
        table.insert(leads, 1, typed)
    end
    return { icons = icons, lead = leads }
end

local function Run(text)
    local mine = session
    local function Done(good, found)
        if session ~= mine or query ~= text or not orig.shown(session.current) then return end
        if not good then
            query = ""
            return
        end
        Fill(found.icons)
        filtered = true
        Redraw(found.lead)
    end
    if InCombatLockdown() then return Done(pcall(Filtered, text)) end
    ns.Async.Run(JOB, function() return Filtered(text) end, Done)
end

local function Prepare()
    if allUnique or ns.Async.Running(UNIQUE) then return end
    ns.Async.Run(UNIQUE, function() return ns.IconSearch.Unique(Provider(full)) end, function(good, unique)
        if not good then return end
        allUnique = unique
        if session and query ~= "" then Run(query) end
    end)
end

local function Search(text)
    ns.Async.Cancel(JOB)
    query = text
    if text == "" then
        Restore()
        return Redraw(session.opts.lead)
    end
    if not allUnique then return Prepare() end
    Run(text)
end

local function Beside()
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("TOPLEFT", popup, "TOPRIGHT", 8, 0)
end

local function CellIcon(cell) return cell.value end

local function Cells()
    local cells = {}
    for _, child in ipairs({ popup:GetChildren() }) do
        if child.icon and child.brd then
            cells[#cells + 1] = child
            ns.IconPickerHooks.HoverTip(child, CellIcon, Beside)
        end
    end
    return cells
end

local function RowEnd(cells)
    local top = cells[1]:GetTop()
    if not top then return cells[math.min(#cells, 10)] end
    local last = cells[1]
    for i = 2, #cells do
        if cells[i]:GetTop() ~= top then break end
        last = cells[i]
    end
    return last
end

local function Reserved(opts)
    local copy = Copy(opts)
    copy.customID, copy.customName = nil, nil
    local sub = copy.subtitle
    copy.subtitle = (type(sub) == "string" and sub ~= "") and (sub .. "\n" .. ROOM) or ROOM
    return copy
end

local function Attach()
    if box or not list then return end
    local frame = _G.EUIIconPickerPopup
    if type(frame) ~= "table" or type(frame.GetChildren) ~= "function" then return end
    popup = frame
    local cells = Cells()
    if #cells == 0 then
        popup = nil
        return
    end
    local host = ns.UI.SearchBox(popup, 1, BOX_H, PROMPTS.plain)
    host:SetPoint("BOTTOMLEFT", cells[1], "TOPLEFT", 0, BOX_GAP)
    host:SetPoint("BOTTOMRIGHT", RowEnd(cells), "TOPRIGHT", 0, BOX_GAP)
    host:SetFrameLevel(popup:GetFrameLevel() + 3)
    box = host.box
    ns.IconPickerHooks.Debounce(box, function() return session and query or nil end, Search)
    box:HookScript("OnEnterPressed", Pick)
    popup:HookScript("OnHide", Closed)
end

local function Show(opts)
    ns.Async.Cancel(JOB)
    Restore()
    opts = type(opts) == "table" and opts or {}
    local fresh = box == nil
    local mine = not fresh and Reserved(opts) or nil
    capturing = list == nil
    local ok, handle = pcall(orig.show, mine or opts)
    capturing = false
    if not ok then error(handle, 0) end
    if list and not full then full = Copy(list) end
    Attach()
    if not box then return handle end
    local custom = opts.customID == true
    local lead = opts.lead
    session = {
        opts = mine or Reserved(opts), first = handle, current = handle,
        custom = custom, customName = custom and opts.customName == true,
        leadUnique = type(lead) == "table" and #lead > 0 and ns.IconSearch.Unique(Provider(lead)) or nil,
    }
    query = ""
    box:SetText("")
    if box.Instructions then
        box.Instructions:SetText(PROMPTS[session.customName and "name" or custom and "id" or "plain"])
    end
    if fresh then Redraw(session.opts.lead) end
    Prepare()
    return handle
end

local function Map(handle)
    if session and handle ~= nil and handle == session.first then return session.current end
    return handle
end

function E.Enable()
    eui = _G.EllesmereUI
    if orig or type(eui) ~= "table" or type(_G.GetLooseMacroIcons) ~= "function" then return end
    local show, close, shown = eui.ShowIconPicker, eui.CloseIconPicker, eui.IconPickerShown
    if type(show) ~= "function" or type(close) ~= "function" or type(shown) ~= "function" then return end
    orig = { show = show, close = close, shown = shown }
    hooksecurefunc("GetLooseMacroIcons", function(t)
        if capturing and type(t) == "table" then list = t end
    end)
    eui.ShowIconPicker = Show
    eui.CloseIconPicker = function(handle)
        orig.close(Map(handle))
        if session then Closed() end
    end
    eui.IconPickerShown = function(handle) return orig.shown(Map(handle)) end
end
