-- Runs in the calling test's environment (setfenv): Point, W and Find are that file's.
return function(Point, W)
  return function(win, Lay)
    local out = {}
    local function Want(o, point, i, want, what)
        local p = o and Point(o, point)
        if not p or p[i] ~= want then out[#out + 1] = what .. " " .. point .. " " .. tostring(p and p[i]) .. ", want " .. tostring(want) end
    end
    local list = win.list
    local listTop = list and Point(list, "TOPLEFT")
    Want(list, "TOPLEFT", 4, Lay.PAD, "list x")
    Want(list, "BOTTOMLEFT", 5, Lay.BOTTOM, "list bottom")
    if not list or list.width ~= 392 then out[#out + 1] = "list width " .. tostring(list and list.width) .. ", want 392" end
    Want(win.detail, "TOPLEFT", 4, Lay.PAD + ((list and list.width) or 0) + Lay.PAD, "detail x")
    Want(win.detail, "TOPLEFT", 5, listTop and listTop[5], "detail top")
    Want(win.detail, "BOTTOMRIGHT", 4, -Lay.PAD, "detail right")
    Want(win.detail, "BOTTOMRIGHT", 5, Lay.BOTTOM, "detail bottom")
    Want(win.header.countIcon, "CENTER", 4, Lay.PAD + Lay.LABEL_X + Lay.STATUS_ICON / 2, "count icon")
    Want(win.header.hide, "TOPRIGHT", 4, -Lay.PAD, "hide toggle")
    Want(win.header.rule, "TOPLEFT", 4, Lay.PAD, "rule")
    Want(win.header.rule, "TOPRIGHT", 4, -Lay.PAD, "rule right")
    W.Each(win, function(o, path)
        if W.Kind(o) == "zoneHeader" then
            if o.height ~= Lay.HEADER_H then out[#out + 1] = path .. " header height " .. tostring(o.height) end
            Want(o.label, "LEFT", 4, Lay.LABEL_X, path .. " label")
        end
    end)
    return out
  end
end
