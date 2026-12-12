local Session=require("../src/Session")
local function base(id) return {displayName=id=="christmas" and "Winter Festival" or id} end
local offers={}
for _,id in ipairs({"future","marines","christmas","curse_city","other"}) do
    table.insert(offers,{baseId=id})
end
local function check(labels,expected,wins,capped,target)
    local result=Session.raidOrder(offers,base,target or "Auto",false,wins,capped,labels)
    local ids={}
    for _,pair in ipairs(result) do table.insert(ids,pair.baseId) end
    assert(table.concat(ids,",")==expected,table.concat(ids,","))
end
local list={"Holiday","Curse City","Marines"}
check(list,"christmas,curse_city,marines,future,other",1)
check(list,"curse_city,marines,future,other",0)
check(list,"christmas",1,true)
check(list,"",0,true)
check({"missing","CURSE CITY","holiday","curse_city"},"curse_city,christmas,future,marines,other",2)
check(list,"marines",1,false,"Marines")
check(list,"christmas",1,false,"Holiday")
check({},"future,marines,christmas,curse_city,other",1)
print("Raid priority tests passed")
