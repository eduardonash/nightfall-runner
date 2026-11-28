getgenv().Config = {
    Enabled = true,                -- Set false to stop the runner.
    TargetRaid = "Auto",            -- Auto, marines, or curse_city. Display names also work.
    RaidTier = "Auto",              -- Auto or an exact unlocked tier number, e.g. 4. Tier 0 is introductory.
    AutoAbilities = true,          -- Activate ready champion abilities.
    CollectRaidChests = true,      -- Open eligible chests during raids.
    UseChestKeys = true,           -- False: open only free chests and preserve your keys.
    PreferredCard = "second_wind", -- Preferred stage card ID; falls back to the first offer.
    Disable3DRendering = true,      -- Restore rendering automatically when the runner stops.
    BlackScreenOverlay = true,     -- Simple text on black, colored icons and a game-view toggle.
    WebhookURL = "",                -- Optional Discord webhook. Keep your configured copy private.
}

loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/v0.3.2/NightfallRaid.luau"))()
