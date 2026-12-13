local Session = require("../src/Session")
local normal, event = {baseId="curse_city"}, {baseId="winter"}
local function base(id)
    return {displayName = id == "winter" and "Holiday Raid" or "Curse City"}
end
local offers = {normal, event}
local order, count, present = Session.raidOrder(offers, base, "Curse City", true, 24)
assert(present and count == 1 and order[1] == event and order[2] == normal)
order, count, present = Session.raidOrder(offers, base, "Auto", true, 23)
assert(present and count == 1 and #order == 2 and order[1] ~= normal)
order, count, present = Session.raidOrder({normal}, base, "Auto", true, 23)
assert(not present and order[1] == normal)
order = Session.raidOrder(offers, base, "Auto", false, 23)
assert(order[1] == normal and order[2] == event)
order = Session.raidOrder(offers, base, "marines", true, 23)
assert(#order == 1 and order[1] == event)
order = Session.raidOrder(offers, base, "Holiday Raid", true, 23)
assert(order[1] == event)
local christmas = {baseId = "christmas"}
local function localizedBase(id)
    return {displayName = id == "christmas" and "Winter Festival" or "Curse City"}
end
local rotation = {normal, christmas}
order, count, present = Session.raidOrder(rotation, localizedBase, "curse_city", true, 24)
assert(present and count == 1 and order[1] == christmas and order[2] == normal)
order, count, present = Session.raidOrder(rotation, localizedBase, "Auto", true, 23)
assert(present and count == 1 and #order == 2 and order[1] ~= normal)
assert(Session.holidayWins(" 0 / 25 ") == 0)
assert(Session.holidayWins("15/25") == 15)
assert(Session.holidayWins("26/25") == nil)
assert(Session.holidayWins("15:00") == nil)
order = Session.raidOrder(rotation, localizedBase, "Auto", true, 0)
assert(#order==1 and order[1]==normal)
order = Session.raidOrder(rotation, localizedBase, "christmas", true, 0)
assert(#order==0)
print("Holiday tests passed")
local Cycle=require("../src/RunCycle")
local Lineup=require("../src/LiveLineup")
local raid={}
function raid.allowanceWins(id) return id=="christmas" and 25 or 15 end
function raid.allowanceLeft(id,data,now) return raid.allowanceWins(id)-(data and data.used or 0) end
function raid.allowanceWait(id,data,now) return raid.allowanceLeft(id,data,now)==0 and 60 or 0 end
assert(Cycle.allowanceLeft(raid,{used=1},100,"christmas")==24)
assert(Cycle.allowanceLeft(raid,{used=9},100)==6)
assert(Cycle.allowanceWait(raid,{used=25},100,"christmas")==60)
order=Session.raidOrder(rotation,localizedBase,"Auto",true,24,true)
assert(#order==1 and order[1]==christmas)
order=Session.raidOrder(rotation,localizedBase,"Auto",true,0,true)
assert(#order==0)
local opened=0
local function claim() opened+=1;return true end
local function unexpected() error("Locked chest must not try to change teams") end
assert(Lineup.withTeam({"chest"},true,unexpected,unexpected,claim,true))
local team={"raid"}
assert(Lineup.withTeam({"chest"},true,function()return team end,function(t)team=t;return true end,claim,false))
assert(opened==2 and team[1]=="raid")
print("Separate win limits and locked/unlocked chest team handling passed")

-- A finished Holiday run must not keep farming active with regular wins left.
local cap=Cycle.allowanceWait(raid,{used=0},100)
assert(Cycle.entryWait(100,cap,nil,{continueReadyAt=600})==500)
assert(Cycle.entryWait(100,cap,nil,nil)==0)
assert(Cycle.entryWait(100,cap,135,nil)==35)
local regularOffers={{baseId="fire_clan"},{baseId="curse_city"}}
local ranked=Session.raidOrder(regularOffers,function(id) return {displayName=id} end,
    "Auto",false,0,cap>0,{"Holiday","Curse City","Marines"})
assert(ranked[1].baseId=="curse_city")
print("Holiday to regular raid handoff passed")

local config={TargetRaid="Auto",RaidPriority={"Holiday","Curse City","Marines"}}
table.insert(regularOffers,{baseId="christmas"})
local remaining=0
local function choose()
    local order=Session.raidOrder(regularOffers,function(id) return {displayName=id} end,
        "Auto",false,remaining,false,config.RaidPriority)
    return {gamemodeData=order[1]}
end
assert(Cycle.matchesPriority(config,"curse_city",choose))
assert(not Cycle.matchesPriority(config,"fire_clan",choose))
remaining=1
assert(not Cycle.matchesPriority(config,"curse_city",choose))
assert(Cycle.matchesPriority(config,"christmas",choose))
print("Highest eligible retry with Holiday capped and refilled passed")
