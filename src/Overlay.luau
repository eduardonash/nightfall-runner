local Overlay = {}

function Overlay.new(player)
    local gui = Instance.new("ScreenGui")
    gui.Name = "NightfallRaidOverlay"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 1000000
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local background = Instance.new("Frame")
    background.Size = UDim2.fromScale(1, 1)
    background.BackgroundColor3 = Color3.new(0, 0, 0)
    background.BorderSizePixel = 0
    background.Parent = gui
    local body = Instance.new("Frame")
    body.AnchorPoint = Vector2.new(0.5, 0.5)
    body.Position = UDim2.fromScale(0.5, 0.5)
    body.Size = UDim2.new(0.85, 0, 0, 320)
    body.BackgroundTransparency = 1
    body.Parent = background
    local function label(text, y, height, size)
        local item = Instance.new("TextLabel")
        item.Size = UDim2.new(1, 0, 0, height)
        item.Position = UDim2.fromOffset(0, y)
        item.BackgroundTransparency = 1
        item.TextColor3 = Color3.fromRGB(225, 229, 237)
        item.Font = Enum.Font.GothamMedium
        item.TextSize = size
        item.TextWrapped = true
        item.Text = text
        item.Parent = body
        return item
    end
    label("Nightfall · Raid Runner", 0, 32, 22)
    local status = label("Initializing", 44, 52, 16)
    local counts = label("Raids completed 0", 108, 28, 18)
    local rewards = label("Rewards gained\nNone yet", 148, 120, 15)
    local runtime = label("Session 00:00:00", 282, 26, 14)
    gui.Parent = player:WaitForChild("PlayerGui")
    return {
        update = function(_, state, session, rewardText, elapsed)
            status.Text = state.status .. (state.webhookStatus ~= "" and "\n" .. state.webhookStatus or "")
            counts.Text = "Raids completed " .. session.completed
            rewards.Text = "Rewards gained\n" .. rewardText
            runtime.Text = "Session " .. elapsed
        end,
        destroy = function() gui:Destroy() end,
    }
end

return Overlay
