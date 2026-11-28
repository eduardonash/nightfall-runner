local Session = require("../src/Session")
local model = Session.new(10)
local snapshot = {
    runId = "raid-1", gamemodeId = "raid", status = "victory", clearTimeSeconds = 85,
    rewards = { { kind = "Item", itemId = "gems", amount = 30 }, { kind = "Item", itemId = "gems", amount = 20 } },
}
local event = model:record(snapshot, 100, 1000, { gems = 60, raid_medal = 5 })
assert(event and event.clearSeconds == 85 and event.completed == 1)
assert(event.drops["item/gems"] == 60 and event.drops["item/raid_medal"] == 5)
assert(model:record(snapshot, 110, 1010) == nil and model.completed == 1)
snapshot.runId = "defeat"
snapshot.status = "defeat"
assert(model:record(snapshot, 120, 1020) == nil)
snapshot.runId = "mission"
snapshot.status = "victory"
snapshot.gamemodeId = "stage"
assert(model:record(snapshot, 120, 1020) == nil)
assert(Session.duration(3661) == "01:01:01")
local level = function(_, tier) return 20 + (tier - 1) * 5 end
assert(Session.selectTier("raid", 5, 39, level, function(tier) return tier >= 1 end) == 4)
assert(Session.selectTier("raid", 5, 10, level, function(tier) return tier >= 1 end) == nil)
local nextModel = Session.new(0)
local fallback = nextModel:record({ runId = "timing", gamemodeId = "raid", status = "victory", startedAtServerTime = 100, rewards = {} }, 60, 160)
assert(fallback and fallback.clearSeconds == 60)
local restored = Session.new(0)
restored.seen = { ["42"] = true }
assert(restored:record({ runId = 42, gamemodeId = "raid", status = "victory" }, 60, 160) == nil)
print("10 session checks passed")
