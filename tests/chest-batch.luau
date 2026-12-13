local Batch=require("../src/ChestBatch")
local Lineup=require("../src/LiveLineup")

local function simulate(arrival, useKeys, locked, failFirst)
    local time=0
    local team={"raid"}
    local events={}
    local function equip(ids)
        team=ids
        table.insert(events,ids[1])
        return true
    end
    local function findNext(tried)
        if useKeys and time>=arrival and not tried.key then return {id="key",free=false} end
    end
    local function claim(chest)
        assert(team[1]==(locked and "raid" or "drop"))
        table.insert(events,chest.id)
        return not failFirst or chest.id~="small"
    end
    local function collect()
        return Batch.run({id="small",free=true},findNext,claim,useKeys,
            function()return time end,function(seconds)time+=seconds end,function()return false end)
    end
    assert(Lineup.withTeam({"drop"},true,function()return team end,equip,collect,locked))
    assert(team[1]=="raid")
    return table.concat(events,","),time
end
local events,time=simulate(0.3,true)
assert(events=="drop,small,key,raid" and time>=0.3 and time<0.4)
events,time=simulate(0.14,true)
assert(events=="drop,small,key,raid" and time<0.2)
events,time=simulate(0.59,true)
assert(events=="drop,small,key,raid" and time<=0.6)
events,time=simulate(0,true)
assert(events=="drop,small,key,raid" and time==0)
events,time=simulate(math.huge,true)
assert(events=="drop,small,raid" and time==0.6)
events,time=simulate(0,false)
assert(events=="drop,small,raid" and time==0)
assert(simulate(0,true,true)=="small,key")
assert(simulate(0,true,false,true)=="drop,small,key,raid")
print("Chest batch: delayed, available, absent and disabled keys, team lock and failed claim passed")

local config={UseChestKeys=true,PreserveKeysForHoliday=true}
for _,id in ipairs({"curse_city","fire_clan","marines","ant_hive","future"}) do
    assert(not Batch.keysAllowed(config,id))
    events,time=simulate(0,Batch.keysAllowed(config,id))
    assert(events=="drop,small,raid" and time==0)
end
assert(not Batch.keysAllowed(config,nil))
assert(simulate(0.3,Batch.keysAllowed(config,"christmas"))=="drop,small,key,raid")
config.PreserveKeysForHoliday=false
assert(Batch.keysAllowed(config,"curse_city"))
config.UseChestKeys=false
assert(not Batch.keysAllowed(config,"christmas"))
config.PreserveKeysForHoliday=true
assert(not Batch.keysAllowed(config,"christmas"))
print("Holiday key reservation and free-only override passed")
