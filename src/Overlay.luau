local Overlay = {}

local colors = {
    white = Color3.fromRGB(239, 244, 255), muted = Color3.fromRGB(153, 169, 193),
    orange = Color3.fromRGB(255, 176, 86), cyan = Color3.fromRGB(102, 215, 244),
    green = Color3.fromRGB(115, 231, 177), purple = Color3.fromRGB(194, 164, 255),
    gold = Color3.fromRGB(255, 213, 102), red = Color3.fromRGB(255, 134, 143),
}

local function amount(value)
    return string.format("%.0f", value):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

function Overlay.new(player, toggle, config, resolveReward)
    local gui = Instance.new("ScreenGui")
    gui.Name = "NightfallRaidOverlay"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 1000000
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    local function frame(parent, name, x, y, width, height, color)
        local object = Instance.new("Frame")
        object.Name = name
        object.Position = UDim2.fromOffset(x, y)
        object.Size = UDim2.fromOffset(width, height)
        object.BackgroundColor3 = color or Color3.fromRGB(24, 33, 47)
        object.BorderSizePixel = 0
        object.Parent = parent
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 12)
        corner.Parent = object
        return object
    end
    local function border(parent, color)
        local stroke = Instance.new("UIStroke")
        stroke.Color = color or Color3.fromRGB(48, 62, 81)
        stroke.Transparency = 0.2
        stroke.Parent = parent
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
        object.TextXAlignment = Enum.TextXAlignment.Left
        object.TextYAlignment = Enum.TextYAlignment.Center
        object.TextWrapped = true
        object.Text = text
        object.Parent = parent
        return object
    end

    local background = frame(gui, "BlackScreen", 0, 0, 0, 0, Color3.new(0, 0, 0))
    background.Size = UDim2.fromScale(1, 1)
    local body = frame(background, "Dashboard", 0, 0, 960, 736, Color3.fromRGB(15, 21, 31))
    body.AnchorPoint = Vector2.new(0.5, 0.5)
    body.Position = UDim2.fromScale(0.5, 0.53)
    border(body)
    local scale = Instance.new("UIScale")
    scale.Parent = body
    local function resize()
        local camera = workspace.CurrentCamera
        if camera then
            local viewport = camera.ViewportSize
            scale.Scale = math.max(0.1, math.min(1.15, (viewport.X - 36) / 960, (viewport.Y - 122) / 736))
        end
    end
    resize()
    local camera = workspace.CurrentCamera
    local resizeConnection = camera and camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)

    label(body, "Brand", "◈  NIGHTFALL", 28, 20, 600, 44, 34, colors.orange)
    local raid = label(body, "Raid", "RAID RUNNER  /  Loading raid", 30, 68, 840, 26, 20, colors.muted)
    local badge = label(body, "LiveBadge", "●  LIVE", 794, 26, 134, 32, 18, colors.green)

    local settings = frame(body, "ConfiguredTarget", 28, 108, 904, 70)
    border(settings)
    local requestedTier = config.RaidTier == "Auto" and "Auto · team level" or tostring(config.RaidTier) .. " · fixed"
    label(settings, "Target", "◎  TARGET  " .. config.TargetRaid, 18, 8, 486, 29, 22, colors.cyan)
    label(settings, "Tier", "◆  TIER  " .. requestedTier, 520, 8, 366, 29, 22, colors.purple)
    local chestMode = not config.CollectRaidChests and "off" or config.UseChestKeys and "free + keys" or "free only"
    label(settings, "Options", string.format("Abilities %s   ·   Chests %s   ·   Card %s", config.AutoAbilities and "on" or "off", chestMode, config.PreferredCard:gsub("_", " ")),
        18, 40, 868, 22, 16, colors.muted)

    local activity = frame(body, "Activity", 28, 194, 904, 118, Color3.fromRGB(20, 36, 45))
    border(activity, Color3.fromRGB(48, 102, 111))
    label(activity, "Heading", "ϟ  CURRENT ACTION", 20, 12, 864, 22, 16, colors.cyan)
    local status = label(activity, "Status", "Initializing", 20, 38, 864, 36, 27, colors.white)
    local recent = label(activity, "RecentAction", "Loading player data", 20, 80, 864, 26, 17, colors.muted)

    local function metric(parent, name, title, icon, x, y, width, color)
        local box = frame(parent, name, x, y, width, 80)
        if icon == "clock" then
            local clock = frame(box, "ClockIcon", 17, 14, 16, 16)
            clock.BackgroundTransparency = 1
            border(clock, color)
            frame(clock, "MinuteHand", 7, 3, 2, 6, color)
            frame(clock, "HourHand", 7, 8, 5, 2, color)
            label(box, "Caption", title, 44, 10, width - 60, 22, 16, color)
        else
            label(box, "Caption", icon .. "  " .. title, 16, 10, width - 32, 22, 16, color)
        end
        return label(box, "Value", "—", 16, 35, width - 32, 34, 27, colors.white)
    end
    local stage = metric(body, "Stage", "STAGE", "◈", 28, 328, 217, colors.orange)
    local arena = metric(body, "Arena", "ARENA", "▦", 257, 328, 217, colors.purple)
    local enemies = metric(body, "Enemies", "ENEMIES", "◎", 486, 328, 217, colors.red)
    local runTime = metric(body, "RunTime", "RUN TIME", "clock", 715, 328, 217, colors.cyan)
    local completed = metric(body, "Completed", "RAIDS COMPLETED", "✓", 28, 424, 440, colors.green)
    local runtime = metric(body, "Runtime", "SESSION RUNTIME", "clock", 480, 424, 452, colors.cyan)

    local rewards = frame(body, "Rewards", 28, 520, 904, 164)
    label(rewards, "Heading", "◆  SESSION REWARDS", 18, 10, 500, 28, 20, colors.gold)
    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "RewardCards"
    scroll.Position = UDim2.fromOffset(16, 48)
    scroll.Size = UDim2.fromOffset(872, 102)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = colors.muted
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.CanvasSize = UDim2.new()
    scroll.Parent = rewards
    local grid = Instance.new("UIGridLayout")
    grid.CellSize = UDim2.fromOffset(280, 92)
    grid.CellPadding = UDim2.fromOffset(10, 10)
    grid.SortOrder = Enum.SortOrder.LayoutOrder
    grid.Parent = scroll
    local rewardCards = {}
    local primary = { ["item/gold"]=1, ["item/gems"]=2, ["item/raid_medal"]=3 }
    local rewardColors = { ["item/gold"]=colors.gold, ["item/gems"]=colors.cyan, ["item/raid_medal"]=colors.purple }
    local function addReward(key, order)
        local color = rewardColors[key] or colors.green
        local box = frame(scroll, key:gsub("/", "_"), 0, 0, 280, 92, Color3.fromRGB(31, 42, 58))
        box.LayoutOrder = order
        local name, icon = resolveReward(key)
        if type(icon) == "string" and icon ~= "" then
            local picture = Instance.new("ImageLabel")
            picture.Name = "Icon"
            picture.Position = UDim2.fromOffset(12, 24)
            picture.Size = UDim2.fromOffset(44, 44)
            picture.BackgroundTransparency = 1
            picture.Image = icon
            picture.ScaleType = Enum.ScaleType.Fit
            picture.Parent = box
        else
            label(box, "Icon", "◆", 14, 24, 40, 44, 30, color)
        end
        label(box, "Name", name, 68, 10, 200, 27, 18, color)
        local value = label(box, "Value", "0", 68, 40, 200, 40, 30, colors.white)
        value.TextTruncate = Enum.TextTruncate.AtEnd
        value.TextWrapped = false
        rewardCards[key] = value
    end
    for key, order in pairs(primary) do addReward(key, order) end
    local footer = label(body, "Footer", "Gains from completed raids only · existing balances excluded", 30, 696, 900, 24, 15, colors.muted)

    local button = Instance.new("TextButton")
    button.Name = "ToggleGameView"
    button.AnchorPoint = Vector2.new(1, 0)
    button.Position = UDim2.new(1, -20, 0, 54)
    button.Size = UDim2.fromOffset(252, 44)
    button.BackgroundColor3 = Color3.fromRGB(28, 39, 54)
    button.TextColor3 = colors.white
    button.Font = Enum.Font.GothamMedium
    button.TextSize = 16
    button.Text = "Show game · enable 3D"
    button.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = button
    border(button)
    local connection = button.Activated:Connect(toggle)
    gui.Parent = player:WaitForChild("PlayerGui")

    return {
        setView = function(_, blackScreen, gameVisible)
            background.Visible = blackScreen
            button.Text = gameVisible and "Hide game · save GPU" or "Show game · enable 3D"
        end,
        update = function(_, state, session, _rewardText, elapsed)
            raid.Text = "RAID RUNNER  /  " .. (state.raidName or "Choosing raid")
            status.Text = state.status
            local lower = state.status:lower()
            local tint = lower:match("error") and colors.red or lower:match("waiting") and colors.orange or colors.green
            badge.TextColor3 = tint
            status.TextColor3 = tint
            local age = state.lastActionAt and math.floor(os.clock() - state.lastActionAt) or 0
            recent.Text = state.lastAction and string.format("Last: %s · %ds ago", state.lastAction, age) or state.detail or "Loading player data"
            local progress = state.progress or {}
            stage.Text = tostring(progress.stage or "Waiting"):gsub("^Raid %- ", "")
            arena.Text = progress.arena and string.format("%s / %s", tostring(progress.arena), tostring(progress.maximum or "?")) or "—"
            enemies.Text = progress.enemies ~= nil and tostring(progress.enemies) or "—"
            runTime.Text = progress.runTime or "00:00:00"
            completed.Text = amount(session.completed)
            runtime.Text = elapsed
            local keys = {}
            for key in pairs(session.rewards) do if not primary[key] then table.insert(keys, key) end end
            table.sort(keys)
            for index, key in ipairs(keys) do
                if not rewardCards[key] then addReward(key, index + 3) end
                rewardCards[key].Parent.LayoutOrder = index + 3
            end
            for key, value in pairs(rewardCards) do value.Text = amount(session.rewards[key] or 0) end
            footer.Text = state.webhookStatus ~= "" and state.webhookStatus or "Gains from completed raids only · existing balances excluded"
        end,
        destroy = function()
            connection:Disconnect()
            if resizeConnection then resizeConnection:Disconnect() end
            gui:Destroy()
        end,
    }
end

return Overlay
