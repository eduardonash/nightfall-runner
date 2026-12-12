getgenv().Config = {
    Enabled = true,                -- Set false to stop the runner.
    RaidTeamSlot = 0,              -- Initial Runner slot 1–5. Teams panel saves future choices.
    ChestTeamSlot = 0,             -- Initial temporary slot. 0 keeps the current team.
    PreferHoliday = true,          -- One Holiday run per offer. Return to the world after each raid.
    TargetRaid = "Auto",            -- Auto, marines, or curse_city. Display names also work.
    RaidTier = "Auto",              -- Auto or an exact unlocked tier, e.g. 6 or "6". 0 is introductory.
    AutoRetry = true,              -- Native retries when PreferHoliday is false.
    FarmWhileCapped = "Off",       -- Off, Current, or an unlocked world name such as Curse City.
    BoostFPS = true,               -- Reduce visual effects, shadows and mesh detail. Preserve geometry.
    FPSCap = 30,                   -- Optional frame limit. 0 leaves the current limit unchanged.
    MobileSafeMode = true,         -- Touch clients: skip rendering/FPS hooks and mesh edits.
    AutoAbilities = true,          -- Activate ready champion abilities.
    AbilitiesOnGuardBreak = false, -- True: only cast against an engaged enemy with broken guard.
    CollectRaidChests = true,      -- Open eligible chests during raids.
    UseChestKeys = true,           -- False: open only free chests and preserve your keys.
    PreferredCard = "Auto", -- Automatic ranking; a card ID only breaks equal-score ties.
    Disable3DRendering = true,      -- Mobile safe mode leaves rendering unchanged.
    BlackScreenOverlay = true,     -- Simple text on black, colored icons and a game-view toggle.
    WebhookURL = "",                -- Optional Discord webhook. Keep your configured copy private.
    WebhookRewardEmojis = {},      -- Optional server emoji codes keyed by gold, gems, raid_medal, or other item IDs.
}

getgenv().Config.RaidTier = tonumber(getgenv().Config.RaidTier) or getgenv().Config.RaidTier
loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
