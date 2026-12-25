local _, ns = ...

local BN = {}
ns.BossNotes = BN

local listeners = {}

local function Stored(key)
    local global = ns.GetDB().global
    if type(global.BossNotes) ~= "table" then global.BossNotes = {} end
    if type(global.BossNotes[key]) ~= "table" then global.BossNotes[key] = {} end
    return global.BossNotes[key]
end

function BN.NotedRaids()
    return Stored("raids")
end

function BN.Note(id)
    local text = Stored("notes")[id]
    return type(text) == "string" and text or ""
end

function BN.SetNote(id, text)
    local blank = ns.Trim(text) == ""
    Stored("notes")[id] = not blank and text or nil
    if not blank then BN.KeepRaid(id) end
    BN.Changed()
end

function BN.HasNote(id)
    return BN.Note(id) ~= ""
end

function BN.Char()
    return ns.CharData("bossNotes")
end

function BN.OnChanged(fn)
    listeners[#listeners + 1] = fn
end

function BN.Changed()
    for _, fn in ipairs(listeners) do fn() end
end
