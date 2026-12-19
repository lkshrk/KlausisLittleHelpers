local _, ns = ...
local Plain = ns.Plain

local Items = {}
ns.RouteStopItems = Items

local UNKNOWN_ICON = "questItem"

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
    local log, names = QIC.Objectives(questId), {}
    for _, o in ipairs(log) do
        local name = NameOf(Plain.Text(o.text))
        if name and name ~= "" then
            names[name] = true
            out[#out + 1] = { name = name, have = Plain.Number(o.numFulfilled) or 0, need = Plain.Number(o.numRequired) }
        end
    end
    if not (log[1] and QIC.Extra) then return end
    local api = _G.C_Item
    for _, extra in ipairs(QIC.Extra(questId)) do
        local name = api and api.GetItemNameByID and Plain.Text(api.GetItemNameByID(extra.id))
        if not (name and names[name]) then
            local have = api and api.GetItemCount and Plain.Number(api.GetItemCount(extra.id, false)) or 0
            out[#out + 1] = { id = extra.id, name = name, have = have, need = QIC.Need(questId, extra.id, name, #log + 1, log) or extra.count }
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

function Items.CountText(item)
    return tostring(item.have or 0) .. "/" .. (item.need and tostring(item.need) or "?")
end

local function IconOf(id)
    local api = _G.C_Item
    return id and api and api.GetItemIconByID and Plain.Number(api.GetItemIconByID(id)) or UNKNOWN_ICON
end

function Items.Lines(items)
    local lines, ids = {}, {}
    for i, item in ipairs(items) do
        local name = item.name or (item.id and ("Item " .. item.id)) or "?"
        local count = Items.CountText(item)
        lines[i] = {
            text = name, icon = IconOf(item.id), item = item.id, value = count, long = name .. " " .. count,
            valueGreen = item.need ~= nil and (item.have or 0) >= item.need,
        }
        if item.id then ids[item.id] = true end
    end
    return lines, ids
end

function Items.Watch(frame, refill)
    frame:SetScript("OnShow", function(self) self:RegisterEvent("GET_ITEM_INFO_RECEIVED") end)
    frame:SetScript("OnHide", function(self) self:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end)
    frame:SetScript("OnEvent", function(self, _, id)
        if not (self.itemIds and self.itemIds[Plain.Number(id) or false]) or self.pending then return end
        self.pending = true
        C_Timer.After(0, function()
            self.pending = false
            if self:IsVisible() then refill() end
        end)
    end)
end
