local Build = setfenv(assert(loadfile(".tools/tests/crafting_page_fixture.lua")), getfenv(1))()
local List = assert(loadfile(".tools/tests/crafting_list.lua"))()

local function RowOf(panel, name)
    return List.Find(panel, function(frame) return frame.ShowColumn and frame:Cell("name"):GetText() == name end)
end

local function Flat(lines)
    local out = {}
    for i, l in ipairs(lines or {}) do
        out[i] = l.left .. (l.gold and "[gold]" or "") .. (l.green and "[green]" or "") .. (l.grey and "[grey]" or "")
    end
    return table.concat(out, "|")
end

do
    local fx = Build({ state = "typical" })
    local page, env, D, UI = fx.page, fx.env, fx.D, fx.ns.UI
    local F, R = D.Format, D.Remaining
    eq(F.Left(1), "1 min"); eq(F.Left(59), "1 min"); eq(F.Left(61), "2 min"); eq(F.Left(3599), "60 min"); eq(F.Left(3600), "1h")
    eq(F.Left(100800), "28h"); eq(F.Left(342000), "3d 23h")

    local row = RowOf(page.panel, "Recipe 5")
    local _, col = row:Cell("name")
    local hit = col.hit
    ok(hit and hit:IsShown() and hit.mouse == true, "the clock of a cooldown recipe takes the mouse")
    eq(select(2, RowOf(page.panel, "Recipe 9"):Cell("name")).hit, nil, "a recipe without a cooldown has no hit frame")

    local now, shown, items = 1000, nil, 0
    local realLines, realItem, realHide = UI.ShowLinesTooltip, UI.ShowItemTooltip, UI.HideTooltip
    UI.ShowLinesTooltip = function(owner, lines) shown = { owner = owner, text = Flat(lines) } end
    UI.ShowItemTooltip = function() items = items + 1 end
    UI.HideTooltip = function() shown = nil end
    fx.SetG("GetTime", function() return now end)
    local HEAD = "Recipe 5 cooldown[gold]|Cooldown: 3d 23h"

    env.Fire(hit, "OnEnter")
    eq(shown.owner, hit); eq(shown.text, HEAD, "without the spell API only the cooldown itself")
    ok(row.hl:IsShown(), "the row keeps its wash under the clock"); eq(row.toolHover, true)

    local SECRET = 987654
    local info, known, asked = { startTime = 400, duration = 342000 }, false, nil
    fx.SetG("C_Spell", { GetSpellCooldown = function(spell) asked = spell return info end })
    fx.SetG("C_SpellBook", { IsSpellKnown = function() return known end })
    env.Fire(hit, "OnEnter")
    eq(asked, 5005, "the recipe's own spell"); eq(shown.text, HEAD .. "|Ready in 3d 23h", "a running cooldown")
    now = 400 + 342000 - 1500
    page.scripts.OnUpdate(page, 61)
    eq(shown.text, HEAD .. "|Ready in 25 min", "the minute tick keeps an open tooltip current")
    D.Page.Update()
    eq(shown.owner, hit); eq(shown.text, HEAD .. "|Ready in 25 min", "and a redraw under the mouse keeps it")

    info, known = { startTime = 0, duration = 0 }, true
    env.Fire(hit, "OnEnter")
    eq(shown.text, HEAD .. "|Ready now[green]", "known and off cooldown")
    info = { startTime = now - 1, duration = 1.5 }
    env.Fire(hit, "OnEnter")
    eq(shown.text, HEAD .. "|Ready now[green]", "the global cooldown is no cooldown")
    known = false
    eq(Flat(R.Lines("Moon", 342000, 5005, false, now)), "Moon cooldown[gold]|Cooldown: 3d 23h|Not learned.[grey]", "unknown and TSM has no cost for it")
    eq(Flat(R.Lines("Moon", 342000, 5005, true, now)), "Moon cooldown[gold]|Cooldown: 3d 23h", "unknown here but learned on the account says nothing")
    known = SECRET
    fx.SetG("issecretvalue", function(v) return v == SECRET end)
    eq(Flat(R.Lines("Moon", 342000, 5005, true, now)), "Moon cooldown[gold]|Cooldown: 3d 23h", "a secret known flag counts as unknown")
    info, known = { startTime = SECRET, duration = SECRET }, true
    env.Fire(hit, "OnEnter")
    eq(shown.text, HEAD, "secret cooldown values show only the cooldown")
    info = SECRET
    env.Fire(hit, "OnEnter")
    eq(shown.text, HEAD)
    fx.SetG("issecretvalue", nil)
    info = nil
    env.Fire(hit, "OnEnter")
    eq(shown.text, HEAD, "a spell the client does not find")
    fx.SetG("C_Spell", { GetSpellCooldown = function() error("boom") end })
    env.Fire(hit, "OnEnter")
    eq(shown.text, HEAD, "a failing read")
    fx.SetG("C_Spell", { GetSpellCooldown = function() return info end })
    info = { startTime = now + 2 ^ 32 / 1000 - 1000, duration = 342000 }
    eq(select(2, R.Read(5005, now)), 341000, "a start past the clock's wrap is read back")
    info = { startTime = now + 500, duration = 342000 }
    eq(R.Read(5005, now), "ready", "an impossible remaining time is no cooldown")
    eq(R.Read(nil, now), nil)

    env.Fire(hit, "OnLeave")
    eq(shown, nil, "leaving hides it"); eq(row.hl:IsShown(), false); eq(row.hover, false)
    env.Fire(row, "OnEnter")
    eq(items, 1, "back on the row its item tooltip shows again"); eq(row.toolHover, false)
    env.Fire(row, "OnLeave")

    info = { startTime = 400, duration = 342000 }
    now = 1000
    local lines = D.Tooltip.Lines(row.item, now)
    local last = lines[#lines]
    eq(last.left, "  Cooldown"); eq(last.right[1].text, "3d 23h"); eq(last.right[2].text, " (ready in 3d 23h)"); eq(last.right[2].color, "grey")
    info, known = { startTime = 0, duration = 0 }, true
    lines = D.Tooltip.Lines(row.item, now)
    eq(lines[#lines].right[2].text, " (ready now)")
    known = false
    lines = D.Tooltip.Lines(row.item, now)
    eq(#lines[#lines].right, 1, "no bracket when unknown")
    eq(R.Spell({ { 1, 0, 0, 1, "a", {}, 7200 }, { 2, 0, 0, 1, "b", {}, 342000 }, { 3, 0, 0, 1, "c", {}, 342000 } }, 342000), 2, "the first recipe with that cooldown")
    eq(R.Spell(nil, 5), nil)

    eq(#row.cd.others, 0, "a cooldown of its own shares with nothing")
    eq(Flat(R.Lines("Moon", 342000, 5005, true, now, { "A" })),
        "Moon cooldown[gold]|Cooldown: 3d 23h|Shares its cooldown with 1 other recipe.[grey]|A[grey]")
    eq(Flat(R.Lines("Moon", 342000, 5005, true, now, { "A", "B", "C" })),
        "Moon cooldown[gold]|Cooldown: 3d 23h|Shares its cooldown with 3 other recipes.[grey]|A, B, C[grey]")
    eq(Flat(R.Lines("Moon", 342000, 5005, true, now, { "A", "B", "C", "D", "E" })),
        "Moon cooldown[gold]|Cooldown: 3d 23h|Shares its cooldown with 5 other recipes.[grey]|A, B, C and 2 more[grey]", "at most three names")
    local list = fx.ns.Data.Recipes.list
    list[5].group, list[10].group, list[1].group = 310, 310, 310
    D.Catalog.Reset()
    local entries = D.Catalog.Entries()
    eq(table.concat(D.Catalog.Sharing(entries[5]), ","), "Recipe 10", "recipes of one cooldown category share it")
    eq(#D.Catalog.Sharing(entries[1]), 0, "a category on a recipe without a cooldown counts for nothing")
    eq(table.concat(D.View.Row(entries[10], { tier = 0 }).cd.others, ","), "Recipe 5", "the row carries the other recipes")
    local mark = D.Catalog.Mark()
    list[10].bop = true
    D.Catalog.Reset()
    entries = D.Catalog.Entries()
    eq(#entries, #list - 1, "a recipe whose item binds on pickup is left out")
    for _, entry in ipairs(entries) do ok(entry.name ~= "Recipe 10", "no entry for it") end
    eq(D.Catalog.Recipes(list[10][3]), nil, "no recipes for its item, so no tooltip block")
    eq(#D.Catalog.Sharing(entries[5]), 0, "and no cooldown shared with it")
    ok(D.Catalog.Mark() ~= mark, "a stored scan of the old list is outdated")
    list[10].bop = nil
    D.Catalog.Reset()

    UI.ShowLinesTooltip, UI.ShowItemTooltip, UI.HideTooltip = realLines, realItem, realHide
    fx.Done()
end
