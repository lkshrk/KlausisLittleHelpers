local _, ns = ...

local KEY = "SoulstoneReminder"
local INSTANCE_VALUES = { party = "Dungeons", raid = "Raids", both = "Dungeons and raids" }
local INSTANCE_ORDER = { "party", "raid", "both" }
local PLACED_VALUES = { off = "Off", own = "My soulstones", any = "Any warlock's soulstone" }
local PLACED_ORDER = { "off", "own", "any" }

local function Settings()
    return ns.GetSettings(KEY)
end

local function Toggle(a, key, order, name, desc)
    return {
        type = "toggle", order = order, width = "normal", name = name, desc = desc,
        get = function() return Settings()[key] end,
        set = function(_, v)
            Settings()[key] = v
            a.refresh()
        end,
    }
end

function ns.SoulstoneOptions(a)
    local options = {
        instances = {
            type = "select", order = 1, name = "Active in", desc = "Instance types the reminder runs in.",
            values = INSTANCE_VALUES, sorting = INSTANCE_ORDER,
            get = function() return Settings().instances end,
            set = function(_, v)
                Settings().instances = v
                a.refresh()
            end,
        },
        placed = {
            type = "select", order = 1.5, name = "Announce soulstone on healer",
            desc = "Post one line in group chat when a soulstone lands on a healer: only yours, or any warlock's.",
            values = PLACED_VALUES, sorting = PLACED_ORDER,
            get = function() return Settings().placed end,
            set = function(_, v) Settings().placed = v end,
        },
        banner = Toggle(a, "banner", 2, "Show banner", "Show the reminder banner."),
        announce = Toggle(a, "announce", 4, "Announce to group", "Post one line in group chat after combat and on a ready check."),
        whisper = Toggle(a, "whisper", 5, "Whisper warlock", "Whisper each warlock whose stone is or may be ready, after combat and on a ready check; never yourself."),
        sound = {
            type = "toggle", order = 3, name = "Play a sound", desc = "Play the raid warning sound with the reminder.",
            get = function() return Settings().sound end,
            set = function(_, v) Settings().sound = v end,
        },
        test = {
            type = "execute", order = 6,
            name = function() return a.testing() and "Hide test banner" or "Show test banner" end,
            desc = "Show the banner with sample text; drag it to move it. Outside the test it stays in place; right-click hides it.",
            disabled = a.notRunning,
            func = a.toggleTest,
        },
        resetPosition = {
            type = "execute", order = 7, name = "Reset position", desc = "Move the banner back to the top centre.",
            func = function()
                Settings().pos = nil
                a.applyPosition()
            end,
        },
    }
    if not ns.IS_FOREVER then options.instances, options.whisper = nil, nil end
    return options
end
