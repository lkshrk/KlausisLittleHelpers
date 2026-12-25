local K = KLHSim

K.Test("Mail Keep keeps listed mail from Open All", function()
    K.Later(function()
        KLH.RunCommand("mailkeep remove sender Bert")
        A_Admin.CloseMailbox()
        A_Admin.ClearInbox()
    end)
    KLH.RunCommand("mailkeep add sender Bert")
    A_Admin.ClearInbox()
    A_Admin.AddMail("Bert", "Keep me", "text", 100)
    A_Admin.AddMail("Anna", "Open me", "text", 100)
    A_Admin.OpenMailbox()
    K.Pump(0.5)
    local verdict = {}
    for i = 1, GetInboxNumItems() do
        local _, _, sender = GetInboxHeaderInfo(i)
        verdict[sender] = OpenAllMail.ShouldSkipCurrentMail({ mailIndex = i }) and true or false
    end
    K.Equal(true, verdict.Bert, "mail of the listed sender is skipped")
    K.Equal(false, verdict.Anna, "other mail is skipped")
end)

K.Test("the layer prompt sits where KLH puts it", function()
    local toast = ShardTransferImminentFrame
    if not toast then
        -- The simulated retail client never loads the game's own prompt.
        toast = CreateFrame("Frame", "ShardTransferImminentFrame", UIParent)
        toast:SetSize(250, 50)
        A_Admin.FireEvent("ADDON_LOADED", "Blizzard_SocialToast")
    end
    K.True(toast, "the game's prompt is missing")
    toast:Show()
    K.Pump(0.2)
    K.Equal("DIALOG", toast:GetFrameStrata(), "strata of the prompt")
    local top = toast:GetTop()
    toast:Hide()
    K.True(math.abs(UIParent:GetHeight() - top - 320) < 2, "the prompt is not 320 below the top")
end)

K.Test("Farm Tracker counts a loot window once", function()
    local FT = KLH.FarmTracker
    if FT.Current() then FT.Stop() end
    K.Stub(_G, "GetNumLootItems", function() return 1 end)
    K.Stub(_G, "GetLootSourceInfo", function() return "Creature-0-1-1-1-1-1", 1 end)
    K.Stub(_G, "GetLootSlotLink", function() return "|Hitem:2589::::::::1:::::|h[Linen Cloth]|h" end)
    K.Stub(_G, "GetLootSlotType", function() return 1 end)
    K.Stub(_G, "GetLootSlotInfo", function() return 0, "Linen Cloth", 3, nil, 1 end)
    FT.ToggleFarming()
    for _ = 1, 2 do
        A_Admin.FireEvent("LOOT_READY", false)
        A_Admin.FireEvent("LOOT_CLOSED")
        K.Pump(0.2)
    end
    local item = FT.Current().items[2589]
    local count = type(item) == "table" and (item.quantity or item.count) or item
    FT.Stop()
    K.Equal(3, count, "cloth counted")
    K.True(not FT.Current(), "the session goes on after stopping")
end)

K.Test("the farm watcher shows its session and can be dragged", function()
    local FT, W = KLH.FarmTracker, KLH.UI.Watcher
    if FT.Current() then FT.Stop() end
    local settings = KLH.GetSettings("Watcher")
    K.Stub(settings, "point", settings.point)
    K.Later(function() if FT.Current() then FT.Stop() end end)
    FT.ToggleFarming()
    K.Pump(2)
    local frame = W.Frame()
    K.True(frame and frame:IsShown(), "no watcher while farming")
    K.True(K.HoverAll(frame, "hover on the watcher") > 0, "nothing reacts on the watcher")
    -- Without a mouse the simulated retail client loses the place of a frame that starts moving.
    K.Stub(frame, "StartMoving", function() end)
    K.Stub(frame, "StopMovingOrSizing", function() end)
    frame:GetScript("OnDragStart")(frame)
    frame:GetScript("OnDragStop")(frame)
    K.True(type(settings.point) == "table", "the dragged place is not kept")
end)

K.Test("a confirmation runs the answer that was clicked", function()
    local answers = {}
    local function Ask()
        K.True(KLH.UI.Confirm("KLH_SIM_CONFIRM", {
            text = "Sure?",
            accept = function() answers[#answers + 1] = "yes" end,
            cancel = function() answers[#answers + 1] = "no" end,
        }), "the dialog did not open")
        return _G[_G.StaticPopup_Visible("KLH_SIM_CONFIRM")]
    end
    K.Later(function() _G.StaticPopup_Hide("KLH_SIM_CONFIRM") end)
    local dialog = Ask()
    K.Equal("FULLSCREEN_DIALOG", dialog:GetFrameStrata(), "strata of the dialog")
    _G[dialog:GetName() .. "Button1"]:Click()
    dialog = Ask()
    _G[dialog:GetName() .. "Button2"]:Click()
    K.Equal("yes, no", table.concat(answers, ", "), "answers")
    K.True(not _G.StaticPopup_Visible("KLH_SIM_CONFIRM"), "the dialog stays open")
end)

K.Test("a value can be copied from a popup", function()
    K.Later(function() _G.StaticPopup_Hide("KLH_SIM_COPY") end)
    K.True(KLH.UI.CopyText("KLH_SIM_COPY", { text = "Copy this", value = "132834" }), "the popup did not open")
    local dialog = _G[_G.StaticPopup_Visible("KLH_SIM_COPY")]
    local box = dialog.EditBox or dialog.editBox or _G[dialog:GetName() .. "EditBox"]
    K.Equal("132834", box:GetText(), "text to copy")
    box:GetScript("OnEscapePressed")(box)
    K.True(not _G.StaticPopup_Visible("KLH_SIM_COPY"), "Escape does not close the popup")
end)

K.Test("names typed into a settings list are added and removed", function()
    K.Later(function() KLH.RunCommand("mailkeep remove sender Simone") end)
    KLH.OpenOptions(KLH.OptionsPageId("MailKeep"))
    K.Pump(0.5)
    local list
    for _, frame in ipairs(K.Walk(KLHHubWindow)) do
        if not list and frame:GetObjectType() == "EditBox" then list = frame end
    end
    K.True(list, "no text box on the Mail page")
    list:SetFocus()
    list:SetText("Simone")
    local changed = list:GetScript("OnTextChanged")
    if changed then changed(list, true) end
    list:GetScript("OnEnterPressed")(list)
    K.Pump(0.2)
    local senders = KLH.MailKeep.Store().senders
    K.Equal("Simone", senders[#senders], "sender added")
    for _, frame in ipairs(K.Walk(KLHHubWindow)) do
        if frame.entry == "Simone" then frame.remove:GetScript("OnClick")(frame.remove, "LeftButton") break end
    end
    K.True(senders[#senders] ~= "Simone", "the remove button leaves the sender")
end)
