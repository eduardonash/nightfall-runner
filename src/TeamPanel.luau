local Panel={}

function Panel.new(parent,store,api)
    local gui=Instance.new("ScreenGui")
    gui.Name="NightfallRunnerTeams"
    gui.DisplayOrder=1000010
    gui.ResetOnSpawn=false
    gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
    local rgb=Color3.fromRGB
    local ink,muted,base,tile,accent=rgb(244,247,252),rgb(172,186,205),rgb(17,22,32),rgb(36,45,61),rgb(108,235,195)
    local function widget(kind,parent,name,text,x,y,w,h)
        local v=Instance.new(kind)
        v.Name=name
        v.Position=UDim2.fromOffset(x,y)
        v.Size=UDim2.fromOffset(w,h)
        v.BorderSizePixel=0
        v.BackgroundColor3=tile
        if kind~="Frame" then
            v.Font=Enum.Font.GothamMedium
            v.TextSize=13
            v.TextColor3=ink
            v.TextTruncate=Enum.TextTruncate.AtEnd
            v.Text=text
        end
        if kind=="TextBox" then
            v.ClearTextOnFocus=false
            v.PlaceholderColor3=muted
        end
        if kind=="TextLabel" then
            v.BackgroundTransparency=1
        else
            local corner=Instance.new("UICorner")
            corner.CornerRadius=UDim.new(0,8)
            corner.Parent=v
        end
        v.Parent=parent
        return v
    end
    local function highlight(button,on)
        button.BackgroundColor3=on and accent or tile
        button.TextColor3=on and base or ink
    end
    local open=api.teamsButton
    local height=api.paused and 460 or 420
    local panel=widget("Frame",gui,"Teams","",0,0,326,height)
    panel.Visible=false
    panel.BackgroundColor3=base
    panel.AnchorPoint=Vector2.new(1,0.5)
    panel.Position=UDim2.new(1,-12,0.5,0)
    local scale=Instance.new("UIScale")
    scale.Parent=panel
    local function fit()
        local size=gui.AbsoluteSize
        if size.X>0 and size.Y>0 then scale.Scale=math.min(1,(size.X-24)/326,(size.Y-16)/height) end
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    local function button(name,text,x,y,w)
        return widget("TextButton",panel,name,text,x,y,w,32)
    end
    local title=widget("TextLabel",panel,"Title","Runner teams",12,9,250,30)
    title.TextXAlignment=Enum.TextXAlignment.Left
    title.TextSize=17
    local close=button("Close","×",280,8,34)
    close.TextSize=21
    local tabs,rows={},{}
    for i=1,5 do tabs[i]=button("Slot"..i,""..i,12+(i-1)*61,47,57) end
    local name=widget("TextBox",panel,"TeamName","",12,86,178,32)
    name.PlaceholderText="Team name"
    local copy=button("Copy","Use equipped",196,86,118)
    local search=widget("TextBox",panel,"Search","",12,125,180,32)
    search.PlaceholderText="Search champions"
    local prev=button("Previous","‹",198,125,32)
    local pageLabel=widget("TextLabel",panel,"Page","",230,125,52,32)
    local nextPage=button("Next","›",282,125,32)
    local pageSize=5
    for i=1,pageSize do
        rows[i]=widget("TextButton",panel,"Champion"..i,"",12,164+(i-1)*29,302,26)
        rows[i].TextXAlignment=Enum.TextXAlignment.Left
    end
    local raid=button("Raid","",12,310,148)
    local chest=button("Chest","",166,310,148)
    local save=button("Save","Save team",12,349,148)
    local equip=button("Equip","Equip",166,349,148)
    highlight(save,true)
    local hint=widget("TextLabel",panel,"Status","",12,385,302,28)
    hint.TextColor3=muted
    local slot,page,ids,list,filtered=1,1,{},{},{}
    local busy=false
    local function refresh(message)
        for i,b in ipairs(tabs) do
            b.Text=tostring(i)..(store:get(i) and " •" or "")
            highlight(b,i==slot)
        end
        for role,b in pairs({raid=raid,chest=chest}) do
            local assigned=store:role(role)
            b.Text=(role=="raid" and "Raid" or "Chest").." · "..(assigned==0 and "Off" or "Slot "..assigned)
            highlight(b,assigned==slot)
        end
        local pages=math.max(1,math.ceil(#filtered/pageSize))
        page=math.clamp(page,1,pages)
        pageLabel.Text=page.."/"..pages
        title.Text="Runner teams   ·   "..#ids.."/"..api.capacity()
        for i,b in ipairs(rows) do
            local entry=filtered[(page-1)*pageSize+i]
            b.Visible=entry~=nil
            if entry then
                local index=table.find(ids,entry.id)
                highlight(b,index~=nil)
                b.Text="   "..(index and "✓ "..index or "+").."    "..entry.label
            end
        end
        hint.Text=message or store.error or (#filtered==0 and "No champions found" or "Save, then tap Raid or Chest to assign")
    end
    local function filter()
        filtered={}
        local query=search.Text:lower()
        for _,entry in ipairs(list) do
            if entry.label:lower():find(query,1,true) then table.insert(filtered,entry) end
        end
        page=1
        refresh()
    end
    local function showRoster()
        list=api.list()
        local owned={}
        for _,entry in ipairs(list) do owned[entry.id]=true end
        for _,id in ipairs(ids) do
            if not owned[id] then table.insert(list,{id=id,label="Missing champion · tap to remove"}) end
        end
        table.sort(list,function(a,b)
            local x,y=table.find(ids,a.id) or math.huge,table.find(ids,b.id) or math.huge
            if x~=y then return x<y end
            if a.label~=b.label then return a.label<b.label end
            return tostring(a.id)<tostring(b.id)
        end)
        search.Text=""
        filter()
    end
    local function selectSlot(i)
        slot=i
        local saved=store:get(i)
        name.Text=saved and saved.name or "Team "..i
        ids=saved and table.clone(saved.ids) or {}
        showRoster()
    end
    search:GetPropertyChangedSignal("Text"):Connect(filter)
    prev.Activated:Connect(function() page-=1; refresh() end)
    nextPage.Activated:Connect(function() page+=1; refresh() end)
    local discardTarget, discardUntil
    local function mayLeave(destination)
        if busy then return false end
        local item=store:get(slot)
        local changed=name.Text~=(item and item.name or "Team "..slot) or not api.same(ids,item and item.ids or {})
        if changed and (discardTarget~=destination or os.clock()>discardUntil) then
            discardTarget,discardUntil=destination,os.clock()+3
            refresh("Tap again to discard unsaved edits")
            return false
        end
        discardTarget=nil
        return true
    end
    for i,b in ipairs(tabs) do
        b.Activated:Connect(function() if i~=slot and mayLeave(i) then selectSlot(i) end end)
    end
    for i,b in ipairs(rows) do
        b.Activated:Connect(function()
            local entry=filtered[(page-1)*pageSize+i]
            if busy or not entry then return end
            local index=table.find(ids,entry.id)
            if index then table.remove(ids,index)
            elseif #ids<api.capacity() then table.insert(ids,entry.id)
            else refresh("Team full · remove a champion first"); return end
            refresh("Unsaved · tap Save team")
        end)
    end
    copy.Activated:Connect(function()
        if busy then return end
        ids=table.clone(api.equipped() or {})
        showRoster()
        refresh("Equipped lineup copied · tap Save team")
    end)
    save.Activated:Connect(function()
        if busy then return end
        local valid,reason=api.validate(ids)
        if not valid then refresh(reason);return end
        local ok,message=store:save(slot,name.Text,valid)
        if ok then discardTarget=nil; selectSlot(slot) end
        refresh(ok and "Saved team "..slot or message)
    end)
    for role,b in pairs({raid=raid,chest=chest}) do
        b.Activated:Connect(function()
            if busy then return end
            local value=store:role(role)==slot and 0 or slot
            local saved=store:get(slot)
            if value~=0 and (not saved or not api.same(saved.ids,ids)) then refresh("Save this lineup before assigning");return end
            local ok,reason=store:assign(role,value)
            refresh(ok and (value==0 and "Assignment cleared" or "Assigned slot "..slot.." to "..role) or reason)
        end)
    end
    equip.Activated:Connect(function()
        if busy then return end
        busy=true
        refresh("Equipping…")
        local ok,success,reason=pcall(api.equip,table.clone(ids))
        busy=false
        if gui.Parent then refresh(ok and (success and "Team equipped" or reason) or "Unable to equip team") end
    end)
    local function show()
        selectSlot(slot)
        panel.Visible=true
        open.Visible=false
        api.editing(true)
    end
    open.Activated:Connect(show)
    local function hide()
        panel.Visible=false
        open.Visible=true
        api.editing(false)
    end
    close.Activated:Connect(function()
        if mayLeave("close") then hide() end
    end)
    if api.paused then
        local start=button("StartRaids","Start raids",12,416,302)
        highlight(start,true)
        start.Activated:Connect(function()
            if busy or not start.Visible or not mayLeave("start") then return end
            start.Visible=false
            hide()
            height=420
            panel.Size=UDim2.fromOffset(326,height)
            fit()
            api.start()
        end)
    end
    gui.Parent=parent
    fit()
    open.Visible=true
    return gui,show
end

return Panel
