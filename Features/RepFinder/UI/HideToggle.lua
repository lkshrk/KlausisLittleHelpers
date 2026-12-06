local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local TOGGLE_SIZE, ICON_SIZE = 22, 14

function R.UI.HideFinishedToggle(parent, handlers)
    local b = R.UI.Style.Button(parent, { width = TOGGLE_SIZE, height = TOGGLE_SIZE, template = "UIMenuButtonStretchTemplate",
        tooltip = function(self)
            return { { left = "Hide completed", gold = true },
                { left = self.on and "Exalted and completed factions are hidden."
                    or "Exalted and completed factions are shown.", grey = true } }
        end,
        onClick = function() R.UI.Call(handlers, "onHideFinished") end })
    local face = R.UI.Style.ButtonFace(b, function() b:Paint() end)
    b.icon = face:CreateTexture(nil, "OVERLAY")
    b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)

    function b:Paint()
        local name = self.on and "completedHidden" or "completedShown"
        UI.Textures.ApplyOrDot(self.icon, name, ICON_SIZE)
        self.icon:SetAlpha(self.on and 1 or UI.IDLE_ALPHA)
    end

    function b:SetState(on)
        self.on = on and true or false
        self:Paint()
    end

    b:SetState(false)
    return b
end
