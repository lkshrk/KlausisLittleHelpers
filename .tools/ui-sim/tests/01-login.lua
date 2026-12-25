local K = KLHSim

-- Loads right after the kit: what KLH set up at login is still untouched.
K.Test("entering a raid hints at Boss Notes once", function()
    K.Stub(_G, "IsInInstance", function() return true, "raid" end)
    local function Enter()
        return K.Printed(function() A_Admin.FireEvent("PLAYER_ENTERING_WORLD", false, false) end)
    end
    local first, second = Enter(), Enter()
    K.True(first:find("Boss Notes", 1, true), "no hint on entering a raid: " .. first)
    K.True(not second:find("Boss Notes", 1, true), "the hint came twice")
end)
