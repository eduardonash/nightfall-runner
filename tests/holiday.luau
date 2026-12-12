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
local christmas = {baseId = "christmas"}
local function localizedBase(id)
    return {displayName = id == "christmas" and "Winter Festival" or "Curse City"}
end
local rotation = {normal, christmas}
order, count, present = Session.raidOrder(rotation, localizedBase, "curse_city", true, false)
assert(present and count == 1 and order[1] == christmas and order[2] == normal)
order, count, present = Session.raidOrder(rotation, localizedBase, "Auto", true, true)
assert(present and count == 0 and #order == 1 and order[1] == normal)
assert(Session.holidayWins(" 0 / 25 ") == 0)
assert(Session.holidayWins("15/25") == 15)
assert(Session.holidayWins("26/25") == nil)
assert(Session.holidayWins("15:00") == nil)
order = Session.raidOrder(rotation, localizedBase, "Auto", true, false, 0)
assert(#order==1 and order[1]==normal)
order = Session.raidOrder(rotation, localizedBase, "christmas", true, false, 0)
assert(#order==0)
print("Holiday tests passed")
