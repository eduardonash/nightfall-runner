local Store=require("../src/TeamStore")
local Panel=require("../src/TeamPanel")
local Lineup=require("../src/LiveLineup")
local disk={}
local files={
    load=function(path) return disk[path] end,
    save=function(path,value) disk[path]=value end,
}
local store=Store.new("player1",files,0,0)
assert(not store:assign("raid",1))
assert(not store:save(6,"bad",{"a"}))
assert(not store:save(1,"bad",{}))
local controls={}
local function signal()
    return {Connect=function(self,callback) self.fire=callback end}
end
local function instance()
    local changes={}
    local fields={Activated=signal(),AbsoluteSize={X=320,Y=360},Visible=true}
    function fields:GetPropertyChangedSignal(key)
        changes[key]=changes[key] or signal()
        return changes[key]
    end
    return setmetatable({},{
        __index=fields,
        __newindex=function(self,key,value)
            fields[key]=value
            if key=="Name" then controls[value]=self end
            if changes[key] then changes[key].fire() end
        end,
    })
end
local function tuple(...) return {...} end
local env=setmetatable({
    Instance={new=instance},UDim2={new=tuple,fromOffset=tuple},UDim={new=tuple},
    Vector2={new=tuple},Color3={fromRGB=tuple},
    Enum={Font={},ZIndexBehavior={},TextTruncate={},TextXAlignment={}},
},{__index=getfenv()})
setfenv(Panel.new,env)
local editing,equipped=false,{"a","b","d","e","f"}
local catalog={a=true,b=true,c=true,d=true,e=true,f=true}
local function validate(ids)
    return Lineup.validate(ids,catalog,5,{teamBlock=function()return false end})
end
local launcher=instance()
launcher.Name="OpenTeams"
local starts=0
local _,show=Panel.new({},store,{
    paused=true,start=function() starts+=1 end,
    teamsButton=launcher,
    capacity=function()return 5 end,
    equipped=function()return equipped end,
    equip=function(ids)equipped=ids;return true end,
    same=Lineup.same, validate=validate,
    editing=function(value)editing=value end,
    list=function()
        local list={}
        for id in pairs(catalog) do table.insert(list,{id=id,label=id}) end
        return list
    end,
})
local function click(id) controls[id].Activated.fire() end
assert(controls.OpenTeams==launcher and launcher.Visible)
show()
click("Close")
assert(starts==0 and launcher.Visible)
click("OpenTeams")
assert(editing and controls.Teams.Visible and not launcher.Visible)
click("Copy")
for i,id in ipairs(equipped) do
    local row=controls["Champion"..i]
    assert(row.Visible and row.Text:find("✓ "..i.."    "..id,1,true))
end
click("Champion5")
assert(controls.Title.Text:find("4/5",1,true))
click("Champion5")
assert(controls.Title.Text:find("5/5",1,true))
controls.TeamName.Text="Raid group"
click("Save")
click("Raid")
click("Slot5")
controls.TeamName.Text="Draft"
click("Slot3")
assert(controls.TeamName.Text=="Draft")
click("Slot3")
assert(controls.TeamName.Text=="Team 3")
click("Slot5")
click("Next")
assert(controls.Champion1.Text:find("f",1,true))
click("Champion1")
controls.Search.Text="c"
click("Champion1")
click("Save")
click("Chest")
click("Equip")
assert(Lineup.same(equipped,{"f","c"}))
click("Close")
assert(not editing and not controls.Teams.Visible and launcher.Visible)
assert(starts==0)
click("OpenTeams")
click("StartRaids")
assert(starts==1 and not editing and not controls.StartRaids.Visible)
click("OpenTeams")
click("Close")
assert(starts==1)
local restored=Store.new("player1",files,0,0)
assert(restored:role("raid")==1 and restored:role("chest")==5)
assert(restored:get(1).name=="Raid group" and Lineup.same(restored:get(1).ids,{"a","b","d","e","f"}))
assert(not Store.new("player2",files,0,0):get(1))
assert(restored:assign("chest",0))
files.save=function()error("write failed")end
assert(not restored:save(1,"New",{"e"}))
assert(restored:get(1).name=="Raid group")
assert(not restored:assign("raid",5) and restored:role("raid")==1)
print("Runner team panel, editing, assignments, persistence, isolation and failed writes passed")
