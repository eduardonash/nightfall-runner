local Session=require("../src/Session")
local Cycle=require("../src/RunCycle")
local function base(id) return {displayName=id} end
local regular={baseId="curse_city"}
local holiday={baseId="christmas"}
local function choose(offers,wins,capped)
    return Session.raidOrder(offers,base,"curse_city",false,wins,capped,{"Curse City"},true)
end
assert(#choose({regular},25,false)==0)
assert(#choose({regular,holiday},0,false)==0)
assert(choose({regular,holiday},2,true)[1]==holiday)
assert(choose({regular,holiday},1,false)[1]==holiday)
assert(not Cycle.matchesPriority({HolidayOnly=true},"curse_city"))
assert(Cycle.matchesPriority({HolidayOnly=true},"christmas"))
local groups={{centroid=2,members={1,2}},{centroid=10,members={1,2,3}},{centroid=5,members={1,2,3}}}
local visits=0
local function pick(locked,skip)
    visits=0
    return Session.pickFarmPack(groups,locked,function(_,g)
        visits+=1
        return g.alive or #g.members
    end,function(pos)return pos end,skip)
end
assert(pick()==3)
groups[3].alive=1
assert(pick(3)==3 and visits==1)
assert(pick(3,3)==2)
groups[3].alive=0
assert(pick(3)==2)
groups[2].alive=0
assert(pick()==1)
groups[1].alive=0
assert(pick()==nil)
local session=Session.new(0)
local items={gems=0}
session:trackFarmCurrencies(items,0)
local first=session.farmBalances
for i=1,86400 do
    items.gems=i
    session:trackFarmCurrencies(items,i)
    assert(session.farmBalances==first)
end
assert(session.farmRewards["item/gems"]==86400 and session.farmSeconds==86400)
print("Holiday-only selection and retries, group lock and 86400 farm samples passed")
