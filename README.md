# Nightfall Runner

## 0.9.17 · December 13, 2026

Regular and Holiday refill countdowns now sit at the top left. Controls stay on the right. On narrow screens the timers sit below the controls to avoid overlap.

## 0.9.16 · December 13, 2026

The refill panel on the black-screen overlay shows regular and Holiday wins left and the time until each refill in HH:MM:SS. Both countdowns use the game server clock, even with wins remaining. The center shows raid clears, clears per hour across the whole session and current run time. The entry cooldown remains separate from the refill countdowns.

## 0.9.15 · December 13, 2026

Attack orders now have a one-second minimum interval, down from two seconds. Teleport distances, target selection and checks for an already engaged group are unchanged.

## 0.9.14 · December 13, 2026

`PreserveKeysForHoliday` defaults to true, including for older loaders. Regular raids still open free chests and keep any keys they award. The runner skips the extra key wait on regular raids and only checks merchant key purchases after selecting Holiday. Set `PreserveKeysForHoliday = false` to allow keys in all raids. `UseChestKeys = false` disables key use and purchases everywhere.

## 0.9.13 · December 12, 2026

Live MCP check on Curse City Tier 15 — the equipped IDs and hotbar matched all four saved chest champions at both the free and key chest requests and confirmations. One key was consumed. The five raid champions returned in equipped data first and matched the hotbar at the next sample 0.53 seconds later. This single-run check used temporary logging and returned to the lobby after settlement.

With an assigned chest team and team changes unlocked, each chest waits for the equipped IDs and hotbar cards to match the saved lineup in order. The runner checks every 0.05 seconds for up to three seconds. A mismatch or timeout aborts the batch before opening that chest. Manual Equip also checks the hotbar before reporting success. During a game-enforced team lock the runner still collects with the current lineup.

## 0.9.12 · December 12, 2026

Chest claims wait 0.15 seconds after movement and check confirmation every 0.05 seconds. Key checks run every 0.05 seconds for up to 0.6 seconds. Results settle for two seconds from the finish and at least 0.6 seconds from the last confirmed chest. These timers overlap. In-place retries can proceed while webhooks send. Server cooldowns still apply.

## 0.9.11 · December 12, 2026

AutoRetry uses the same eligibility checks as lobby selection. With Holiday capped, Curse City can retry directly even when Holiday is listed first. When Holiday refills and qualifies again, the runner can switch back after the current run.

## 0.9.10 · December 12, 2026

The retry countdown only applies on the results screen. After returning to the overworld, the runner checks the current win allowance and entry cooldown before farming. When those clear, it stops farming and checks ranked raids against tier and team restrictions.

## 0.9.9 · December 12, 2026

With `AutoRetry = true`, the first ranked raid can retry after chest collection. Holiday checks its own allowance independently of regular wins. The results countdown no longer sends the runner to farm.

## 0.9.8 · December 12, 2026

Holiday Raid pins Candy Canes and their hourly rate in the third visible slot. Regular raids pin Raid Medals. Other earned rewards remain scrollable. Ant Hive and Fire Clan are listed beside RaidPriority and remain automatic fallbacks unless ranked explicitly.

## 0.9.7 · December 12, 2026

Auto now checks raids in the order set by `RaidPriority` before trying other eligible offers.

## 0.9.6 · December 12, 2026

The runner equips the chest team once, opens free chests first, then opens eligible key chests before restoring the previous team. It checks inventory immediately after each claim. If no chest is ready after a free claim, it checks every 0.1 seconds for up to 0.6 seconds for a newly awarded key or another chest. With `UseChestKeys = false`, the runner skips that wait and never spends keys. During a team lock it collects with the equipped team.

## 0.9.5 · December 12, 2026

Live check on December 12 in Holiday Tier 14, arena 6 of 9. Version 0.9.4 repeatedly reported a team lock at a scattered chest. After reloading 0.9.5, the same chest disappeared, its ID was marked claimed, and combat resumed. The enemy count dropped from five to two. Individual chest rewards were not measured.

Raid chests are checked nearest first across the raid. When the game locks team changes, the runner opens eligible chests with the equipped team. When unlocked, it still uses the saved chest team and restores the previous lineup. A failed chest waits independently while combat and other chest checks continue. Key preferences still apply.

Holiday priority now lasts until the event is unavailable, ineligible or out of wins. The raid overlay uses the active raid’s allowance.

## 0.9.4 · December 12, 2026

Teams now displays five champions per page. **Use equipped** shows all five equipped champions together in lineup order without enlarging the panel.

## 0.9.3 · December 12, 2026

Set `StartPaused = true` to open Teams when player data loads. Save your lineup and assign it to Raid, then tap **Start raids**. Closing Teams leaves the runner paused. Reopen Teams to start. The pause applies once per manual launch and does not repeat after raid teleports.

## 0.9.2 · December 12, 2026

Use `BlackScreenOverlay` for both the black statistics screen and desktop GPU saving. The existing view button still switches modes. Eligible raid chests are always collected. Keep `UseChestKeys = false` for free chests only. Touch protection is automatic. Older loaders with a 30 FPS cap keep that explicit limit until you change it to zero.

## 0.9.1 · December 12, 2026

Open **Teams** directly below **Private server link** in the upper-right control stack. The small panel works with the game visible or hidden. Opening it pauses new overworld departures while you edit. An active raid continues.

1. Choose one of five slots and enter a name. A dot marks a saved slot.
2. Search and tap champions to add or remove them, or choose **Use equipped** to copy your current lineup. Selected numbers show the lineup order. The last five characters of each ID help distinguish duplicates.
3. Tap **Save team**. Tap **Raid** or **Chest** to assign the saved slot. Tap the highlighted role again to clear it. **Equip** requests the displayed lineup immediately while idle in the overworld.
4. Close the panel to resume. If there are unsaved changes, tap again within three seconds to discard them.

Teams and assignments live in `NightfallRunnerTeams_<UserId>.json` on this device. Runner does not read or overwrite Hub slots or game presets. Existing Hub teams must be saved separately in Runner. The loader slot numbers set initial assignments until the panel saves its own choices. Chest assignments are temporary and the runner attempts to restore the prior team after a claim.

## 0.8.9 · December 12, 2026

This release used Hub team files. Version 0.9.0 replaces them with separate Runner slots. A failed chest team restore stops the runner.

The overlay passed 86,400 simulated updates with no additional UI instances after warmup. This measures the isolated overlay, not live Roblox process memory.

## 0.8.8 · December 12, 2026

Raid targeting checks each eligible group member and prioritizes Evil Santa, other bosses, then enemies marked as ranged. Live enemy classifications and separate Holiday event entry remain unverified.

With `FarmWhileCapped` enabled, the runner also farms during a reported raid cooldown. It carries the result timer back to the overworld and waits for both the cooldown and win allowance before resuming. Only an exhausted allowance triggers the private server rejoin option. The overlay distinguishes a cooldown from an hourly refill.

A standalone Anime Champions X raid runner with its own team editor and overlay.

Copy [loader.luau](loader.luau), edit the configuration above the loadstring, then execute it. Keep your configured webhook URL in your private executor copy. The overlay displays the current raid and tier.

```lua
getgenv().Config = {
    RaidTeamSlot = 0,
    ChestTeamSlot = 0,
    Enabled = true,                -- Master switch.
    StartPaused = false,           -- True waits for Start raids in Teams.
    TargetRaid = "Auto",           -- Auto or one specific raid name or ID.
    RaidPriority = {"Holiday", "Curse City", "Marines"}, -- Raids: Holiday (christmas), Curse City (curse_city), Marines (marines), Ant Hive (ant_hive), Fire Clan (fire_clan).
    RaidTier = "Auto",              -- Auto or an exact unlocked tier, e.g. 6 or "6". 0 = introductory.
    AutoRetry = true,              -- Retry the highest eligible raid after chests.
    FarmWhileCapped = "Off",       -- Off, Current, or an unlocked world name such as Curse City.
    BoostFPS = true,               -- Reduce visual detail and effects in small batches.
    FPSCap = 0,                   -- 0 leaves the current frame limit unchanged.
    AutoAbilities = true,          -- Activate ready champion abilities.
    AbilitiesOnGuardBreak = false, -- True: only cast against an engaged enemy with broken guard.
    UseChestKeys = true,           -- False opens only free chests in every raid.
    PreserveKeysForHoliday = true, -- Only spend or buy keys for Holiday raids.
    PreferredCard = "Auto", -- Automatic ranking; a card ID only breaks equal-score ties.
    BlackScreenOverlay = true,     -- Black stats view and GPU saving where supported.
    WebhookURL = "",                -- Optional Discord webhook.
    WebhookRewardEmojis = {},      -- Optional server emoji codes keyed by item ID.
}

getgenv().Config.RaidTier = tonumber(getgenv().Config.RaidTier) or getgenv().Config.RaidTier
loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
```

Ranked Auto checks the live offers after chests and retries the current raid if it is still the highest eligible choice. A different selection or no eligible plan sends the runner back to the lobby. It skips unavailable, locked, capped or ineligible raids and tries unlisted raids last in offer order. Holiday has its own win limit. Older configs without `RaidPriority` retain their `PreferHoliday` behavior.

Move "Curse City" to the front of `RaidPriority` to run it before Holiday. Names and IDs such as `curse_city` work. Use `{}` for plain Auto. Set `TargetRaid = "Marines"` to ignore the list and wait for Marines.

`RaidTier = "Auto"` chooses the highest unlocked tier whose enemy level is at most the weakest equipped champion's level. Defeat lowers the automatic tier ceiling; three wins remove that ceiling. A number or numeric string, such as `RaidTier = 6` or `RaidTier = "6"`, requests that exact tier and keeps it after defeats. A fixed tier bypasses the automatic team-level estimate while retaining the game's tier unlock checks. Locked tiers display a reason rather than silently selecting another tier. Auto raid selection skips class restrictions the current team cannot satisfy.

Auto raid selection examines the offered raids in their game-provided order and picks the first one the equipped team is eligible to enter. It checks raid access, quest and boss unlocks, and team restrictions. Auto tier selection starts at the highest unlocked tier and works downward until the native enemy level is no higher than the weakest equipped champion. For the current level curve, a weakest champion at level 39 can select tier 4 (level 35 enemies), while tier 5 (level 40) is above that estimate.

It enters the raid, targets enemies and bosses, collects eligible chests and optionally activates ready abilities, votes for stage cards and readies subsequent stages. `AutoRetry = true` requests the native result-screen retry after a win, preserving the same raid and tier instead of making another world/lobby round trip. With Auto tier, a defeat returns to the world to apply the lower-tier ceiling. A fixed tier retries that same tier after defeats. `AutoRetry = false` always returns to the world and re-evaluates raid/tier selection. After requesting retry, the runner looks for a visible English retry/restart/replay confirmation containing an affirmative and a cancel/no button. It activates that confirmation once using executor UI signals, excludes purchase/cost/key prompts, and gives the confirmed retry a fresh 30-second window. If confirmation cannot be activated or no new run starts, the existing world-route fallback remains. UI activation requires `firesignal` or compatible `getconnections` support. A new in-place run resets its inventory baseline, chest claims and stage-vote state; session totals and webhook deduplication remain intact. `PreferredCard` defaults to `"Auto"`. Every offered card is ranked using equipped champion classes and base-kit mechanics, remaining enemy threats, elemental matchups, current champion health, previously selected cards and proximity to the boss. A card ID in `PreferredCard` only breaks equal-score ties; it no longer forces that card. This is a contextual heuristic, not a guarantee of mathematically optimal play. Trait-specific kit changes are not included in the team profile. The latest decision and reason are available at `getgenv().NightfallRunner.cardDecision`. `AutoAbilities` and `UseChestKeys` control their corresponding actions. Disabling key use still permits free chests and disables key purchases.

Raid entry is free in the verified game version. Challenge keys open reward chests. The runner uses free chests and owned keys. It also checks for affordable game-currency merchant offers for challenge keys, respecting stock limits. The verified merchant catalog currently has no such offer. Robux product purchases require separate user interaction.

The overlay uses centered text directly on black, with restrained colors and native resource icons. It shows the current raid/tier, action, stage progress (for example, Stage 2/4), arena, enemies left, completed raids, session rewards and elapsed session time. The stage total comes from the selected raid's definition and includes the boss. The enemies-left count comes from the server's current arena state. Numbers use thousands separators. Each resource row also shows approximate gains per hour, calculated from completed raid gains divided by elapsed session time, including waits and teleports. The estimate refreshes while the runner is active and can vary substantially early in a session. Additional resources remain accessible by scrolling the reward rows. The top-left panel shows both refill timers and remaining wins. Webhook problems appear only when attention is needed. The top-right **Show game · enable 3D** button restores rendering and hides the black screen while raids continue. **Hide game · save GPU** restores the black screen and disables rendering. The view preference survives raid teleports. Anti-AFK uses VirtualUser. The runner unloads an active main-hub dashboard to avoid competing movement controllers.

Each victory produces one Discord embed. The header shows the raid, clear time, number of completed raids and session duration. Each reward appears once with the amount earned this run, the session total and an estimated hourly rate that includes waits and teleports. Unidentifiable pending reports from older versions are discarded on upgrade to avoid replaying already-sent messages. The in-game overlay retains the original game resource images. Reward totals start at zero and add each completed raid once. The runner waits for loaded player data and saves inventory immediately before departure, preserving that baseline through the teleport. Item rewards combine the server result with positive inventory changes since that baseline, taking the larger count per item to avoid duplication. Existing balances are excluded. A manual start inside a raid captures the loaded inventory at that point; server results still supply earlier recorded run rewards. External gifts during a run can affect inventory observations. A persistent send journal reserves the webhook destination and raid run before posting. Completed, interrupted and uncertain attempts cannot be replayed across teleports or manual restarts. Explicit Discord rate-limit rejections can retry up to three times. Network timeouts and server errors are reported as unconfirmed and are not automatically resent, since Discord may already have accepted them. Mentions are disabled.

For the original game artwork in Discord, use server emoji created from asset files you have permission to use. Set `WebhookRewardEmojis` inside the config, for example `WebhookRewardEmojis = { gold = "<:gold:YOUR_EMOJI_ID>" }`. Replace the example with the full emoji code from the webhook's destination server. Gold, Gems and Raid Medals use standard Discord emoji when no custom code is set. Roblox serves private-image placeholders for those three public thumbnail URLs.

On the first automatic resume from an older runner, unverified reward totals and queued reports are cleared because they may include existing inventory. Completed-raid counts are retained. Corrected totals then accumulate across subsequent raids.

Set `getgenv().Config.Enabled = false` or run `getgenv().NightfallRunner.stop()` to stop. Re-execution stops the previous runner. Stopping restores 3D rendering and removes the overlay. Closing and reopening Roblox requires a new manual execution. Raid teleports resume automatically.

Raid entry and return use different Roblox places. The runner queues its loader for each teleport and checkpoints counters, totals and pending reports in the executor's local file storage. A session token prevents an older queued copy from restarting after a manual stop or re-execution. New manual executions start a fresh session.

`BoostFPS = true` reduces shadows, reflections, surface detail, water effects, fog, atmosphere, particles, explosions and post-processing. Desktop also attempts lower rendering quality and mesh fidelity when writable. The optimizer processes up to 160 objects or roughly 2 ms per desktop frame, and 48 objects or roughly 1 ms on touch devices. A bounded queue handles new effects and schedules a catch-up pass after overflow. It skips player characters and tagged chests, leaves physics alone and restores unchanged overrides on stop.

Touch devices without a mouse use smaller batches and skip native 3D, frame cap, graphics quality and mesh fidelity controls. They still get the black stats view, the same view button and the visual optimizations. A touch laptop with a mouse follows the desktop path.

Hidden overlays skip their refresh and formatting work. Visible summaries update at most once per second and write only changed values. Overlay creation, view changes and refresh errors are isolated from raid automation; a failed overlay is removed and rendering disabled by the runner is restored when possible. Visual optimization errors disable that optimizer while the raid loop continues. `getgenv().NightfallRunner.snapshot()` exposes `mobileSafe`, `overlayError` and `performanceError` for diagnosis. These changes passed simulated workload and UI tests; the reported mobile crash has not been reproduced on the affected device.

On desktop, `FPSCap` defaults to 0. Set a positive integer up to 1000, or use 0 to leave the current cap untouched. A positive limit requires executor `setfpscap` support. The original cap is retained through raid teleports and restored on stop when `getfpscap` is available; otherwise stopping removes the custom limit. Unsupported FPS controls are reported without stopping raid automation.

## Runtime

Open **Private server link** in the overlay to save a Roblox `/share?code=…` or `/games/…?privateServerLinkCode=…` invite locally for the current account. **Copy join link** copies the invite for opening in your browser through Roblox's join flow. Save an empty field to clear the stored invite.

With a full `privateServerLinkCode` invite saved, turn on **Stay in private server** in that panel. The normal runner requests a private server join once per refill window after the hourly raid allowance runs out and the runner is back in the overworld. The setting persists on this device. The runner waits or farms according to `FarmWhileCapped` until it can enter raids again.

Use [one-raid-farm-test.luau](one-raid-farm-test.luau) to test a private server return after one raid. Save a full game invite with `privateServerLinkCode` in the overlay to start. After a win or loss, the test lets rewards settle and launches the saved invite directly from the raid results screen. If the client rejects the launch, the test shows the error and stays at the results screen. After the runner resumes in the overworld, it farms regular mobs. With `FarmWhileCapped = "Current"`, it uses your current world or the first unlocked world outside Champion City when needed.

To test automatic rejoin, save a full Roblox game invite URL with `privateServerLinkCode` in the overlay and run [one-raid-private-server-test.luau](one-raid-private-server-test.luau). After one raid it returns to the overworld, pauses, and uses `LaunchExperience` to request one private server join from Luau. The overlay shows an error if the client rejects the call. `/share?code=…` links can still be saved and copied, but they do not contain the place ID and link code needed for the direct call. Running the normal loader starts a regular session again.

`AbilitiesOnGuardBreak = true` requires `AutoAbilities = true` and waits until an enemy in the engaged target group has broken guard. It applies to regular enemies and bosses. Enemies without shields do not trigger abilities in this mode. Set it to `false` to use ready abilities normally.

The runner uses the game's hourly raid win allowance. When it is exhausted, the runner returns to the overworld and resumes raids when the allowance refills and the lobby is ready. Set `FarmWhileCapped = "Curse City"` (or another unlocked world name or ID) to farm regular enemy groups during the wait. Larger groups take priority, with distance breaking ties. The runner teleports beside each new target group, even when it is already in attack range. `"Current"` uses the current world when it has enemies, and `"Off"` waits without farming. During refill farming, the overlay shows earned Gold, Gems, and Raid Medals with rates based on farming time. These totals are kept separate from raid rewards.

Idle handling listens for Roblox's idle event independently of the overlay. On touch clients it tries a small virtual pointer movement, with a viewport input fallback. If idle time keeps increasing or neither input method is available, the overlay and console show a warning. A successful input call alone does not confirm that Roblox reset the idle timer.

Requires an executor with `getgenv`, `loadstring`, game HTTP loading, `queue_on_teleport`, executor file support and the native game module environment. Webhooks require `request`, `http_request` or `syn.request`. Rendering and anti-AFK capabilities depend on the executor. The webhook URL is passed through the executor's private teleport queue. No webhook URL is embedded in the repository.

## Development

Run `python tests/check_views.py <path-to-luau>` for overlay no-work/reuse checks and the runner's rendering/error-recovery behavior with simulated Roblox UI objects.

Run `./build.ps1` to rebuild the self-contained `NightfallRaid.luau`. Run `luau tests/session.luau` for reward accounting, tier selection and restored-run deduplication. Run `luau tests/delivery.luau` for webhook queue persistence and embed checks. `tests/cycle.luau` verifies retry/fallback decisions and in-place reward baselines; `tests/performance.luau` checks reversible graphics changes, preserved geometry and frame-cap behavior.

Live validation on November 27, 2026 confirmed raid combat, stage voting, a completed raid with recorded rewards, automatic return to the overworld and entry into a subsequent tier 4 raid. Session totals survived both teleports. Discord delivery needs a configured webhook; no live Discord endpoint was supplied during validation.

The v0.7.1 retry and performance changes were verified with local tests and Luau compilation. Live retry/confirmation behavior and FPS improvements were not measured because Roblox MCP was unavailable for this update.

The v0.7.1 retry-dialog handler passed local visibility, scoping, purchase-exclusion and single-click checks. The live game dialog could not be verified while Roblox MCP was unavailable.
