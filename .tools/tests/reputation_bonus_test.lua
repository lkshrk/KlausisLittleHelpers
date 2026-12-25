ns.IS_FOREVER = true
local rank, config, reads, frames = 3, 7, 0, {}
_G.C_Traits = {
    GetConfigIDBySystemID = function(system)
        reads = reads + 1
        return system == 45 and config or nil
    end,
    GetConfigInfo = function() return { treeIDs = { 1, 2 } } end,
    GetTreeNodes = function(tree) return tree == 1 and { 10 } or { 20, 21 } end,
    GetNodeInfo = function(_, node) return { entryIDs = { node * 10 }, currentRank = node == 21 and rank or 4 } end,
    GetEntryInfo = function(_, entry) return { definitionID = entry * 10 } end,
    GetDefinitionInfo = function(id) return { spellID = id == 2100 and 1225485 or 5 } end,
}
_G.CreateFrame = function()
    local f = { events = {} }
    function f:RegisterEvent(event) self.events[event] = true end
    function f:SetScript(_, fn) self.fire = fn end
    frames[#frames + 1] = f
    return f
end
addon("Core/Reputation.lua")
local Rep = ns.Reputation

eq(Rep.BonusPercent(), 6, "three ranks of Diplomat give 6%")
eq(Rep.WithBonus(250), 265); eq(Rep.WithBonus(75), 79, "a fraction is dropped, never promised")
eq(Rep.WithBonus(-100), -100, "a loss is not raised"); eq(Rep.WithBonus(0), 0); eq(Rep.WithBonus(nil), nil)
eq(reads, 1, "the talent tree is walked once")

local told = 0
Rep.OnBonusChanged(function() told = told + 1 end)
Rep.OnBonusChanged(function() told = told + 1 end)
eq(#frames, 1, "one frame for every watcher")
ok(frames[1].events.TRAIT_CONFIG_UPDATED and frames[1].events.TRAIT_CONFIG_LIST_UPDATED, "talent changes are watched")
frames[1].fire(); eq(told, 0, "another talent changed: nobody is told")
rank = 5; frames[1].fire()
eq(told, 2, "each watcher is told once"); eq(Rep.WithBonus(250), 275, "five ranks give 10%")
eq(Rep.Rescale(275, 10), 275, "learned at the same bonus: unchanged")
eq(Rep.Rescale(250, 0), 275, "learned before the talent: raised"); eq(Rep.Rescale(110, nil), 110, "learned before KLH kept the bonus")
rank = 0; frames[1].fire()
eq(told, 4); eq(Rep.WithBonus(250), 250); eq(Rep.Rescale(275, 10), 250, "the talent was reset")
rank = 99; frames[1].fire(); eq(Rep.BonusPercent(), 10, "never above five ranks")

local hidden = {}
rank = hidden; _G.issecretvalue = function(v) return v == hidden end
frames[1].fire(); eq(Rep.BonusPercent(), 0, "a hidden rank reads as none")
_G.issecretvalue = nil
_G.C_Traits.GetConfigInfo = function() error("boom") end
frames[1].fire(); eq(Rep.BonusPercent(), 0, "a failing talent read is no bonus")

ns.Reputation, config, rank = nil, nil, 5
_G.C_Traits.GetConfigInfo = function() return { treeIDs = { 2 } } end
addon("Core/Reputation.lua"); Rep = ns.Reputation
told = 0; Rep.OnBonusChanged(function() told = told + 1 end)
eq(Rep.BonusPercent(), 0, "talents not loaded yet")
config = 7; frames[2].fire()
eq(told, 1, "amounts read too early are corrected"); eq(Rep.BonusPercent(), 10)

ns.Reputation, ns.IS_FOREVER, reads = nil, false, 0
addon("Core/Reputation.lua"); Rep = ns.Reputation
Rep.OnBonusChanged(function() end)
eq(Rep.WithBonus(250), 250, "no Diplomat on retail"); eq(reads, 0); eq(#frames, 2, "retail watches nothing")
