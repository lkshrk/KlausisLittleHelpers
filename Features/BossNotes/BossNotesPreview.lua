local _, ns = ...

local BN = ns.BossNotes
local L = ns.BossNotesLogic

local EXAMPLE = "Example note: this boss has none yet.\n{skull} first, then {cross}\n@group1 left, @group2 right\nEveryone: interrupt and spread out."

local shown

function BN.Preview()
    if not shown then return nil end
    local note = BN.Note(shown.boss.id)
    return { boss = shown.boss, raid = shown.raid, index = shown.index, total = #shown.raid.bosses, note = note ~= "" and note or EXAMPLE }
end

function BN.StartPreview(found)
    if BN.InRaid() then return false end
    if not found then
        local raids = BN.Raids()
        found = L.Lookup(raids, BN.Char().selected) or L.First(raids)
    end
    if not found then return false end
    shown = found
    BN.Changed()
    BN.Window.Raise()
    return true
end

function BN.StopPreview()
    if not shown then return end
    shown = nil
    BN.Changed()
end

function BN.PreviewBoss(found)
    if not shown or shown.boss.id == found.boss.id then return end
    shown = found
    BN.Window.Update()
end

function BN.StepPreview(delta)
    local bosses = shown.raid.bosses
    local index = (shown.index - 1 + delta) % #bosses + 1
    shown = { raid = shown.raid, boss = bosses[index], index = index }
    BN.Char().selected = shown.boss.id
    BN.Changed()
end
