local Overlay = {}

local colors = {
    white = Color3.fromRGB(235, 240, 249), muted = Color3.fromRGB(159, 172, 191),
    orange = Color3.fromRGB(255, 180, 102), cyan = Color3.fromRGB(118, 217, 242),
    green = Color3.fromRGB(125, 225, 182), purple = Color3.fromRGB(193, 170, 245),
    gold = Color3.fromRGB(250, 212, 116), red = Color3.fromRGB(255, 141, 148),
}

local function amount(value)
    return string.format("%.0f", value):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local farmOrder={["item/gold"]=1,["item/gems"]=2,["item/raid_medal"]=3}
local medals, candy = "item/raid_medal", "item/candy_cane"
function Overlay.rewardLayout(baseId, farming, rewards)
    if farming then return farmOrder end
    local third = baseId=="christmas" and candy or medals
    local order = { ["item/gold"]=1, ["item/gems"]=2, [third]=3 }
    if not farming then
        local extra = {}
        for key in pairs(rewards) do
            if not order[key] then table.insert(extra,key) end
        end
        table.sort(extra)
        for index,key in ipairs(extra) do order[key]=index+3 end
    end
    return order
end

function Overlay.refillText(info)
    if not info then return "--","--:--:--" end
    local wins=string.format("%s/%s",tostring(info.left or "--"),tostring(info.cap))
    local t=info.seconds
    if not t then return wins,"--:--:--" end
    return wins,string.format("%02d:%02d:%02d",t//3600,t//60%60,t%60)
end

function Overlay.new(player, toggle, _config, resolveReward, ratesFor)
    local destroyed=false
    local function set(object,property,value)
        if object[property]~=value then object[property]=value end
    end
    local gui = Instance.new("ScreenGui")
    gui.Name = "NightfallRaidOverlay"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 1000000
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    local function frame(parent, name, x, y, width, height)
        local object = Instance.new("Frame")
        object.Name = name
        object.Position = UDim2.fromOffset(x, y)
        object.Size = UDim2.fromOffset(width, height)
        object.BackgroundTransparency = 1
        object.BorderSizePixel = 0
        object.Parent = parent
        return object
    end
    local function label(parent, name, text, x, y, width, height, size, color)
        local object = Instance.new("TextLabel")
        object.Name = name
        object.Position = UDim2.fromOffset(x, y)
        object.Size = UDim2.fromOffset(width, height)
        object.BackgroundTransparency = 1
        object.Font = Enum.Font.GothamMedium
        object.TextSize = size
        object.TextColor3 = color or colors.white
        object.TextXAlignment = Enum.TextXAlignment.Center
        object.TextWrapped = true
        object.Text = text
        object.Parent = parent
        return object
    end

    local background = frame(gui, "BlackScreen", 0, 0, 0, 0)
    background.Size = UDim2.fromScale(1, 1)
    background.BackgroundTransparency = 0
    background.BackgroundColor3 = Color3.new(0, 0, 0)
    local body = frame(background, "Summary", 0, 0, 680, 520)
    body.AnchorPoint = Vector2.new(0.5, 0.5)
    body.Position = UDim2.fromScale(0.5, 0.5)
    local scale = Instance.new("UIScale")
    scale.Parent = body
    local function card(parent,name,x,y,w,h)
        local box=frame(parent,name,x,y,w,h)
        box.BackgroundTransparency=0
        box.BackgroundColor3=Color3.fromRGB(18,21,28)
        local corner=Instance.new("UICorner")
        corner.CornerRadius=UDim.new(0,9)
        corner.Parent=box
        return box
    end
    local refill=card(background,"Refills",0,0,240,90)
    refill.Position=UDim2.fromOffset(20,54)
    local refillScale=Instance.new("UIScale")
    refillScale.Parent=refill
    label(refill,"Activity","RAID",10,6,62,18,11,colors.muted)
    label(refill,"Entries","WINS LEFT",74,6,66,18,11,colors.muted)
    label(refill,"Countdown","REFILL IN",144,6,86,18,11,colors.muted)
    local function refillRow(name,y,color)
        label(refill,name,name,10,y,62,24,14,color)
        local wins=label(refill,name.."Wins","--",74,y,66,24,15,colors.white)
        local timer=label(refill,name.."Timer","--:--:--",144,y,86,24,16,color)
        timer.Font=Enum.Font.Code
        return function(info)
            local count,time=Overlay.refillText(info)
            set(wins,"Text",count)
            set(timer,"Text",time)
        end
    end
    local regular=refillRow("Regular",28,colors.cyan)
    local holiday=refillRow("Holiday",56,colors.gold)
    local function resize()
        local camera = workspace.CurrentCamera
        if camera then
            local viewport = camera.ViewportSize
            local stacked=viewport.X<540
            refill.Position=UDim2.fromOffset(20,stacked and 142 or 54)
            refillScale.Scale=math.clamp((viewport.X-40)/240,0.65,1)
            local top=stacked and 240 or 0
            local width=stacked and viewport.X or viewport.X-280
            local fit=math.min(1.1,(width-16)/680)
            local center=math.min(viewport.X/2,width-340*fit-8)
            if not stacked and center-340*fit<268 and viewport.Y/2-265*fit<152 then
                top=152
            end
            scale.Scale=math.max(0.1,math.min(fit,(viewport.Y-top-24)/530))
            center=math.min(viewport.X/2,width-340*scale.Scale-8)
            body.Position=UDim2.fromOffset(center,(viewport.Y+top)/2)
        end
    end
    resize()
    local camera = workspace.CurrentCamera
    local resizeConnection = camera and camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)

    label(body, "Title", "Nightfall · Raid Runner", 0, 0, 680, 38, 28, colors.orange)
    local raid = label(body, "Raid", "Choosing raid", 0, 48, 680, 30, 23, colors.white)
    local status = label(body, "Status", "Initializing", 0, 98, 680, 48, 24, colors.green)
    local progress = label(body, "Progress", "", 0, 158, 680, 28, 20, colors.purple)
    local function metric(name,title,x,color)
        local tile=card(body,name,x,198,166,60)
        label(tile,"Title",title,0,5,166,18,13,colors.muted)
        return label(tile,"Value","--",0,23,166,31,22,color)
    end
    local completed=metric("Completed","RAIDS CLEARED",83,colors.green)
    local pace=metric("Pace","CLEARS / HOUR",257,colors.cyan)
    local runTime=metric("RunTime","CURRENT RUN",431,colors.white)
    local rewardHeading = label(body, "RewardHeading", "Raid rewards · approximate gains/hour", 0, 266, 680, 26, 18, colors.muted)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "RewardRows"
    scroll.Position = UDim2.fromOffset(160, 300)
    scroll.Size = UDim2.fromOffset(360, 132)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 2
    scroll.ScrollBarImageColor3 = colors.muted
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.CanvasSize = UDim2.new()
    scroll.Parent = body
    local list = Instance.new("UIListLayout")
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Padding = UDim.new(0, 6)
    list.Parent = scroll
    local rewardRows,displayRates = {},{}
    local lastHoliday
    local rewardColors = { ["item/gold"]=colors.gold, ["item/gems"]=colors.cyan, ["item/raid_medal"]=colors.purple }
    local function addReward(key, order)
        local color = rewardColors[key] or colors.green
        local row = frame(scroll, key:gsub("/", "_"), 0, 0, 352, 40)
        row.LayoutOrder = order
        local name, icon = resolveReward(key)
        if type(icon) == "string" and icon ~= "" then
            local picture = Instance.new("ImageLabel")
            picture.Name = "Icon"
            picture.Position = UDim2.fromOffset(4, 5)
            picture.Size = UDim2.fromOffset(30, 30)
            picture.BackgroundTransparency = 1
            picture.Image = icon
            picture.ScaleType = Enum.ScaleType.Fit
            picture.Parent = row
        else
            label(row, "Icon", "◆", 4, 5, 30, 30, 22, color)
        end
        local caption = label(row, "Name", name, 48, 0, 164, 40, 22, color)
        caption.TextXAlignment = Enum.TextXAlignment.Left
        caption.TextWrapped = false
        caption.TextTruncate = Enum.TextTruncate.AtEnd
        local value = label(row, "Value", "0", 216, 0, 132, 23, 23, colors.white)
        value.TextXAlignment = Enum.TextXAlignment.Right
        value.TextWrapped = false
        value.TextScaled = true
        local constraint = Instance.new("UITextSizeConstraint")
        constraint.MinTextSize = 16
        constraint.MaxTextSize = 23
        constraint.Parent = value
        local rate = label(row, "PerHour", "~ 0/h", 202, 23, 146, 17, 15, colors.muted)
        rate.TextXAlignment = Enum.TextXAlignment.Right
        rate.TextWrapped = false
        rate.TextScaled = true
        local rateConstraint = Instance.new("UITextSizeConstraint")
        rateConstraint.MinTextSize = 11
        rateConstraint.MaxTextSize = 15
        rateConstraint.Parent = rate
        rewardRows[key] = { value=value, rate=rate, row=row }
    end


    local timeRow = frame(body, "SessionTime", 218, 464, 244, 30)
    local clock = frame(timeRow, "ClockIcon", 2, 7, 16, 16)
    local circle = Instance.new("UICorner")
    circle.CornerRadius = UDim.new(1, 0)
    circle.Parent = clock
    local outline = Instance.new("UIStroke")
    outline.Color = colors.muted
    outline.Parent = clock
    local function hand(name, x, y, width, height)
        local object = frame(clock, name, x, y, width, height)
        object.BackgroundTransparency = 0
        object.BackgroundColor3 = colors.muted
    end
    hand("MinuteHand", 7, 3, 2, 6)
    hand("HourHand", 7, 8, 5, 2)
    local runtime = label(timeRow, "Runtime", "Session 00:00:00", 28, 0, 216, 30, 20, colors.muted)
    runtime.TextXAlignment = Enum.TextXAlignment.Left
    local warning = label(body, "WebhookWarning", "", 0, 504, 680, 26, 16, colors.red)
    warning.Visible = false

    local button = Instance.new("TextButton")
    button.Name = "ToggleGameView"
    button.AnchorPoint = Vector2.new(1, 0)
    button.Position = UDim2.new(1, -20, 0, 54)
    button.Size = UDim2.fromOffset(240, 40)
    button.BackgroundColor3 = Color3.fromRGB(28, 31, 38)
    button.TextColor3 = colors.white
    button.Font = Enum.Font.GothamMedium
    button.TextSize = 15
    button.Text = "Show game · enable 3D"
    button.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = button
    local connection = button.Activated:Connect(toggle)
    local teamsButton = Instance.new("TextButton")
    teamsButton.Name = "OpenTeams"
    teamsButton.Text = "Teams"
    teamsButton.AnchorPoint = Vector2.new(1, 0)
    teamsButton.Position = UDim2.new(1, -20, 0, 102)
    teamsButton.Size = UDim2.fromOffset(240, 32)
    teamsButton.BackgroundColor3 = button.BackgroundColor3
    teamsButton.TextColor3 = colors.white
    teamsButton.Font = button.Font
    teamsButton.TextSize = 14
    teamsButton.Visible = false
    teamsButton.Parent = gui
    gui.Parent = player:WaitForChild("PlayerGui")

    return {
        teamsButton = teamsButton,
        isVisible = function()
            return not destroyed and gui.Parent~=nil and gui.Enabled and background.Visible
        end,
        setView = function(_, blackScreen, gameVisible,renderDisabled,canDisableRendering)
            background.Visible = blackScreen
            button.Text = gameVisible and (canDisableRendering==false and "Hide game" or "Hide game · save GPU") or (renderDisabled and "Show game · enable 3D" or "Show game")
        end,
        update = function(self, state, session, elapsed)
            if not self:isVisible() then return end
            set(raid,"Text",state.raidName or "Choosing raid")
            set(status,"Text","ϟ  " .. state.status)
            local lower = state.status:lower()
            set(status,"TextColor3",lower:match("error") and colors.red or lower:match("waiting") and colors.orange or colors.green)
            regular(state.regularRefill)
            holiday(state.holidayRefill)
            local current=state.progress
            local progressText=state.raidCapDisplay or ""
            if current then
                local parts={}
                if (current.stagesTotal or 0)>0 and (current.stageIndex or 0)>0 then
                    table.insert(parts,string.format("Stage %d/%d",current.stageIndex,current.stagesTotal))
                end
                if current.arena then table.insert(parts,"Arena "..current.arena.."/"..tostring(current.maximum or "?")) end
                if current.enemies then table.insert(parts,"Enemies left "..current.enemies) end
                progressText=table.concat(parts,"   \u{00B7}   ")
            end
            set(progress,"Text",progressText)
            local seconds=os.clock()-session.startedAt
            set(completed,"Text",amount(session.completed))
            set(pace,"Text",seconds>0 and string.format("%.1f",session.completed*3600/seconds) or "--")
            set(runTime,"Text",current and current.runTime or "--:--:--")
            set(runtime,"Text","Session " .. elapsed)
            local farming = state.farmingWhileCapped and session.farmRewards
            local order = Overlay.rewardLayout(state.raidBaseId, farming, session.rewards)
            for key,index in pairs(order) do
                if not rewardRows[key] then addReward(key,index) end
                set(rewardRows[key].row,"LayoutOrder",index)
            end
            local holiday = order[candy]==3
            if lastHoliday ~= holiday then
                scroll.CanvasPosition = Vector2.zero
                lastHoliday = holiday
            end
            set(rewardHeading, "Text", farming and "Mob farming · approximate currency gains/hour" or "Raid rewards · approximate gains/hour")
            local rates = ratesFor(farming or session.rewards, farming and session.farmSeconds or seconds,displayRates)
            for key, widgets in pairs(rewardRows) do
                set(widgets.row, "Visible", order[key] ~= nil)
                if not order[key] then continue end
                set(widgets.value,"Text",amount((farming or session.rewards)[key] or 0))
                set(widgets.rate,"Text","~ " .. amount(rates[key] or 0) .. "/h")
            end
            local webhook = state.webhookStatus:lower()
            local problem = webhook:match("failed") or webhook:match("invalid") or webhook:match("unavailable") or webhook:match("unconfirmed") or webhook:match("full") or webhook:match("retry")
            local message = state.idleWarning or (problem and state.webhookStatus) or state.performanceNote
            set(warning,"Visible",message ~= nil)
            set(warning,"Text",message or "")
        end,
        destroy = function()
            if destroyed then return end
            destroyed=true
            connection:Disconnect()
            if resizeConnection then resizeConnection:Disconnect() end
            gui:Destroy()
        end,
    }
end

return Overlay
