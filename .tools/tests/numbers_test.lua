addon("Core/Numbers.lua")
local N = ns.Numbers

eq(N.Format(0), "0"); eq(N.Format(999), "999"); eq(N.Format(1000), "1,000")
eq(N.Format(27726), "27,726"); eq(N.Format(1234567), "1,234,567"); eq(N.Format(100000), "100,000")
eq(N.Format(1499.5), "1,500", "rounds half up"); eq(N.Format(1499.4), "1,499")
eq(N.Format(-1234), "-1,234"); eq(N.Format(-0.4), "0", "no negative zero"); eq(N.Format(-999.6), "-1,000")
eq(N.Format(1e15), "1,000,000,000,000,000")
eq(N.Format(1 / 0), tostring(1 / 0), "infinity is left as is"); eq(N.Format("x"), "x")

eq(N.Decimal(12.5, 1), "12.5"); eq(N.Decimal(1234.56, 1), "1,234.6"); eq(N.Decimal(-0.04, 1), "0.0")
eq(N.Decimal(-3.25, 2), "-3.25"); eq(N.Decimal(7, 0), "7")

eq(N.Plural(1, "1 icon", "%d icons"), "1 icon"); eq(N.Plural(27726, "1 icon", "%d icons"), "27,726 icons")
eq(N.Plural(0, "1 icon", "%d icons"), "0 icons")

_G.LARGE_NUMBER_SEPERATOR, _G.DECIMAL_SEPERATOR = ".", ","
eq(N.Format(27726), "27.726", "the client's separator"); eq(N.Format(-1234567), "-1.234.567")
eq(N.Decimal(1234.5, 1), "1.234,5", "German decimals stay unambiguous"); eq(N.DecimalSeparator(), ",")
eq(N.Plural(2500, "1 recipe", "%d recipes"), "2.500 recipes")
_G.LARGE_NUMBER_SEPERATOR, _G.DECIMAL_SEPERATOR = "", nil
eq(N.Format(1000), "1,000", "an empty separator falls back to a comma")
_G.LARGE_NUMBER_SEPERATOR = nil

addon("Core/UI.lua")
eq(ns.UI.FormatNumber, N.Format); eq(ns.UI.FormatDecimal, N.Decimal); eq(ns.UI.Plural, N.Plural)
eq(ns.UI.FormatMoney(123456789), "12,345g 68s")
