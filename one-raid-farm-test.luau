-- Save a full game invite with privateServerLinkCode in the overlay before starting.
getgenv().Config = {
    Enabled = true,
    OneRaidFarmTest = true,
    TargetRaid = "Auto",
    RaidTier = "Auto",
    AutoRetry = false,
    FarmWhileCapped = "Current", -- Or choose an unlocked world by name.
    BoostFPS = true,               -- Reduce visual detail and effects in small batches.
    FPSCap = 0,
    AutoAbilities = true,
    AbilitiesOnGuardBreak = false,
    UseChestKeys = true,
    PreferredCard = "Auto",
    BlackScreenOverlay = false,
    WebhookURL = "",
    WebhookRewardEmojis = {},
}

loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
