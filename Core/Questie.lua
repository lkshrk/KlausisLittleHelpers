local _, ns = ...

local POLL_SECONDS = 1
local waiters, order, polling = {}, {}, false

function ns.QuestieLoaded()
    return type(_G.Questie) == "table"
end

function ns.QuestieReady()
    return ns.QuestieLoaded() and _G.Questie.started == true
end

local function Poll()
    polling = false
    local ready = ns.QuestieReady()
    local due, keep = {}, {}
    for _, key in ipairs(order) do
        local w = waiters[key]
        if ready then
            due[#due + 1] = w.fn
            waiters[key] = nil
        elseif w.keepWaiting and not w.keepWaiting() then
            waiters[key] = nil
        else
            keep[#keep + 1] = key
        end
    end
    order = keep
    for _, fn in ipairs(due) do fn() end
    if #order > 0 and not polling then
        polling = true
        C_Timer.After(POLL_SECONDS, Poll)
    end
end

function ns.OnQuestieReady(key, fn, keepWaiting)
    if not waiters[key] then order[#order + 1] = key end
    waiters[key] = { fn = fn, keepWaiting = keepWaiting }
    if not polling then
        polling = true
        C_Timer.After(POLL_SECONDS, Poll)
    end
end
