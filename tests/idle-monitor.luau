local IdleMonitor = require("../src/IdleMonitor")
local calls = {}
local monitor = IdleMonitor.new(function() table.insert(calls, "pointer") end, function() table.insert(calls, "viewport") end)
assert(monitor:handle(120, 120) == nil and monitor.method == "primary")
assert(monitor:handle(150, 150):find("still reports idle", 1, true) and monitor.method == "fallback")
assert(monitor:handle(180, 180) and monitor.method == "primary")
assert(monitor:handle(120, 300) == nil and monitor.method == "primary")
assert(table.concat(calls, ",") == "pointer,viewport,pointer,pointer")

local fallback = IdleMonitor.new(function() error("Unavailable") end, function() end)
assert(fallback:handle(120, 120) == nil and fallback.method == "fallback")
local unavailable = IdleMonitor.new(function() return false end, function() error("Unavailable") end)
assert(unavailable:handle(120, 120):find("unavailable", 1, true) and unavailable.method == nil)
print("Idle input tests passed for fallback, persistent idle and unsupported clients")
