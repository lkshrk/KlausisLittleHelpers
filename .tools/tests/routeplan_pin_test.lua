local K = setfenv(loadfile(".tools/tests/routeplan_pin_kit.lua"), getfenv(1))()

-- Plans and map paths of the code before planning ran as a job; any change to them must be deliberate.
local PINNED = {
    { "kalimdor-5", "1,2,3,5,4", 1385880977, 5 },
    { "kalimdor-11", "1,3,11,7,10,2,9,8,6,5,4", 428418666, 11 },
    { "kalimdor-25", "24,1,19,11,20,3,2,25,7,12,15,17,10,23,9,8,6,14,13,22,18,16,5,21,4", 1159592634, 25 },
    { "two-25", "1,13,11,12,7,10,9,3,2,8,6,5,4", 358246959, 13 },
}

local function Check(results, label)
    eq(#results, #PINNED, label .. ": every case ran")
    for i, pin in ipairs(PINNED) do
        local got = results[i] or {}
        eq(got.order, pin[2], label .. " " .. pin[1] .. ": stop order")
        eq(got.hash, pin[3], label .. " " .. pin[1] .. ": legs, times, steps and paths")
        eq(got.legs, pin[4], label .. " " .. pin[1] .. ": leg count")
    end
end

Check(K.Pins(), "sync")

local queue, clock, yields = {}, 0, 0
local savedTimer, savedClock = _G.C_Timer, _G.debugprofilestop
_G.C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
_G.debugprofilestop = function() clock = clock + 1; return clock end
local results
ns.Async.Run("KLH_PinTest", function() results = K.Pins() end)
while #queue > 0 do
    yields = yields + 1
    table.remove(queue, 1)()
end
_G.C_Timer, _G.debugprofilestop = savedTimer, savedClock
ok(yields > 100, "the plans and paths yield inside a job (" .. yields .. " frames)")
Check(results or {}, "job")

K.Done()
