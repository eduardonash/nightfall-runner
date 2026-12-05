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
assert(next(Session.inventoryGains(nil, { gold=600000, gems=13000 })) == nil)
assert(next(Session.inventoryGains({ gold=600000, gems=13000 }, { gold=600000, gems=13000 })) == nil)
local actualGains = Session.inventoryGains({ gold=600000, gems=13000, raid_medal=370 }, { gold=601000, gems=13000, raid_medal=373, new_drop=2 })
assert(actualGains.gold == 1000 and actualGains.gems == nil and actualGains.raid_medal == 3 and actualGains.new_drop == 2)
local raidTotals = Session.new(0)
raidTotals:record({ runId="one", gamemodeId="raid", status="victory", rewards={{ kind="Item", itemId="gold", amount=1000 }} }, 60, 160, actualGains)
raidTotals:record({ runId="two", gamemodeId="raid", status="victory", rewards={{ kind="Item", itemId="gold", amount=500 }} }, 120, 220,
    Session.inventoryGains({gold=601000}, {gold=601500}))
assert(raidTotals.completed == 2 and raidTotals.rewards["item/gold"] == 1500 and raidTotals.rewards["item/gems"] == nil)
raidTotals:trackFarmCurrencies({ gold = 100, gems = 4, raid_medal = 8 }, 200)
raidTotals:trackFarmCurrencies({ gold = 115, gems = 2, raid_medal = 11 }, 202)
raidTotals:stopFarmTracking()
raidTotals:trackFarmCurrencies({ gold = 500, gems = 2, raid_medal = 11 }, 400)
raidTotals:trackFarmCurrencies({ gold = 503, gems = 3, raid_medal = 11 }, 405)
assert(raidTotals.farmRewards["item/gold"] == 18 and raidTotals.farmRewards["item/gems"] == 1 and raidTotals.farmRewards["item/raid_medal"] == 3)
assert(raidTotals.farmSeconds == 7 and raidTotals.rewards["item/gold"] == 1500)
assert(Session.selectTier("raid", 5, 10, level, function(tier) return tier <= 5 end, 4) == 4)
assert(Session.selectTier("raid", 5, 99, level, function(tier) return tier <= 5 end, 6) == nil)
assert(Session.selectTier("raid", 5, 10, level, function(tier) return tier >= 0 end, 0) == 0)
assert(Session.selectTier("raid", 5, 99, level, function() return true end, 2.5) == nil)
assert(Session.rates({gold=1000},3600).gold==1000)
assert(Session.rates({raid_medal=30},1800).raid_medal==60)
assert(Session.rates({gems=100},0).gems==0)
assert(Session.rates({gems=100},-5).gems==0)
assert(Session.number(1234567)=="1,234,567")
print("23 session checks passed")
