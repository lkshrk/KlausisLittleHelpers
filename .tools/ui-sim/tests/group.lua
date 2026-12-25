local K = KLHSim

local function Soulstone(fn)
    local settings = KLH.GetSettings("SoulstoneReminder")
    A_Admin.SetPartySize(10)
    A_Admin.SetPartyMember(1, "Gul", 9, 60)
    A_Admin.SetPartyMember(2, "Anna", 5, 60)
    A_Admin.SetPlayerClass(9)
    A_Admin.SetInstanceInfo("Raid", "raid", 14, 25)
    K.Stub(_G, "UnitGroupRolesAssigned", function(unit) return UnitName(unit) == "Anna" and "HEALER" or "DAMAGER" end)
    K.Stub(_G, "UnitIsVisible", function() return true end)
    local count = C_Item.GetItemCount
    K.Stub(C_Item, "GetItemCount", function(id, ...) return id == 16896 and 1 or count(id, ...) end)
    K.Later(function()
        settings.enabled = false
        KLH.ApplyFeature("SoulstoneReminder")
        A_Admin.SetInCombat(false)
        A_Admin.SetInInstance(false)
        A_Admin.SetPlayerClass(2)
        A_Admin.SetPartySize(4)
    end)
    settings.enabled = true
    KLH.ApplyFeature("SoulstoneReminder")
    A_Admin.FireEvent("GROUP_ROSTER_UPDATE")
    K.Pump(1)
    fn(function() return K.Printed(function() KLH.RunCommand("soulstone") end) end)
end

local function Banner()
    for _, frame in ipairs({ UIParent:GetChildren() }) do
        if frame.isSoulstoneBanner then return frame:IsShown() end
    end
    return false
end

K.Test("Soulstone Reminder shows without a stone and hides with one", function()
    Soulstone(function(Explain)
        K.True(Explain():find("would show now", 1, true), "no reminder without a stone: " .. Explain())
        K.True(Banner(), "the banner is not on screen")
        K.Stub(C_UnitAuras, "GetUnitAuraBySpellID", function(unit, id)
            if id == 20707 and UnitName(unit) == "Anna" then return { spellId = 20707, sourceUnit = "player" } end
        end)
        A_Admin.FireEvent("UNIT_AURA", "raid3", {})
        K.Pump(6)
        K.True(Explain():find("shows nothing", 1, true), "still reminds with a stone: " .. Explain())
        K.True(not Banner(), "the banner stays with a stone")
    end)
end)

K.Test("Soulstone Reminder keeps quiet in combat", function()
    Soulstone(function(Explain)
        A_Admin.SetInCombat(true)
        K.Pump(1)
        K.True(Explain():find("shows nothing", 1, true), "reminds in combat: " .. Explain())
        K.True(not Banner(), "the banner stays in combat")
    end)
end)

if KLH.IS_FOREVER then
    K.Test("each press of the Conjured Trade key does its step", function()
        K.Later(function() A_Admin.SetPlayerClass(2) end)
        A_Admin.SetPlayerClass(8)
        local spec = KLH.features.ConjuredTrade
        K.True(KLH.LoadModule("ConjuredTrade"), "the module did not load")
        spec.enable(KLH.GetSettings("ConjuredTrade"))
        local G, done, snap = KLH.ConjuredTradeGame, {}, nil
        K.Stub(KLH.ConjuredTradeLogic, "Snapshot", function() return snap end)
        K.Stub(KLH.ConjuredTradeTrade, "Request", function(unit) done[#done + 1] = "request " .. unit end)
        K.Stub(_G, "InitiateTrade", function(unit) done[#done + 1] = "trade " .. unit end)
        K.Stub(_G, "ClickTradeButton", function(slot) done[#done + 1] = "slot " .. slot end)
        K.Stub(_G, "AcceptTrade", function() done[#done + 1] = "accept" end)
        K.Stub(C_Container, "PickupContainerItem", function() end)
        K.Stub(G, "Combat", function() return false end)
        local button = KLHConjuredTradeButton
        local function Press(state)
            snap = state
            button:GetScript("PreClick")(button, "LeftButton", false)
            local spell = button:GetAttribute("type") == "spell" and button:GetAttribute("spell")
            button:GetScript("PostClick")(button, "LeftButton", false)
            return spell
        end
        K.Equal(10140, Press({ wants = {}, short = { spell = 10140, items = { 8079 } } }), "spell without water")
        Press({ wants = {}, unit = "party1" })
        Press({ wants = {}, tradeOpen = true, placements = { { bag = 0, slot = 1, tradeSlot = 1 } } })
        Press({ wants = {}, tradeOpen = true, placements = {}, complete = true })
        K.Equal("request party1, trade party1, slot 1, accept", table.concat(done, ", "), "steps of the key")
    end)

    K.Test("Conjured Trade lets the player pick whom to trade", function()
        K.True(KLH.LoadModule("ConjuredTrade"), "the module did not load")
        local Pick, picked, tradable = KLH.ConjuredTradePick, {}, false
        K.Later(function() Pick.Stop() end)
        K.Stub(KLH.ConjuredTradeGame, "Tradable", function() return tradable, "range" end)
        local function Start() Pick.Start(function(unit) picked[#picked + 1] = unit end) end
        Start()
        K.Pump(0.1)
        K.True(_G.KLHConjuredTradePick:IsShown(), "no label at the cursor")
        A_Admin.FireEvent("PLAYER_TARGET_CHANGED")
        K.True(Pick.Active(), "a player out of range ends the pick")
        tradable = true
        A_Admin.FireEvent("PLAYER_TARGET_CHANGED")
        K.Equal("target", table.concat(picked, ","), "picked player")
        K.True(not _G.KLHConjuredTradePick:IsShown(), "the label stays after the pick")
        Start()
        K.Pump(Pick.PICK_TIMEOUT + 1)
        K.True(not Pick.Active(), "the pick never times out")
    end)

    K.Test("Rep Tracker counts gained reputation", function()
        local RT, id = KLH.RepTracker, 529
        local function Standing(value)
            A_Admin.SetReputationFactions({ { factionID = id, name = "Argent Dawn", reaction = 5,
                currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = value } })
            K.Pump(1)
        end
        Standing(4000)
        RT.Start(id)
        K.Pump(1)
        Standing(4250)
        Standing(4250)
        local model = RT.Model()
        RT.TogglePause()
        local paused = RT.HubState()
        RT.Stop()
        K.Equal(250, model.gain, "reputation gained")
        K.Equal("Paused", paused, "state while paused")
        K.True(not RT.Current(), "the session goes on after stopping")
    end)
end

K.Test("icon search finds icons by name", function()
    local provider = { GetNumIcons = function() return 2 end, GetIconByIndex = function(_, i) return i == 1 and 134400 or 132089 end }
    local S = KLH.IconSearch
    K.Equal("ability_ambush", (S.FileName(132089) or ""):lower(), "name of a known icon")
    K.True(#S.Results(provider, S.Query("ambush"), S.Names()) >= 1, "ambush finds nothing")
end)

K.Test("Features turns Boss Notes on", function()
    K.EnableBossNotes(false)
    local state = KLH.HubFeatures.State(KLH.features.BossNotes)
    K.Equal("Turn on", state.action, "action while off")
    state.run()
    K.Pump(0.5)
    K.True(KLH.IsRunning("BossNotes"), "Boss Notes is still off")
    K.Equal("ready", KLH.HubFeatures.State(KLH.features.BossNotes).group, "group once on")
end)
