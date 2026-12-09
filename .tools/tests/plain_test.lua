addon("Core/Plain.lua")
local P = ns.Plain
_G.issecretvalue = nil
eq(P.IsSecret(1), false, "no issecretvalue: nothing is secret")
eq(P.Number(5), 5); eq(P.Text("a"), "a"); eq(P.Value(false), false)
local secret = {}
_G.issecretvalue = function(v) return v == secret end
eq(P.IsSecret(secret), true); eq(P.IsSecret(1), false)
eq(P.Value(secret), nil); eq(P.Value("x"), "x")
eq(P.Number(secret), nil); eq(P.Number("5"), nil, "a numeric string is not a number"); eq(P.Number(5), 5)
eq(P.Text(secret), nil); eq(P.Text(5), nil); eq(P.Text("t"), "t")
eq(P.Flag(true), true); eq(P.Flag(1), false); eq(P.Flag(secret), false)
eq(select("#", P.Number(secret)), 1, "always one value, so type() can take it")
