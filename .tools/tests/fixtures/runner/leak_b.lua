eq(rawget(_G, "KLH_RUNNER_LEAK"), nil, "a new global from an earlier file is gone")
eq(type(string.format), "function", "a replaced global is back")
