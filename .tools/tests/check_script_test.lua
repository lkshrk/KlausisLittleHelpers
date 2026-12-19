local CLEAN = "env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE -u GIT_OBJECT_DIRECTORY -u GIT_COMMON_DIR -u GIT_ALTERNATE_OBJECT_DIRECTORIES -u GIT_PREFIX"

local function run(setup, outer)
    local dir = os.tmpname()
    os.remove(dir)
    assert(os.execute("mkdir -p '" .. dir .. "/scripts' && cp scripts/check.sh '" .. dir .. "/scripts/'") == 0)
    local prefix = (outer or "") .. " " .. CLEAN
    if setup then assert(os.execute(prefix .. " sh -c \"cd '" .. dir .. "' && " .. setup .. "\"") == 0) end
    local pipe = assert(io.popen(prefix .. " GIT_CEILING_DIRECTORIES='" .. dir .. "/..' bash '" .. dir .. "/scripts/check.sh' 2>&1; printf '\\nexit:%s' $?"))
    local output = pipe:read("*a")
    pipe:close()
    os.execute("rm -rf '" .. dir .. "'")
    return output
end
local outside = run()
ok(outside:find("not a git work tree", 1, true), "outside a checkout it says why: " .. outside)
ok(outside:find("exit:1", 1, true), "and fails")
local empty = run("git init -q . && git add scripts/check.sh")
ok(empty:find("no Lua files to compile", 1, true), "an empty Lua file list fails: " .. empty)
ok(empty:find("exit:1", 1, true))

local other = os.tmpname()
os.remove(other)
assert(os.execute("mkdir -p '" .. other .. "' && printf 'sentinel' > '" .. other .. "/index'") == 0)
local hooked = run("git init -q . && git add scripts/check.sh", "GIT_INDEX_FILE='" .. other .. "/index'")
local f = assert(io.open(other .. "/index", "rb"))
local kept = f:read("*a")
f:close()
os.execute("rm -rf '" .. other .. "'")
ok(hooked:find("no Lua files to compile", 1, true), "a hook's GIT_INDEX_FILE does not leak into the test: " .. hooked)
eq(kept, "sentinel", "the outside index stays untouched")
