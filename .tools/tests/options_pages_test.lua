local Build = setfenv(assert(loadfile(".tools/tests/options_pages_fixture.lua")), getfenv(1))()

local fx = Build()
local good, problem = pcall(function()
    local Win = fx.Win
    local seen = { columns2 = 0, enabled = 0, strips = 0, values = 0 }
    for _, client in ipairs({ "forever", "retail" }) do
        fx.SetClient(client)
        for _, entry in ipairs(fx.Entries()) do
            Win.focus = nil
            Win.Show(nil, { page = entry.id })
            eq(Win.pageId, entry.id, client .. ": " .. entry.id .. " opens")
            for _, b in ipairs(Win.entries) do
                ok(not ns.UI.IsCut(b.label, b.labelWidth), client .. ": the sidebar line fits: " .. tostring(b.entry.label))
            end
            for _, p in ipairs(Win.placed) do
                if p.cell.columns == 2 then seen.columns2 = seen.columns2 + 1 end
                if p.control.switch then seen.enabled = seen.enabled + 1 end
                if p.control.class == "action" then seen.strips = seen.strips + 1 end
                if p.control.class == "field" or p.control.class == "input" then seen.values = seen.values + 1 end
            end
            if entry.id == "BossNotes" then
                local list = {}
                for _, p in ipairs(Win.placed) do list[#list + 1] = p.cell.row .. ":" .. p.control.key end
                eq(table.concat(list, " "), "1:help 2:enabled 3:autoOpen 3:follow 4:hideEmpty 4:combatLock 5:fight 6:lookHeader 7:font 8:fontSize 9:opacity",
                    client .. ": Boss Notes: Enabled alone, behaviour, then the look under its header")
            end
            if entry.id == "qol" then
                local soul, rows = {}, {}
                for _, p in ipairs(Win.placed) do
                    local key = tostring(p.control.key)
                    if key:find("^SoulstoneReminder_") and p.control.kind ~= "header" then
                        local r = p.cell.row
                        if not rows[r] then rows[r] = {}; soul[#soul + 1] = rows[r] end
                        rows[r][#rows[r] + 1] = key:gsub("^SoulstoneReminder_", "")
                    end
                end
                for i, row in ipairs(soul) do soul[i] = table.concat(row, "+") end
                eq(table.concat(soul, " | "), client == "forever" and "help | enabled | instances | placed | banner+sound+announce | whisper | test+resetPosition"
                    or "help | enabled | placed | banner+sound+announce | test+resetPosition",
                    client .. ": Soulstone: text, Enabled alone, dropdowns, toggles, then both actions on the last row")
            end
        end
    end
    fx.SetClient("forever")
    Win.Show(nil, { page = "profiles" })
    local new
    for _, p in ipairs(Win.placed) do if p.control.class == "input" and p.control.key == "new" then new = p.widget end end
    ok(new, "Profiles has the New profile box")
    local function Has(name)
        for _, n in ipairs(fx.db:GetProfiles()) do if n == name then return true end end
        return false
    end
    new.box:SetFocus(); new.box:SetText("Fresh"); new.box:ClearFocus()
    ok(not Has("Fresh"), "typing a new profile name and clicking elsewhere creates no profile")
    eq(new.box.text, "Fresh", "the typed name stays in the box")
    new.box.scripts.OnEnterPressed(new.box)
    ok(Has("Fresh"), "Enter then creates it")
    ok(seen.columns2 > 0 and seen.enabled > 0 and seen.strips > 0 and seen.values > 0,
        "the pages meet 2-column runs, Enabled rows, button strips and value rows")
end)

fx.Restore()
if not good then error(problem, 0) end
