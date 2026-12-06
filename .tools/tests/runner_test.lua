local lua = arg and arg[-1] or "lua5.1"
local pipe = assert(io.popen(lua .. " .tools/tests/run.lua .tools/tests/fixtures/runner/leak_a.lua .tools/tests/fixtures/runner/leak_b.lua 2>&1; echo \"exit=$?\""))
local out = pipe:read("*a")
pipe:close()
ok(out:find("leak_a.lua: error: [^\n]*seeded failure after a global write"), "the seeded failure is reported: " .. out)
ok(not out:find("leak_b.lua", 1, true), "the next file starts from clean globals: " .. out)
ok(out:find("1 failure(s)", 1, true), "only the seeded failure: " .. out)
ok(out:find("exit=1", 1, true), "and the run fails")
