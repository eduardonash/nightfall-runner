local Overlay = {}

function Overlay.new(player, toggle)
    local gui = Instance.new("ScreenGui")
    gui.Name = "NightfallRaidOverlay"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 1000000
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local background = Instance.new("Frame")
    background.Name = "BlackScreen"
    background.Size = UDim2.fromScale(1, 1)
    background.BackgroundColor3 = Color3.new(0, 0, 0)
    background.BorderSizePixel = 0
    background.Parent = gui
    local body = Instance.new("Frame")
    body.AnchorPoint = Vector2.new(0.5, 0.5)
    body.Position = UDim2.fromScale(0.5, 0.5)
    body.Size = UDim2.new(0.88, 0, 0.84, 0)
    body.BackgroundTransparency = 1
    body.Parent = background
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 10)
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Parent = body
    local function label(name, text, height, size)
        local item = Instance.new("TextLabel")
        item.Name = name
        item.Size = UDim2.new(1, 0, 0, height)
        item.LayoutOrder = #body:GetChildren()
        item.BackgroundTransparency = 1
        item.TextColor3 = Color3.fromRGB(225, 229, 237)
        item.Font = Enum.Font.GothamMedium
        item.TextSize = size
        item.TextWrapped = true
        item.Text = text
        item.Parent = body
        return item
    end
    label("Title", "Nightfall · Raid Runner", 28, 22)
    local raid = label("Raid", "Waiting for raid", 24, 17)
    local status = label("Status", "Initializing", 42, 16)
    local detail = label("Progress", "Loading player data", 40, 14)
    local recent = label("RecentAction", "", 36, 13)
    local counts = label("Completed", "Raids completed 0", 24, 18)
    local rewards = label("Rewards", "Raid rewards gained this session\nNone yet", 100, 15)
    local runtime = label("Runtime", "Session 00:00:00", 22, 14)
    local button = Instance.new("TextButton")
    button.Name = "ToggleGameView"
    button.AnchorPoint = Vector2.new(1, 0)
    button.Position = UDim2.new(1, -18, 0, 54)
    button.Size = UDim2.fromOffset(220, 38)
    button.BackgroundColor3 = Color3.fromRGB(28, 31, 38)
    button.TextColor3 = Color3.fromRGB(245, 245, 245)
    button.Font = Enum.Font.GothamMedium
    button.TextSize = 13
    button.Text = "Show game · enable 3D"
    button.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = button
    local border = Instance.new("UIStroke")
    border.Color = Color3.fromRGB(80, 86, 99)
    border.Parent = button
    local connection = button.Activated:Connect(toggle)
    gui.Parent = player:WaitForChild("PlayerGui")
    return {
        setView = function(_, blackScreen, gameVisible)
            background.Visible = blackScreen
            button.Text = gameVisible and "Hide game · save GPU" or "Show game · enable 3D"
        end,
        update = function(_, state, session, rewardText, elapsed)
            raid.Text = state.raidName or "Choosing an eligible raid"
            status.Text = state.status
            detail.Text = state.detail or ""
            local age = state.lastActionAt and math.floor(os.clock() - state.lastActionAt) or 0
            recent.Text = (state.lastAction and string.format("Last: %s · %ds ago", state.lastAction, age) or "")
                .. (state.webhookStatus ~= "" and "\n" .. state.webhookStatus or "")
            counts.Text = "Raids completed " .. session.completed
            rewards.Text = "Raid rewards gained this session\n" .. rewardText
            runtime.Text = "Session " .. elapsed
        end,
        destroy = function() connection:Disconnect(); gui:Destroy() end,
    }
end

return Overlay
