# Nightfall Runner

A standalone, configuration-only Anime Champions X raid runner. It uses the same verified game interfaces as the main hub and runs independently of VibeUI.

Copy [loader.luau](loader.luau), edit the configuration above the loadstring, then execute it. Keep your configured webhook URL in your private executor copy. Settings remain in the config block; the overlay displays the current raid and tier.

```lua
getgenv().Config = {
    Enabled = true,                -- Master switch.
    TargetRaid = "Auto",            -- Auto, marines, curse_city, or the displayed raid name.
    RaidTier = "Auto",              -- Auto or an exact unlocked tier number, e.g. 4. 0 = introductory.
    AutoAbilities = true,          -- Activate ready champion abilities.
    CollectRaidChests = true,      -- Open eligible raid chests.
    UseChestKeys = true,           -- False: free chests only; preserve owned keys.
    PreferredCard = "Auto", -- Automatic ranking; a card ID only breaks equal-score ties.
    Disable3DRendering = true,      -- Restored when stopped.
    BlackScreenOverlay = true,     -- Status and statistics only.
    WebhookURL = "",                -- Optional Discord webhook.
}

loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/v0.6.0/NightfallRaid.luau"))()
```

`TargetRaid` selects the raid: `"Auto"`, `"marines"` / `"Marines"`, or `"curse_city"` / `"Curse City"`. The selected raid must be offered and satisfy the game's unlock and team restrictions. An unavailable selection displays its reason and waits.

`RaidTier = "Auto"` chooses the highest unlocked tier whose enemy level is at most the weakest equipped champion's level. Defeat lowers the automatic tier ceiling; three wins remove that ceiling. A numeric `RaidTier`, such as `RaidTier = 4`, requests that exact tier and keeps it after defeats. A fixed tier bypasses the automatic team-level estimate while retaining the game's tier unlock checks. Locked tiers display a reason rather than silently selecting another tier. Auto raid selection skips class restrictions the current team cannot satisfy.

It enters the raid, targets enemies and bosses, optionally activates ready abilities and collects eligible chests, votes for stage cards, readies subsequent stages and returns to the world after results. Each return starts another eligible raid. `PreferredCard` defaults to `"Auto"`. Every offered card is ranked using equipped champion classes and base-kit mechanics, remaining enemy threats, elemental matchups, current champion health, previously selected cards and proximity to the boss. A card ID in `PreferredCard` only breaks equal-score ties; it no longer forces that card. This is a contextual heuristic, not a guarantee of mathematically optimal play. Trait-specific kit changes are not included in the team profile. The latest decision and reason are available at `getgenv().NightfallRunner.cardDecision`. `AutoAbilities`, `CollectRaidChests` and `UseChestKeys` control their corresponding actions. Disabling key use still permits free chests and disables key purchases.

Raid entry is free in the verified game version. Challenge keys open reward chests. The runner uses free chests and owned keys. It also checks for affordable game-currency merchant offers for challenge keys, respecting stock limits. The verified merchant catalog currently has no such offer. Robux product purchases require separate user interaction.

The overlay uses centered text directly on black, with restrained colors and native resource icons. It shows the current raid/tier, action, stage progress (for example, Stage 2/4), arena, enemies left, completed raids, session rewards and elapsed session time. The stage total comes from the selected raid's definition and includes the boss. The enemies-left count comes from the server's current arena state. Numbers use thousands separators. Each resource row also shows approximate gains per hour, calculated from completed raid gains divided by elapsed session time, including waits and teleports. The estimate refreshes while the runner is active and can vary substantially early in a session. Additional resources remain accessible by scrolling the reward rows. It omits panels, configuration summaries, recent-action logs and the second timer. Webhook problems appear only when attention is needed. The top-right **Show game · enable 3D** button restores rendering and hides the black screen while raids continue. **Hide game · save GPU** restores the black screen and disables rendering. The view preference survives raid teleports. Anti-AFK uses VirtualUser. The runner unloads an active main-hub dashboard to avoid competing movement controllers.

Each victory produces one summary embed with the raid name, server clear time, rewards, session totals and approximate gains per hour. Resource rows in the main summary contain Discord-native emoji, and the footer identifies the running version. Webhook resource names use Discord-native coin, gem, medal and material emoji. Roblox thumbnail endpoints returned placeholder pictures for these image assets, so webhook reports do not use image links or attachments. Unidentifiable pending reports from older versions are discarded on upgrade to avoid replaying already-sent messages. The in-game overlay retains the original game resource images. Reward totals start at zero and add each completed raid once. The runner waits for loaded player data and saves inventory immediately before departure, preserving that baseline through the teleport. Item rewards combine the server result with positive inventory changes since that baseline, taking the larger count per item to avoid duplication. Existing balances are excluded. A manual start inside a raid captures the loaded inventory at that point; server results still supply earlier recorded run rewards. External gifts during a run can affect inventory observations. A persistent send journal reserves the webhook destination and raid run before posting. Completed, interrupted and uncertain attempts cannot be replayed across teleports or manual restarts. Explicit Discord rate-limit rejections can retry up to three times. Network timeouts and server errors are reported as unconfirmed and are not automatically resent, since Discord may already have accepted them. Mentions are disabled.

On the first automatic resume from an older runner, unverified reward totals and queued reports are cleared because they may include existing inventory. Completed-raid counts are retained. Corrected totals then accumulate across subsequent raids.

Set `getgenv().Config.Enabled = false` or run `getgenv().NightfallRunner.stop()` to stop. Re-execution stops the previous runner. Stopping restores 3D rendering and removes the overlay. Closing and reopening Roblox requires a new manual execution. Raid teleports resume automatically.

Raid entry and return use different Roblox places. The runner queues its loader for each teleport and checkpoints counters, totals and pending reports in the executor's local file storage. A session token prevents an older queued copy from restarting after a manual stop or re-execution. New manual executions start a fresh session.

## Runtime

Requires an executor with `getgenv`, `loadstring`, game HTTP loading, `queue_on_teleport`, executor file support and the native game module environment. Webhooks require `request`, `http_request` or `syn.request`. Rendering and anti-AFK capabilities depend on the executor. The webhook URL is passed through the executor's private teleport queue. No webhook URL is embedded in the repository.

## Development

Run `./build.ps1` to rebuild the self-contained `NightfallRaid.luau`. Run `luau tests/session.luau` for reward accounting, tier selection and restored-run deduplication. Run `luau tests/delivery.luau` for webhook queue persistence and embed checks.

Live validation on November 27, 2026 confirmed raid combat, stage voting, a completed raid with recorded rewards, automatic return to the overworld and entry into a subsequent tier 4 raid. Session totals survived both teleports. Discord delivery needs a configured webhook; no live Discord endpoint was supplied during validation.
