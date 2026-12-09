local _, ns = ...
local UI = ns.UI
local Plain = ns.Plain

local Items = {}
ns.RouteStopItems = Items

local HEIGHT, LABEL_H, MAX = 59, 14, 3

local function NameOf(text)
    return text and (text:match("^(.-)%s*:%s*%d+%s*/%s*%d+%s*$") or text)
end

local function FromRepTracker(questId, out)
    local data = ns.CharData and ns.CharData("repTracker")
    local routed = data and type(data.routed) == "table" and data.routed[questId]
    if type(routed) ~= "table" or type(routed.items) ~= "table" then return false end
    local api = _G.C_Item
    for _, it in ipairs(routed.items) do
        local id = Plain.Number(it.itemID)
        if id then
            local have = api and api.GetItemCount and Plain.Number(api.GetItemCount(id, false)) or 0
            local name = api and api.GetItemNameByID and Plain.Text(api.GetItemNameByID(id))
            out[#out + 1] = { id = id, name = name, have = have, need = Plain.Number(it.need) }
        end
    end
    return true
end

local function FromLog(questId, out)
    local QIC = ns.QuestItemCounts
    if not (QIC and QIC.Objectives) then return end
    for _, o in ipairs(QIC.Objectives(questId)) do
        local name = NameOf(Plain.Text(o.text))
        if name and name ~= "" then
            out[#out + 1] = { name = name, iconName = "itemUnknown", icon = (UI.Textures.Asset("itemUnknown")),
                have = Plain.Number(o.numFulfilled) or 0, need = Plain.Number(o.numRequired) }
        end
    end
end

function Items.Of(stop)
    local out = {}
    for k, id in ipairs(stop.questIds or {}) do
        local key = stop.sourceKeys and stop.sourceKeys[k]
        local questId = Plain.Number(id)
        if questId then
            if key == "repitems" then FromRepTracker(questId, out)
            elseif key == "quests" then FromLog(questId, out) end
        end
    end
    return out
end

local function Entry(frame, i)
    local make = ns.RepFinder and ns.RepFinder.UI and ns.RepFinder.UI.ItemEntry
    if not make then return nil end
    frame.entries[i] = frame.entries[i] or make(frame)
    return frame.entries[i]
end

local function CountText(item)
    return tostring(item.have or 0) .. "/" .. (item.need and tostring(item.need) or "?")
end

local function NameById(item)
    if item.name or not item.id then return item.name end
    local api = _G.C_Item
    return api and api.GetItemNameByID and Plain.Text(api.GetItemNameByID(item.id))
end

local function MoreTip(more)
    local tip = { { left = "Items for this stop", gold = true } }
    for _, item in ipairs(more.hidden or {}) do
        tip[#tip + 1] = { left = (NameById(item) or "?") .. " " .. CountText(item) }
    end
    UI.ShowLinesTooltip(more, tip)
end

local function More(frame)
    if frame.more then return frame.more end
    local more = CreateFrame("Frame", nil, frame)
    more:EnableMouse(true)
    more.text = UI.Style.Text(more, "body", "grey")
    more.text:SetPoint("LEFT", more, "LEFT", 0, 0)
    more.text:SetWordWrap(false)
    more:SetScript("OnEnter", function(self) self.hover = true; MoreTip(self) end)
    more:SetScript("OnLeave", function(self) self.hover = false; UI.HideTooltip() end)
    more:SetScript("OnHide", function(self)
        if not self.hover then return end
        self.hover = false
        UI.HideTooltip()
    end)
    function more:GetText() return self.text:GetText() end
    more:Hide()
    frame.more = more
    return more
end

local function Place(frame, f, i)
    local w = frame.entries[1]:GetWidth()
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", frame, "TOPLEFT", (i - 1) * (w + UI.Grid.GUTTER), -(LABEL_H + UI.Layout.ROW_GAP))
end

local function OnItemInfo(frame, _, id)
    if not (frame.shownIds and frame.shownIds[Plain.Number(id) or false]) or frame.pending then return end
    frame.pending = true
    C_Timer.After(0, function()
        frame.pending = false
        if frame:IsVisible() and frame.items then frame:SetItems(frame.items) end
    end)
end

function Items.Frame(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(HEIGHT)
    frame.entries = {}
    frame.label = UI.Style.Text(frame, "small", "grey")
    frame.label:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    frame.label:SetHeight(LABEL_H)
    frame.label:SetWordWrap(false)
    frame.label:SetJustifyH("LEFT")
    frame:SetScript("OnShow", function(self) self:RegisterEvent("GET_ITEM_INFO_RECEIVED") end)
    frame:SetScript("OnHide", function(self) self:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end)
    frame:SetScript("OnEvent", OnItemInfo)
    frame:Hide()
    function frame:SetRowWidth(w)
        self:SetWidth(w)
        self.label:SetWidth(w)
    end
    function frame:SetItems(items)
        self.items, self.shownIds = items, {}
        local fits = #items <= MAX and #items or MAX - 1
        local shown = 0
        for i = 1, fits do
            local e = Entry(self, i)
            if e then
                e:Set(items[i])
                e.iconName = items[i].iconName
                Place(self, e, i)
                e:Show()
                shown = i
                if items[i].id then self.shownIds[items[i].id] = true end
            end
        end
        for i = shown + 1, #self.entries do self.entries[i]:Hide() end
        local more = More(self)
        if shown > 0 and #items > fits then
            more.hidden = {}
            for i = fits + 1, #items do
                more.hidden[#more.hidden + 1] = items[i]
                if items[i].id then self.shownIds[items[i].id] = true end
            end
            more.text:SetText("+" .. #more.hidden .. " more")
            more:SetSize(self.entries[1]:GetSize())
            Place(self, more, fits + 1)
            more:Show()
            if more.hover then MoreTip(more) end
        else
            more:Hide()
        end
        self.label:SetText(#items > 0 and "Items for this stop" or "No items needed at this stop.")
    end
    return frame
end
