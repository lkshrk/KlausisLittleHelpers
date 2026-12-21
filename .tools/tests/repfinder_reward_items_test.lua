local requests, info, eventFrame = {}, {}, nil
local oldTimer, timers = _G.C_Timer, {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
_G.C_Item = {
    GetItemInfo = function(id) local x = info[id]; if x then return x, nil, 3, nil, nil, nil, nil, nil, nil, 123 end end,
    RequestLoadItemDataByID = function(id) requests[#requests + 1] = id end,
}
local old = _G.CreateFrame
_G.CreateFrame = function()
    eventFrame = { scripts = {} }
    function eventFrame:RegisterEvent() end
    function eventFrame:SetScript(name, fn) self.scripts[name] = fn end
    return eventFrame
end
addon("Features/RepFinder/RewardItems.lua")
local items = ns.RepFinder.RewardItems
local changes = 0
items.SetChanged(function() changes = changes + 1 end)
local name = items.Get(10)
eq(name, "Loading item...", "uncached item is loading")
items.Get(10)
eq(#requests, 1, "requests deduplicated")
eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", 99, true)
eq(changes, 0, "irrelevant event ignored")
info[10] = "A reward"
eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", 10, true)
eq(changes, 1, "completed item notifies")
eq(items.Get(10), "A reward", "loaded name is returned")
local _, loadedIcon, quality = items.Get(10)
eq(loadedIcon, 123, "loaded icon is returned")
eq(quality, 3, "loaded quality is returned")
items.Get(11)
eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", 11, false)
eq(items.Get(11), "Item unavailable", "failed item is honest")
eq(items.Failed(11), true, "a failed item reports it"); eq(items.Failed(10), false, "a loaded item is not failed"); eq(items.Failed(999), false)
_G.C_Item.RequestLoadItemDataByID = function(id)
    info[id] = "Instant reward"
    eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", id, true)
end
eq(items.Get(12), "Instant reward", "synchronous success returns loaded item")
_G.C_Item.RequestLoadItemDataByID = function(id)
    requests[#requests + 1] = id
    eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", id, true)
end
items.Get(13); items.Get(13)
eq(requests[#requests], 13, "synchronous missing data requested")
local count = #requests
items.Get(13)
eq(#requests, count, "success without data does not loop")
items.Retry(11)
eq(items.Failed(11), false, "a retried item is no longer failed")
items.Get(11)
eq(requests[#requests], 11, "failed items may be retried")
info[11] = "Recovered"
eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", 11, true)
_G.C_Item.RequestLoadItemDataByID = function(id) requests[#requests + 1] = id end
local start = #requests
local timerStart = #timers
for id = 100, 110 do items.Get(id) end
eq(#requests - start, 8, "at most eight requests active")
info[100] = "Loaded"
eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", 100, true)
eq(#requests - start, 9, "completion starts a queued request")
timers[timerStart + 2]()
eq(items.Get(101), "Item unavailable", "timed out request becomes unavailable")
eq(#requests - start, 10, "timeout frees a slot for queued work")
items.Retry(101); items.Get(101)
local beforeLate = #requests
eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", 101, false)
eq(items.Get(101), "Loading item...", "late failure cannot fail a retry")
timers[timerStart + 2]()
eq(#requests, beforeLate, "stale timeout cannot affect retry")
addon("Features/RepFinder/RewardItems.lua")
items = ns.RepFinder.RewardItems
requests, info = {}, { [201] = "Cached" }
_G.C_Item.RequestLoadItemDataByID = function(id) requests[#requests + 1] = id end
local ids = { [201] = true }
for id = 202, 211 do ids[id] = true end
items.Prefetch(ids)
eq(#requests, 8, "prefetch loads in the background, eight at a time")
local cached = false
for _, id in ipairs(requests) do if id == 201 then cached = true end end
ok(not cached, "an item the client already has is not requested")
items.Prefetch(ids)
eq(#requests, 8, "a second prefetch adds nothing")
eq(items.Get(202), "Loading item...", "a prefetched item reads as loading")
eq(#requests, 8, "and is not requested again")
info[202] = "Early"
eventFrame.scripts.OnEvent(eventFrame, "ITEM_DATA_LOAD_RESULT", 202, true)
eq(items.Get(202), "Early", "the row finds it loaded")
eq(#requests, 9, "a finished load starts the next queued one")
items.Prefetch({})
eq(#requests, 9, "an empty prefetch does nothing")

_G.C_Timer = oldTimer
_G.CreateFrame = old
_G.C_Item = nil
