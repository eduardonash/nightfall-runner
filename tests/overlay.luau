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
