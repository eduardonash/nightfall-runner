-- Save a full Roblox invite with privateServerLinkCode in the overlay before starting the test.
getgenv().Config = {
    Enabled = true,
    OneRaidPrivateServerTest = true,
    TargetRaid = "Auto",
    RaidTier = "Auto",
    AutoRetry = false,
    FarmWhileCapped = "Off",
    BlackScreenOverlay = false,
}

loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
