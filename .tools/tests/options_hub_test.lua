local ns = { UI = {} }
addonInto("Core/OptionsWindow.lua", ns)
local calls = {}
ns.Hub = { Open = function(id, target) calls[#calls + 1] = { id, target } end }
ns.OpenOptions("profiles")
eq(calls[1] and calls[1][1], "settings", "options opens the hub settings section")
eq(calls[1][2] and calls[1][2].page, "profiles", "options passes its page deep link")
