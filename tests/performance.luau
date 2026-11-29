local Performance=require("../src/Performance")
local function signal()
    local self={listeners={}}
    function self:Connect(fn)
        local entry={fn=fn,active=true};table.insert(self.listeners,entry)
        return {Disconnect=function()entry.active=false end}
    end
    function self:fire(object)for _,entry in ipairs(self.listeners)do if entry.active then entry.fn(object)end end end
    return self
end
local reads=0
local function object(class,properties)
    local self=properties or {}
    self.ClassName=class
    self.Parent=true
    self.children={}
    function self:IsA(name)return class==name or class=="MeshPart" and name=="BasePart" end
    function self:GetChildren()reads+=1;return table.clone(self.children)end
    function self:Clear()self.cleared=true end
    function self:Destroy()error("Performance mode must not destroy instances")end
    function self:QueryDescendants()error("Startup must not request a full descendant scan")end
    return self
end
local mesh=object("MeshPart",{CastShadow=true,RenderFidelity="Precise",CanCollide=true,MeshId="asset",Transparency=0})
local particle=object("ParticleEmitter",{Enabled=true,Transparency="original"})
local post=object("PostEffect",{Enabled=true})
local ui=object("TextLabel",{Visible=true})
local world=object("Workspace",{DescendantAdded=signal()})
world.children={mesh,particle,ui}
local lighting=object("Lighting",{GlobalShadows=true,DescendantAdded=signal()})
lighting.children={post}
local cap=144
local api={getFPS=function()return cap end,setFPS=function(value)cap=value end,meshPerformance="Performance",hiddenParticles="hidden",clock=function()return 0 end,
    defer=function()error("Spawn work must not create individual deferred tasks")end}
local function drain(mode)
    for _=1,1000 do if mode:step()==0 then return end end
    error("Optimization queue did not drain")
end
local settings={BoostFPS=true,FPSCap=30}
local mode=Performance.new(settings,{world=world,lighting=lighting},api)
assert(reads==0 and mesh.RenderFidelity=="Precise" and particle.Enabled,"Startup work must be incremental")
assert(cap==30 and mode:checkpoint().originalFPS==144)
drain(mode)
assert(mesh.RenderFidelity=="Performance" and not mesh.CastShadow)
assert(mesh.CanCollide and mesh.MeshId=="asset" and mesh.Transparency==0 and ui.Visible)
assert(not particle.Enabled and particle.Transparency=="hidden" and particle.cleared)
assert(not post.Enabled and not lighting.GlobalShadows)
local beam=object("Beam",{Enabled=true})
world.DescendantAdded:fire(beam)
assert(beam.Enabled,"Spawned objects must wait for a bounded step")
mode:step()
assert(not beam.Enabled)
mode:destroy()
assert(cap==144 and lighting.GlobalShadows and mesh.CastShadow and mesh.RenderFidelity=="Precise")
assert(particle.Enabled and particle.Transparency=="original" and beam.Enabled and post.Enabled)
local later=object("Beam",{Enabled=true})
world.DescendantAdded:fire(later)
assert(later.Enabled and mode:step()==0)
local unchanged=Performance.new({BoostFPS=false,FPSCap=0},{world=world,lighting=lighting},api)
assert(cap==144 and lighting.GlobalShadows and unchanged:step()==0)
unchanged:destroy()
local changed=Performance.new(settings,{world=world,lighting=lighting},api)
cap=75
changed:destroy()
assert(cap==75)
local resumed=Performance.new(settings,{world=world,lighting=lighting},api,{originalFPS=144})
resumed:destroy()
assert(cap==144)
local missing=Performance.new({BoostFPS=false,FPSCap=30},{world=world,lighting=lighting},{})
assert(missing.warning=="Executor FPS cap unavailable")
missing:destroy()

particle.cleared=false
local hookCalls,pauses=0,0
local safeAPI=table.clone(api)
safeAPI.safeMode=true
safeAPI.getFPS=function()hookCalls+=1;error("Mobile safe mode must not query native FPS")end
safeAPI.setFPS=function()hookCalls+=1;error("Mobile safe mode must not set native FPS")end
safeAPI.pause=function()pauses+=1 end
local safe=Performance.new(settings,{world=world,lighting=lighting},safeAPI)
local burst={}
for index=1,2000 do
    burst[index]=object("Beam",{Enabled=true})
    world.DescendantAdded:fire(burst[index])
end
assert(safe:pendingCount()==256,"Spawn backlog must stay bounded")
world.DescendantAdded:fire(burst[1])
assert(safe:pendingCount()==256,"Duplicate events must not expand the queue")
assert(safe:step()==16,"Mobile work must stay within the batch limit")
drain(safe)
assert(hookCalls==0 and safe.appliedFPS==nil)
assert(mesh.RenderFidelity=="Precise" and mesh.CastShadow,"Mobile mode must leave mesh fidelity and part properties alone")
assert(not particle.Enabled and particle.Transparency=="original" and not particle.cleared,"Mobile mode must avoid particle clearing and transparency rewrites")
local detached=object("Beam",{Enabled=true})
world.DescendantAdded:fire(detached)
detached.Parent=nil
safe:step()
assert(detached.Enabled,"Detached objects must be skipped")
safe:destroy()
assert(pauses>0 and safe:pendingCount()==0 and hookCalls==0,"Cleanup must batch restoration and release queued work")
assert(particle.Enabled and post.Enabled and lighting.GlobalShadows)

local ticks=0
safeAPI.clock=function()ticks+=0.0006;return ticks end
local timed=Performance.new(settings,{world=world,lighting=lighting},safeAPI)
assert(timed:step()==1,"The time budget must stop a batch before its object limit")
timed:destroy()
print("Incremental optimization, bounded spawn work, mobile hook exclusions, time budgets and restoration checks passed")
