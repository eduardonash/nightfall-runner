-- Save a full game invite with privateServerLinkCode in the overlay before starting.
getgenv().Config = {
    Enabled = true,
    OneRaidFarmTest = true,
    TargetRaid = "Auto",
    RaidTier = "Auto",
    AutoRetry = false,
    FarmWhileCapped = "Current", -- Or choose an unlocked world by name.
    BoostFPS = true,
    FPSCap = 30,
    MobileSafeMode = true,
    AutoAbilities = true,
    AbilitiesOnGuardBreak = false,
    CollectRaidChests = true,
    UseChestKeys = true,
    PreferredCard = "Auto",
    Disable3DRendering = false,
    BlackScreenOverlay = false,
    WebhookURL = "",
    WebhookRewardEmojis = {},
}

loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
