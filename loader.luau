getgenv().Config = {
    Enabled = true,                -- Set false to stop the runner.
    TargetRaid = "Auto",            -- Auto, marines, or curse_city. Display names also work.
    Disable3DRendering = true,      -- Restore rendering automatically when the runner stops.
    BlackScreenOverlay = true,     -- Minimal live status and session totals. No settings menus.
    WebhookURL = "",                -- Optional Discord webhook. Keep your configured copy private.
}

loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
