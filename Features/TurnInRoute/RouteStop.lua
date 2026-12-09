local _, ns = ...
local RP = ns.RoutePlanner

function RP.ConfirmStop()
    local count = RP.LegCount()
    if count == 0 then
        if RP.Active() then RP.Abort() end
        return false
    end
    local serial = RP.RouteSerial()
    local text = ("Stop the route? Its %d %s %s removed."):format(count, count == 1 and "stop" or "stops", count == 1 and "is" or "are")
    return ns.UI.Confirm("KLH_STOP_ROUTE", {
        text = text,
        button1 = "Stop",
        button2 = _G.CANCEL or "Cancel",
        accept = function()
            if RP.RouteSerial() == serial and RP.LegCount() > 0 then RP.Abort() end
        end,
    })
end
