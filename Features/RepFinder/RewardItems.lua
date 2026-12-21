local _, ns = ...
local R = ns.RepFinder or {}
ns.RepFinder = R
local MAX_ACTIVE, TIMEOUT = 8, 15
local states, queue, active, generations = {}, {}, 0, {}
local changed, events, pumping
local function Info(id)
    local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
    return name, icon, quality
end
local Pump
local function Listen()
    if events then return end
    events = CreateFrame("Frame")
    events:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    events:SetScript("OnEvent", function(_, _, id, success)
        if states[id] ~= "pending" then return end
        if generations[id] > 1 and not (success and Info(id)) then return end
        active = active - 1
        states[id] = success and Info(id) and "ready" or "failed"
        if changed then changed(id) end
        Pump()
    end)
end
Pump = function()
    if pumping then return end
    pumping = true
    while active < MAX_ACTIVE and #queue > 0 do
        local id = table.remove(queue, 1)
        if states[id] == "queued" then
            states[id] = "pending"
            active = active + 1
            generations[id] = (generations[id] or 0) + 1
            local generation = generations[id]
            C_Timer.After(TIMEOUT, function()
                if states[id] ~= "pending" or generations[id] ~= generation then return end
                states[id] = "failed"
                active = active - 1
                if changed then changed(id) end
                Pump()
            end)
            C_Item.RequestLoadItemDataByID(id)
        end
    end
    pumping = false
end
R.RewardItems = {}
function R.RewardItems.SetChanged(fn)
    changed = fn
end
function R.RewardItems.Failed(id)
    return states[id] == "failed"
end
function R.RewardItems.Retry(id)
    if states[id] == "failed" then states[id] = nil end
end
local function Enqueue(id)
    if states[id] or Info(id) then return false end
    Listen()
    states[id] = "queued"
    queue[#queue + 1] = id
    return true
end
function R.RewardItems.Prefetch(ids)
    local added = false
    for id in pairs(ids) do added = Enqueue(id) or added end
    if added then Pump() end
end
function R.RewardItems.Get(id)
    local name, icon, quality = Info(id)
    if name then return name, icon, quality end
    if states[id] == "failed" or states[id] == "ready" then return "Item unavailable" end
    if Enqueue(id) then
        Pump()
        name, icon, quality = Info(id)
        if name then return name, icon, quality end
    end
    if states[id] == "failed" then return "Item unavailable" end
    return "Loading item..."
end
