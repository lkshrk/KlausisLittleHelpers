local _, ns = ...

local BN = ns.BossNotes

BN.DEFAULTS = {
    autoOpen = true, follow = true, hideEmpty = true, combatLock = true,
    fight = "show", font = "game", fontSize = 12, opacity = 0.3,
}

local FIGHT = { show = "Show the window", fade = "Fade the window", hide = "Hide the window" }
local FONT = { game = "Game font", interface = "Interface font" }

local function Settings() return ns.GetSettings("BossNotes") end

function BN.Setting(key)
    local value = Settings()[key]
    if value == nil then return BN.DEFAULTS[key] end
    return value
end

local function Option(key, order, option)
    option.order = order
    option.get = function() return BN.Setting(key) end
    option.set = option.set or function(_, value)
        Settings()[key] = value
        BN.Changed()
    end
    return option
end

function BN.Options()
    return {
        autoOpen = Option("autoOpen", 1, { type = "toggle", name = "Open automatically in raids",
            desc = "Off: the window stays closed until you open it with /klh notes show or the icon on the Boss Notes page.",
            set = function(_, value)
                BN.KeepOpenState()
                Settings().autoOpen = value
                BN.Changed()
            end }),
        follow = Option("follow", 2, { type = "toggle", name = "Follow the next boss",
            desc = "Off: the window stays on its boss until you click its arrows.",
            set = function(_, value)
                Settings().follow = value
                BN.FollowChanged()
                BN.Changed()
            end }),
        hideEmpty = Option("hideEmpty", 3, { type = "toggle", name = "Hide without a note",
            desc = "Hides the window while the next boss has no note. A boss you pick with the arrows still shows its name." }),
        combatLock = Option("combatLock", 4, { type = "toggle", name = "Lock in combat",
            desc = "In combat the window cannot be moved or resized, and clicks on it reach the game. Its buttons and the mouse wheel keep working." }),
        fight = Option("fight", 5, { type = "select", name = "During a boss fight", values = FIGHT, sorting = { "show", "fade", "hide" },
            desc = "What the window does between the pull and the end of the fight." }),
        lookHeader = { type = "header", order = 6, name = "Look" },
        font = Option("font", 7, { type = "select", name = "Font", values = FONT, sorting = { "game", "interface" },
            desc = "Interface font: the one your interface addon uses for the game's windows." }),
        fontSize = Option("fontSize", 8, { type = "range", name = "Font size", min = 10, max = 20, step = 1,
            desc = "Size of the note's text." }),
        opacity = Option("opacity", 9, { type = "range", name = "Background opacity", min = 0, max = 1, step = 0.05, isPercent = true,
            desc = "0% shows only the text and a thin border, 100% is solid." }),
    }
end
