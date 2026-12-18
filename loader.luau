getgenv().Config = {
    Enabled = true,                -- Set false to stop the runner.
    StartPaused = false,           -- True opens Teams and waits for Start raids.
    RaidTeamSlot = 0,              -- Initial Runner slot 1–5. Teams panel saves future choices.
    ChestTeamSlot = 0,             -- Initial temporary slot. 0 keeps the current team.
    HolidayOnly = false,          -- True skips regular raids and uses FarmWhileCapped between Holiday runs.
    TargetRaid = "Auto",           -- Auto or one specific raid name or ID.
    RaidPriority = {"Holiday", "Curse City", "Marines"}, -- Raids: Holiday (christmas), Curse City (curse_city), Marines (marines), Ant Hive (ant_hive), Fire Clan (fire_clan).
    RaidTier = "Auto",              -- Auto or an exact unlocked tier, e.g. 6 or "6". 0 is introductory.
    AutoRetry = true,              -- Retry the highest eligible raid after chests.
    FarmWhileCapped = "Off",       -- Off, Current, or an unlocked world name such as Curse City.
    BoostFPS = true,               -- Reduce visual detail and effects in small batches.
    FPSCap = 0,                   -- Optional frame limit. 0 leaves the current limit unchanged.
    AutoAbilities = true,          -- Activate ready champion abilities.
    AbilitiesOnGuardBreak = false, -- True: only cast against an engaged enemy with broken guard.
    UseChestKeys = true,           -- False opens only free chests in every raid.
    PreserveKeysForHoliday = true, -- Only spend or buy keys for Holiday raids.
    PreferredCard = "Auto", -- Automatic ranking; a card ID only breaks equal-score ties.
    BlackScreenOverlay = true,     -- Black stats view and GPU saving where supported.
    WebhookURL = "",                -- Optional Discord webhook. Keep your configured copy private.
    WebhookRewardEmojis = {},      -- Optional server emoji codes keyed by gold, gems, raid_medal, or other item IDs.
}

getgenv().Config.RaidTier = tonumber(getgenv().Config.RaidTier) or getgenv().Config.RaidTier
loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
