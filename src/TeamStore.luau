local Store = {}

function Store.new(path, files, raid, chest)
    local data = {slots={},raid=raid,chest=chest}
    local function validSlot(i)
        return type(i)=="number" and i%1==0 and i>=1 and i<=5
    end
    local self = {}
    local ok, saved = pcall(files.load,path)
    if not ok or (saved ~= nil and (type(saved)~="table" or type(saved.slots)~="table")) then
        self.error = "Team file unreadable. Check the local file."
    elseif saved then
        for i=1,5 do
            local item = saved.slots["slot"..i]
            if type(item)=="table" and type(item.ids)=="table" and type(item.name)=="string" then
                data.slots["slot"..i]=item
            end
        end
        for _,role in ipairs({"raid","chest"}) do
            if saved[role]==0 or validSlot(saved[role]) then data[role]=saved[role] end
        end
    end
    local function commit(nextData)
        if self.error then return false,self.error end
        local written, result=pcall(files.save,path,nextData)
        if not written or result==false then return false,"Could not save team file" end
        data=nextData
        return true
    end
    function self:get(slot) return data.slots["slot"..slot] end
    function self:role(role) return data[role] end
    function self:save(slot,name,ids)
        if not validSlot(slot) or #ids==0 then return false,"Select champions first" end
        name=name:match("^%s*(.-)%s*$")
        if name=="" then name="Team "..slot end
        if (utf8.len(name) or 25)>24 then return false,"Use up to 24 characters" end
        local nextData=table.clone(data)
        nextData.slots=table.clone(data.slots)
        nextData.slots["slot"..slot]={name=name,ids=table.clone(ids)}
        return commit(nextData)
    end
    function self:assign(role,slot)
        if role~="raid" and role~="chest" then return false,"Invalid role" end
        if slot~=0 and (not validSlot(slot) or not self:get(slot)) then return false,"Save this team first" end
        local nextData=table.clone(data)
        nextData[role]=slot
        return commit(nextData)
    end
    return self
end

return Store
