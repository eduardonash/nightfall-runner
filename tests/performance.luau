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
local function object(class,properties)
    local self=properties or {}
    function self:IsA(name)return class==name or class=="MeshPart" and name=="BasePart" end
    function self:Clear()self.cleared=true end
    function self:Destroy()error("Performance mode must not destroy instances")end
    return self
end
local mesh=object("MeshPart",{CastShadow=true,RenderFidelity="Precise",CanCollide=true,MeshId="asset",Transparency=0})
local particle=object("ParticleEmitter",{Enabled=true,Transparency="original"})
local post=object("PostEffect",{Enabled=true})
local ui=object("TextLabel",{Visible=true})
local world={DescendantAdded=signal()}
function world:QueryDescendants()return {mesh,particle,ui}end
local lighting={GlobalShadows=true,DescendantAdded=signal()}
function lighting:QueryDescendants()return {post}end
local cap=144
local api={getFPS=function()return cap end,setFPS=function(value)cap=value end,meshPerformance="Performance",hiddenParticles="hidden",defer=function(fn)fn()end}
local settings={BoostFPS=true,FPSCap=30}
local mode=Performance.new(settings,{world=world,lighting=lighting},api)
assert(cap==30 and mode:checkpoint().originalFPS==144)
assert(mesh.RenderFidelity=="Performance" and not mesh.CastShadow)
assert(mesh.CanCollide and mesh.MeshId=="asset" and mesh.Transparency==0 and ui.Visible)
assert(not particle.Enabled and particle.Transparency=="hidden" and particle.cleared)
assert(not post.Enabled and not lighting.GlobalShadows)
local beam=object("Beam",{Enabled=true})
world.DescendantAdded:fire(beam)
assert(not beam.Enabled)
mode:destroy()
assert(cap==144 and lighting.GlobalShadows and mesh.CastShadow and mesh.RenderFidelity=="Precise")
assert(particle.Enabled and particle.Transparency=="original" and beam.Enabled and post.Enabled)
local later=object("Beam",{Enabled=true})
world.DescendantAdded:fire(later)
assert(later.Enabled)
local unchanged=Performance.new({BoostFPS=false,FPSCap=0},{world=world,lighting=lighting},api)
assert(cap==144 and lighting.GlobalShadows)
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
print("Reversible visual optimization, preserved geometry, spawn handling and FPS cap checks passed")
