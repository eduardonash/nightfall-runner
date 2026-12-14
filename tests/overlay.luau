local Color3={fromRGB=function() return 0 end}
local Overlay=require("../src/Overlay")
local candy,medal="item/candy_cane","item/raid_medal"
local rewards={[candy]=13366,[medal]=10,["item/challenge_key"]=1}
local holiday=Overlay.rewardLayout("christmas",false,rewards)
assert(holiday[candy]==3 and holiday[medal]>3 and holiday["item/challenge_key"]>3)
assert(Overlay.rewardLayout("christmas",false,{})[candy]==3)
local normal=Overlay.rewardLayout("fire_clan",false,rewards)
assert(normal[medal]==3 and normal[candy]>3)
local farm=Overlay.rewardLayout("christmas",true,rewards)
assert(farm[medal]==3 and not farm[candy])
print("Holiday, regular and farming reward layouts passed")
local Cycle=require("../src/RunCycle")
local raid={}
function raid.allowanceWins(base) return base=="christmas" and 25 or 15 end
function raid.allowanceLeft(base,data,now) return raid.allowanceWins(base)-(data and data.used or 0) end
function raid.allowanceRefillIn(base,now)
    local period=base=="christmas" and 21600 or 3600
    return period-now%period
end
local wins,time=Overlay.refillText(Cycle.refillStats(raid,{used=3},3599.9))
assert(wins=="12/15" and time=="00:00:01")
wins,time=Overlay.refillText(Cycle.refillStats(raid,nil,3599.9,"christmas"))
assert(wins=="25/25" and time=="05:00:01")
wins,time=Overlay.refillText(Cycle.refillStats(raid,{used=15},3600))
assert(wins=="0/15" and time=="01:00:00")
wins,time=Overlay.refillText(nil)
assert(time=="--:--:--")
print("Separate regular and Holiday timers, rollover and unavailable data passed")
