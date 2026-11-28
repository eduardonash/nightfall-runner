local Performance={}

function Performance.new(config,services,api,saved)
    local self={stopped=false,changes=setmetatable({},{__mode="k"}),connections={}}
    local function change(object,property,value)
        local ok,original=pcall(function()return object[property]end)
        if not ok or original==value then return end
        local properties=self.changes[object]
        if properties and properties[property] then return end
        if pcall(function()object[property]=value end) then
            properties=properties or {};self.changes[object]=properties
            properties[property]={original=original,applied=value}
        end
    end
    function self:apply(object)
        if self.stopped or not config.BoostFPS then return end
        if object:IsA("BasePart") then change(object,"CastShadow",false) end
        if object:IsA("MeshPart") then change(object,"RenderFidelity",api.meshPerformance) end
        if object:IsA("ParticleEmitter") then
            change(object,"Enabled",false)
            change(object,"Transparency",api.hiddenParticles)
            pcall(function()object:Clear()end)
        elseif object:IsA("Trail") or object:IsA("Beam") or object:IsA("Smoke") or object:IsA("Fire") or object:IsA("Sparkles") or object:IsA("PostEffect") then
            change(object,"Enabled",false)
        elseif object:IsA("Light") then change(object,"Shadows",false) end
    end
    if config.BoostFPS then
        change(services.lighting,"GlobalShadows",false)
        for _,root in ipairs({services.world,services.lighting})do
            table.insert(self.connections,root.DescendantAdded:Connect(function(object)
                api.defer(function()self:apply(object)end)
            end))
            for _,object in ipairs(root:QueryDescendants("BasePart, ParticleEmitter, Trail, Beam, Smoke, Fire, Sparkles, Light, PostEffect"))do self:apply(object)end
        end
    end
    if saved and type(saved.originalFPS)=="number" then self.originalFPS=saved.originalFPS end
    if self.originalFPS==nil and type(api.getFPS)=="function" then
        local ok,value=pcall(api.getFPS)
        if ok and type(value)=="number" and value>=0 and value<math.huge then self.originalFPS=value end
    end
    if config.FPSCap>0 then
        if type(api.setFPS)=="function" and pcall(api.setFPS,config.FPSCap) then
            self.appliedFPS=config.FPSCap
        else self.warning="Executor FPS cap unavailable" end
    end
    function self:checkpoint()return {originalFPS=self.originalFPS}end
    function self:destroy()
        if self.stopped then return end
        self.stopped=true
        for _,connection in ipairs(self.connections)do connection:Disconnect()end
        for object,properties in pairs(self.changes)do
            for property,values in pairs(properties)do
                pcall(function()
                    if property=="Transparency" or object[property]==values.applied then object[property]=values.original end
                end)
            end
        end
        if self.appliedFPS and type(api.setFPS)=="function" then
            local ok,current=false,nil
            if type(api.getFPS)=="function" then ok,current=pcall(api.getFPS)end
            if not ok or current==self.appliedFPS then pcall(api.setFPS,self.originalFPS or 0)end
        end
    end
    return self
end

return Performance
