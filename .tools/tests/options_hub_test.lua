local ns = { UI = {} }
assert(loadfile("Core/OptionsWindow.lua"))("KlausisLittleHelpers", ns)
local calls = {}
ns.Hub = { Open = function(id, target) calls[#calls + 1] = { id, target } end }
ns.OpenOptions("profiles")
assert(calls[1] and calls[1][1] == "settings", "options opens the hub settings section")
assert(calls[1][2] and calls[1][2].page == "profiles", "options passes its page deep link")
