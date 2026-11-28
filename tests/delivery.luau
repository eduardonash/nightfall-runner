local Delivery = require("../src/Delivery")
local state = { stopped = false, webhookStatus = "" }
local describe = function() return "Gold × 10" end
local duration = function() return "00:01:00" end
local queue = Delivery.new(state, "https://discord.com/api/webhooks/1/fixture", function() error("This fixture must not send HTTP") end, {}, describe, duration)
local event = { runId = "run-1", clearSeconds = 60, completed = 1, elapsedSeconds = 60, drops = {}, totals = {} }
queue:enqueue(event, "Marines")
queue:enqueue(event, "Marines")
assert(#queue.queue == 1)
local saved = queue:checkpoint()
local restored = Delivery.new(state, "https://discord.com/api/webhooks/1/fixture", function() end, {}, describe, duration)
restored:restore(saved)
restored:enqueue(event, "Marines")
assert(#restored.queue == 1)
assert(restored.queue[1].payload.embeds[1].title == "Raid completed · Marines")
assert(#restored.queue[1].payload.allowed_mentions.parse == 0)
restored.inFlight = table.remove(restored.queue, 1)
assert(#restored:checkpoint().queue == 1)
print("5 delivery checkpoint checks passed")
