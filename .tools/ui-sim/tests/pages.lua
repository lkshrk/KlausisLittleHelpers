local K = KLHSim

local function Inside(frame, what)
    local l, b, w, h = frame:GetRect()
    K.True(l, what .. " has no place on the screen")
    K.True(l >= -1 and b >= -1 and l + w <= UIParent:GetWidth() + 1 and b + h <= UIParent:GetHeight() + 1, what .. " is off the screen")
end

K.Test("loads without errors", function()
    K.True(KLH, "KLH is not loaded")
    K.Pump(3)
end)

K.Test("every hub page opens and draws", function()
    K.EnableBossNotes(true)
    local seen = 0
    for _, section in ipairs(KLH.Hub.Sections()) do
        KLH.Hub.Open(section.id)
        K.Pump(1)
        K.Clean("page " .. section.id)
        K.Equal(section.id, KLH.Hub.Current(), "page shown")
        Inside(KLHHubWindow, "page " .. section.id)
        seen = seen + 1
    end
    K.True(seen >= 5, "only " .. seen .. " pages")
end)

K.Test("every settings page opens", function()
    local seen = 0
    for id, page in pairs(KLH.OptionsRoot().args) do
        KLH.OpenOptions(id)
        K.Pump(0.2)
        K.Clean("settings page " .. id)
        K.Equal("settings", KLH.Hub.Current(), "page shown for settings page " .. id)
        K.True(K.ShowsTitle(KLHHubWindow, page.name), "settings page " .. id .. " is not the one shown")
        seen = seen + 1
    end
    K.True(seen >= 5, "only " .. seen .. " settings pages")
end)

K.Test("the slash command toggles the window", function()
    KLHHubWindow:Hide()
    KLH.RunCommand("")
    K.True(KLHHubWindow:IsShown(), "/klh did not open the window")
    KLH.RunCommand("")
    K.True(not KLHHubWindow:IsShown(), "/klh did not close the window")
end)

K.Test("the Boss Notes preview opens beside the main window", function()
    K.EnableBossNotes(true)
    KLH.Hub.Open("bossnotes")
    KLHHubWindow:ClearAllPoints()
    KLHHubWindow:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -300, -200)
    KLH.RunCommand("notes show")
    K.Pump(0.5)
    local note, hub = KLHBossNotesWindow, KLHHubWindow
    K.True(note:IsShown(), "the preview is not shown")
    Inside(note, "the preview")
    K.True(note:GetLeft() >= hub:GetRight() or note:GetRight() <= hub:GetLeft()
        or note:GetBottom() >= hub:GetTop() or note:GetTop() <= hub:GetBottom(), "the preview covers the main window")
end)

K.Test("Boss Notes switches off and on again", function()
    K.EnableBossNotes(false)
    K.True(not KLHBossNotesWindow:IsShown(), "the note window stays after switching off")
    K.EnableBossNotes(true)
    KLH.Hub.Open("bossnotes")
end)
