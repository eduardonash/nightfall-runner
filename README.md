# Nightfall Runner

A standalone, configuration-only Anime Champions X raid runner. It uses the same verified game interfaces as the main hub and runs independently of VibeUI.

Copy [loader.luau](loader.luau), set the five configuration fields, then execute it. Keep your configured webhook URL in your private executor copy.

```lua
getgenv().Config = {
    Enabled = true,                -- Master switch.
    TargetRaid = "Auto",            -- Auto, marines, curse_city, or the displayed raid name.
    Disable3DRendering = true,      -- Restored when stopped.
    BlackScreenOverlay = true,     -- Status and statistics only.
    WebhookURL = "",                -- Optional Discord webhook.
}

loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
```

The runner selects an offered raid compatible with the equipped team. It chooses the highest unlocked tier whose enemy level is at most the weakest equipped champion's level. Defeat lowers the tier ceiling. Three wins remove that temporary ceiling. Auto selection skips class restrictions the current team cannot satisfy.

It enters the raid, targets enemies and bosses, activates ready abilities, collects eligible chests, votes for stage cards, readies subsequent stages and returns to the world after results. Each return starts another eligible raid. Second Wind is preferred when offered. Other cards follow the server's offer order.

Raid entry is free in the verified game version. Challenge keys open reward chests. The runner uses free chests and owned keys. It also checks for affordable game-currency merchant offers for challenge keys, respecting stock limits. The verified merchant catalog currently has no such offer. Robux product purchases require separate user interaction.

The black overlay shows the raid, tier, arena, run time, enemy-group count, current status, recent actions, completed raids, rewards by resource and session runtime. The top-right **Show game · enable 3D** button restores rendering and hides the black screen while raids continue. It remains visible so **Hide game · save GPU** can restore the black screen and disable rendering. This view preference survives raid teleports. Anti-AFK uses VirtualUser. The runner unloads an active main-hub dashboard to avoid competing movement controllers.

Each victory produces one Discord embed with the raid name, server clear time, rewards and session totals. Reward totals start at zero and add each completed raid once. The runner waits for loaded player data and saves inventory immediately before departure, preserving that baseline through the teleport. Item rewards combine the server result with positive inventory changes since that baseline, taking the larger count per item to avoid duplication. Existing balances are excluded. A manual start inside a raid captures the loaded inventory at that point; server results still supply earlier recorded run rewards. External gifts during a run can affect inventory observations. Reports are queued, deduplicated and retried up to three times for transient errors or rate limits. Mentions are disabled.

On the first automatic resume from an older runner, unverified reward totals and queued reports are cleared because they may include existing inventory. Completed-raid counts are retained. Corrected totals then accumulate across subsequent raids.

Set `getgenv().Config.Enabled = false` or run `getgenv().NightfallRunner.stop()` to stop. Re-execution stops the previous runner. Stopping restores 3D rendering and removes the overlay. Closing and reopening Roblox requires a new manual execution. Raid teleports resume automatically.

Raid entry and return use different Roblox places. The runner queues its loader for each teleport and checkpoints counters, totals and pending reports in the executor's local file storage. A session token prevents an older queued copy from restarting after a manual stop or re-execution. New manual executions start a fresh session.

## Runtime

Requires an executor with `getgenv`, `loadstring`, game HTTP loading, `queue_on_teleport`, executor file support and the native game module environment. Webhooks require `request`, `http_request` or `syn.request`. Rendering and anti-AFK capabilities depend on the executor. The webhook URL is passed through the executor's private teleport queue. No webhook URL is embedded in the repository.

## Development

Run `./build.ps1` to rebuild the self-contained `NightfallRaid.luau`. Run `luau tests/session.luau` for reward accounting, tier selection and restored-run deduplication. Run `luau tests/delivery.luau` for webhook queue persistence and embed checks.

Live validation on November 27, 2026 confirmed raid combat, stage voting, a completed raid with recorded rewards, automatic return to the overworld and entry into a subsequent tier 4 raid. Session totals survived both teleports. Discord delivery needs a configured webhook; no live Discord endpoint was supplied during validation.
