local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local WIDTH = 128

function R.TrackState(factionID)
    local RT = ns.RepTracker
    if not RT or not ns.IsRunning("RepTracker") or (ns.EnableFailed and ns.EnableFailed("RepTracker")) then return "none" end
    local session = RT.Current()
    if not session then return "start" end
    return session.faction == factionID and "tracking" or "switch"
end

local DETAIL = {
    start = "Starts a reputation session for %s.",
    switch = "The running session switches to %s.",
    tracking = "Already tracking %s.",
}

function R.UI.TrackButton(parent, handlers)
    local b
    b = R.UI.Style.Button(parent, { text = "Track this faction", width = WIDTH, template = "UIMenuButtonStretchTemplate",
        tooltip = function(self)
            local detail = DETAIL[self.state]
            if not (detail and self.fm) then return nil end
            return { { left = "Track this faction", gold = true }, { left = detail:format(self.fm.faction.name or ""), grey = true } }
        end,
        onClick = function(self)
            if self.state == "start" or self.state == "switch" then R.UI.Call(handlers, "onTrack", self.fm) end
        end })
    local label = b:GetFontString()
    if label then label:SetWordWrap(false) end

    function b:Refresh(fm)
        self.fm = fm
        self.state = fm and not fm.currency and R.TrackState(fm.faction.id) or "none"
        self:SetShown(self.state ~= "none")
        self:SetActive(self.state ~= "tracking")
    end

    return b
end
