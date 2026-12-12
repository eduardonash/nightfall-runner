local Session = require("../src/Session")
local normal, event = {baseId="curse_city"}, {baseId="winter"}
local function base(id)
    return {displayName = id == "winter" and "Holiday Raid" or "Curse City"}
end
local offers = {normal, event}
local order, count, present = Session.raidOrder(offers, base, "Curse City", true, false)
assert(present and count == 1 and order[1] == event and order[2] == normal)
order, count, present = Session.raidOrder(offers, base, "Auto", true, true)
assert(present and count == 0 and #order == 1 and order[1] == normal)
order, count, present = Session.raidOrder({normal}, base, "Auto", true, true)
assert(not present and order[1] == normal)
order = Session.raidOrder(offers, base, "Auto", false, false)
assert(order[1] == normal and order[2] == event)
order = Session.raidOrder(offers, base, "marines", true, true)
assert(#order == 0)
order = Session.raidOrder(offers, base, "Holiday Raid", true, true)
assert(order[1] == event)
print("Holiday tests passed")
