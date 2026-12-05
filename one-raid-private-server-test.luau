-- Run separately from loader.luau. Save a Roblox invite in the overlay before entering the raid.
getgenv().Config = {
    Enabled = true,
    OneRaidPrivateServerTest = true,
    TargetRaid = "Auto",
    RaidTier = "Auto",
    AutoRetry = false,
    FarmWhileCapped = "Off",
    Disable3DRendering = false,
    BlackScreenOverlay = false,
}

loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
