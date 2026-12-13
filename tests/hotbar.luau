local L=require("../src/LiveLineup")
local Batch=require("../src/ChestBatch")
local function bar(ids)
    local children={{Name="HotbarEmptySlot"},{Name="DragPlaceholder"}}
    for i,id in ipairs(ids) do
        table.insert(children,1,{Name=id,Visible=true,LayoutOrder=i*2,
            IsA=function()return true end,FindFirstChild=function()return true end})
    end
    return {GetChildren=function()return children end}
end
local target={"a","b","c","d","e"}
assert(L.hotbarMatches(target,bar(target)))
assert(not L.hotbarMatches(target,bar({"a","b","c","d"})))
assert(not L.hotbarMatches(target,bar({"b","a","c","d","e"})))
local function simulate(delay,manual)
    local t,opened,team=0,0,{"raid"}
    local function current()return team end
    local function equip(ids)team=ids return true end
    local function tiles()if t>=delay then return bar(target) end end
    local function clock()return t end
    local function pause(dt)t+=dt if manual then team={"other"} end end
    local function cancelled()return false end
    local function claim()
        local ok,reason=L.confirm(target,current,tiles,clock,pause,cancelled)
        if not ok then return false,reason end
        opened+=1
        return true
    end
    local ok=L.withTeam(target,true,current,equip,function()
        return Batch.run({id="small"},function()return nil end,claim,false,clock,pause,cancelled)
    end,false)
    assert(team[1]==(manual and "other" or "raid"))
    assert(ok==(opened==1))
    return opened,t
end
local opened,t=simulate(1)
assert(opened==1 and t>=1 and t<1.1)
opened,t=simulate(0)
assert(opened==1 and t==0)
assert(simulate(math.huge)==0)
assert(simulate(1,true)==0)
print("Hotbar order, delay, immediate readiness, timeout, restoration and manual change passed")
