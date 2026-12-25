local _, ns = ...
local Features = ns.HubFeatures

local EVENTS = { "PLAYER_ENTERING_WORLD", "TRADE_SHOW", "MAIL_SHOW" }

function Features.InGroupInstance(kinds)
    local _, kind = _G.IsInInstance()
    return kinds[ns.Plain.Text(kind) or ""] == true
end

function Features.OnEvent(event)
    local store = Features.Store()
    for _, key in ipairs(ns.featureOrder) do
        local spec = ns.features[key]
        local intro = spec.intro
        local hint = intro and intro.hint
        if hint and hint.event == event and not store.hinted[key]
            and (not intro.available or intro.available())
            and Features.State(spec).group == "needs" and (not hint.when or hint.when()) then
            store.hinted[key] = true
            ns.Print(hint.text .. " /klh features")
            return
        end
    end
end

local frame = CreateFrame("Frame")
for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event) ns.Hub.Call(Features.OnEvent, event) end)
