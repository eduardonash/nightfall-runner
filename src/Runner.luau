-- Standalone runner. All user settings come from getgenv().Config.
local environment = getgenv()
local previous=environment.NightfallRunner
if environment.NightfallResumeToken and previous and not previous.stopped and previous.token==environment.NightfallResumeToken then
    environment.NightfallResumeToken=nil
    return previous
end
local supplied = environment.Config or {}
assert(type(supplied) == "table", "Config must be a table")
local defaults = {
    StartPaused = false,
    RaidTeamSlot = 0, ChestTeamSlot = 0,
    Enabled = true, PreferHoliday = supplied.RaidPriority == nil, RaidPriority = {}, TargetRaid = "Auto", RaidTier = "Auto", FarmWhileCapped = "Off",
    AutoRetry = true, OneRaidPrivateServerTest = false, OneRaidFarmTest = false,
    BoostFPS = true, FPSCap = 0,
    AutoAbilities = true,
    AbilitiesOnGuardBreak = false,
    UseChestKeys = true, PreserveKeysForHoliday = true, PreferredCard = "Auto",
    BlackScreenOverlay = true, WebhookURL = "",
    WebhookRewardEmojis = {},
}
local config = {}
for key, fallback in pairs(defaults) do
    local value = supplied[key]
    if value == nil then value = fallback end
    if key == "RaidPriority" then
        assert(type(value)=="table","Config.RaidPriority must be a list")
        for index,name in pairs(value) do
            assert(type(index)=="number" and index%1==0 and index>=1 and index<=#value
                and type(name)=="string" and name:find("%w"),"RaidPriority expects a list of raid names")
        end
        for index=1,#value do assert(value[index],"RaidPriority must have no gaps") end
    elseif key == "RaidTier" then
        if type(value)=="string" then
            local trimmed=value:match("^%s*(.-)%s*$")
            value=trimmed:lower()=="auto" and "Auto" or tonumber(trimmed)
        end
        assert(value == "Auto" or type(value) == "number" and value >= 0 and value % 1 == 0, 'Config.RaidTier must be "Auto" or a nonnegative integer, such as 6 or "6"')
    elseif key == "RaidTeamSlot" or key == "ChestTeamSlot" then
        assert(type(value)=="number" and value%1==0 and value>=0 and value<=5, key .. " must be 0 to 5")
    elseif key=="FPSCap" then
        assert(type(value)=="number" and value>=0 and value<=1000 and value%1==0,"Config.FPSCap must be an integer from 0 to 1000")
    else
        assert(type(value) == type(fallback), "Invalid Config." .. key)
    end
    config[key] = value
end
local oneRaidTest = config.OneRaidPrivateServerTest or config.OneRaidFarmTest
if environment.NightfallRunner and environment.NightfallRunner.stop then environment.NightfallRunner.stop("Replaced by a new runner") end
local inputService = game:GetService("UserInputService")
local isTouch = inputService.TouchEnabled
local mobileSafe = isTouch and not inputService.MouseEnabled
local state = { version="0.9.17", mobileSafe=mobileSafe, stopped = false, status = "Initializing", webhookStatus = "", nextAction = 0, busy = false, failures = {}, chests = {}, settled = {} }
local function note(message)
    state.lastAction, state.lastActionAt = message, os.clock()
end
environment.NightfallRunner = state
local connections = {}
local renderDisabled, overlay, performance = false, nil, nil
local checkpoint
local RunService = game:GetService("RunService")
function state.stop(reason)
    if state.stopped then return end
    state.stopped = true
    state.status = reason or "Stopped"
    if checkpoint then checkpoint(false) end
    for _, connection in ipairs(connections) do connection:Disconnect() end
    if state.retryThread then pcall(task.cancel,state.retryThread) end
    if state.returnThread then pcall(task.cancel,state.returnThread) end
    if performance then performance:destroy() end
    if state.teamGui then state.teamGui:Destroy(); state.teamGui=nil end
    if overlay then pcall(overlay.destroy,overlay) end
    if renderDisabled then pcall(RunService.Set3dRenderingEnabled, RunService, true) end
end
if not config.Enabled then state.stop("Disabled in Config"); return state end
if environment.AnimeChampionsDashboard and environment.AnimeChampionsDashboard.unload then environment.AnimeChampionsDashboard.unload() end
while not game:IsLoaded() do task.wait(0.2) end
if state.stopped or environment.NightfallRunner~=state then return state end
local R = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local Http = game:GetService("HttpService")
local F = require(R.Packages.Fusion)
local DataService = require(R.Client.services.ClientDataService)
local Data = DataService.Fusion
local Globals = require(R.Client.services.ClientUIService.UIGlobals)
local Lobby = require(R.Client.services.ClientLobbyService)
local Offers = require(R.Client.services.ClientRaidOfferService)
local Context = require(R.Client.services.ClientQuestContext)
local Results = require(R.Client.services.ClientMatchResultsService)
local Transition = require(R.Client.services.ClientTeleportTransitionService)
local Destination = require(R.Shared.TeleportDestination)
local Party = require(R.Shared.PartyRules)
local Raid = require(R.Config.RaidRun)
state.raidWinCap = Raid.ALLOWANCE_WINS
local Overworld = require(R.Config.OverworldMode)
local Travel = require(R.Client.services.ClientOverworldTravelService)
local RaidRules = require(R.Shared.RaidRunRules)
local Elements = require(R.Config.ElementConfig)
local CardChoice = embedded.CardChoice()
local RaidMode = require(R.Config.RaidMode)
local Weekly = require(R.Shared.WeeklyChallengeRewards)
local Quests = require(R.Config.Quests)
local Merchants = require(R.Config.MerchantCatalog)
local Items = require(R.Shared.ItemDefs)
local Level = require(R.Config.LevelConfig)
local Characters = require(R.Shared.CharacterDefs)
local Network = require(R.Network)
local Chest = require(R.Shared.ChestClaimants)
local world = require(R.Shared.ecs.world)
local C = require(R.Shared.Components)
local Packs = require(R.Shared.combat.Packs)
local Teams = require(R.Shared.utils.TeamUtils)
local Replicator = require(R.Client.replicator)
local Focus = require(R.Client.HostileFocus)
local Abilities = require(R.Client.services.ClientChampionAbilityService)
local Roster = require(R.Client.services.ClientRosterService)
local AbilityGuard=embedded.AbilityGuard()
local Localize = require(R.Packages.Localize)
local attackRange = require(R.Config.CombatConfig).ATTACK_ORDER.MAX_DISTANCE
local Session = embedded.Session()
local Cycle = embedded.RunCycle()
local RetryConfirm=embedded.RetryConfirm()
local function activateRetryButton(button)
    if type(firesignal)=="function" then firesignal(button.Activated);return true end
    if type(getconnections)=="function" then
        local fired=false
        for _,connection in ipairs(getconnections(button.Activated))do
            if connection.Enabled and type(connection.Fire)=="function" then
                local ok=pcall(function()connection:Fire()end)
                fired=fired or ok
            end
        end
        return fired
    end
    return false
end
local delivery
local sessionFile = "nightfall-runner-session.json"
local resumeToken = environment.NightfallResumeToken
environment.NightfallResumeToken = nil
local queue = queue_on_teleport or (syn and syn.queue_on_teleport)
assert(type(queue)=="function" and type(writefile)=="function" and type(readfile)=="function" and type(isfile)=="function", "Unattended raid transitions require queue_on_teleport and executor file support")
local saved
if resumeToken and isfile(sessionFile) then
    local ok, decoded = pcall(function() return Http:JSONDecode(readfile(sessionFile)) end)
    if ok and decoded.active and decoded.token==resumeToken then saved=decoded end
end
local session = Session.new(os.clock() - (saved and saved.elapsed or 0) - (saved and math.max(0,os.time()-saved.savedAt) or 0))
state.token = saved and saved.token or Http:GenerateGUID(false)
state.startPaused = config.StartPaused and not (saved and saved.started)
if saved then
    session.completed, session.seen = saved.completed or 0, saved.seen or {}
    session.farmRewards, session.farmSeconds = saved.farmRewards or {}, saved.farmSeconds or 0
    if saved.accountingVersion == 2 then
        session.rewards = saved.rewards or {}
        state.baseline = saved.baseline
    else
        note("Reward tracking corrected; old unverified totals cleared")
    end
    state.raidName, state.tier, state.tierCeiling, state.winStreak = saved.raidName, saved.tier, saved.tierCeiling, saved.winStreak
    state.nextRaidAt, state.cooldownRunId = saved.nextRaidAt, saved.cooldownRunId
    state.pendingRaidStart = saved.pendingRaidStart
    state.oneRaidEntered = saved.oneRaidEntered == true
    state.privateServerPrompted = saved.privateServerPrompted == true
end
state.session = session
checkpoint = function(active)
    local payload = {
        started=not state.startPaused,
        active=active, token=state.token, savedAt=os.time(), elapsed=os.clock()-session.startedAt,
        accountingVersion=2, baseline=state.baseline, visuals=state.visuals,
        performance=performance and performance:checkpoint() or nil,
        completed=session.completed, rewards=session.rewards, seen=session.seen,
        farmRewards=session.farmRewards, farmSeconds=session.farmSeconds,
        raidName=state.raidName, tier=state.tier, tierCeiling=state.tierCeiling, winStreak=state.winStreak,
        nextRaidAt=state.nextRaidAt, cooldownRunId=state.cooldownRunId, pendingRaidStart=state.pendingRaidStart,
        oneRaidEntered=state.oneRaidEntered,
        privateServerPrompted=state.privateServerPrompted,
        delivery=delivery and delivery:checkpoint() or nil,
    }
    local ok = pcall(writefile,sessionFile,Http:JSONEncode(payload))
    return ok
end
assert(checkpoint(true), "Could not write the raid session checkpoint")
local resumeCode = string.format([[
local file=%q
local ok,saved=pcall(function()return game:GetService("HttpService"):JSONDecode(readfile(file))end)
if not ok or not saved.active or saved.token~=%q then return end
getgenv().Config=game:GetService("HttpService"):JSONDecode(%q)
getgenv().NightfallResumeToken=%q
loadstring(game:HttpGet("https://raw.githubusercontent.com/eduardonash/nightfall-runner/main/NightfallRaid.luau"))()
]],sessionFile,state.token,Http:JSONEncode(config),state.token)
queue(resumeCode)
local function read(key) return Data[key] and F.peek(Data[key]) end
local function eventAllowance()
    return (read("RaidBaseAllowances") or {}).christmas
end
local function raidCapRemaining(now)
    local waitForRegular, refill = Cycle.allowanceWait(Raid, read("RaidAllowance"), now)
    if not Raid.allowanceWins then return waitForRegular,refill end
    local target=config.TargetRaid:lower():gsub("[%W_]","")
    local explicit=target=="christmas" or target=="holidayraid" or target=="holiday"
    if not explicit and ((target~="auto" and not config.PreferHoliday) or waitForRegular==0) then return waitForRegular,refill end
    for _,pair in ipairs(F.peek(Offers.OfferedPairs) or {}) do
        if pair.baseId=="christmas" then
            local waitEvent, nextEvent=Cycle.allowanceWait(Raid,eventAllowance(),now,"christmas")
            if explicit or waitEvent<waitForRegular then return waitEvent,nextEvent end
        end
    end
    return waitForRegular,refill
end
local function raidCooldown(snapshot, serverNow, currentCap)
    local estimate
    if type(Raid.allowanceLeft) ~= "function" then estimate = state.nextRaidAt end
    return Cycle.entryWait(serverNow, currentCap or raidCapRemaining(serverNow), read("RaidCooldownEndsAt"),
        snapshot, estimate)
end
local function text(value)
    if type(value) == "table" then return Localize.PlayerText.show(value) end
    return tostring(value or "Request refused")
end
local function describe(rewards, limit)
    local lines = {}
    for key, amount in pairs(rewards) do
        local itemId = key:match("^item/(.+)$")
        local definition = itemId and Items.tryGet(itemId)
        local name = definition and definition.displayName or key:gsub("^reward/", "")
        table.insert(lines, string.format("%s × %s", name, Session.number(amount)))
    end
    table.sort(lines)
    if #lines == 0 then return "None recorded" end
    local result = table.concat(lines, "\n")
    if #result > limit then return result:sub(1, limit - 4) .. " ..." end
    return result
end
local function resourceInfo(key)
    local id = key:match("^item/(.+)$")
    local definition = id and Items.tryGet(id)
    return definition and definition.displayName or key:gsub("^reward/", ""), definition and definition.icon
end
local sendJournal=embedded.SendJournal().new(function()
    local file="nightfall-webhook-sends.json"
    if not isfile(file) then return {} end
    local decoded=Http:JSONDecode(readfile(file))
    assert(decoded.version==1 and type(decoded.records)=="table","Invalid webhook send journal")
    return decoded.records
end,function(records)
    writefile("nightfall-webhook-sends.json",Http:JSONEncode({version=1,records=records}))
    return true
end)
delivery = embedded.Delivery().new(state, config.WebhookURL, request or http_request or (syn and syn.request), Http, describe, Session.duration,
    { rates=Session.rates, number=Session.number, info=resourceInfo, emojis=config.WebhookRewardEmojis },
    {journal=sendJournal,changed=function()checkpoint(true)end})
if saved and saved.accountingVersion == 2 and saved.delivery then delivery:restore(saved.delivery) end
performance=embedded.Performance().new(config,{world=workspace,lighting=game:GetService("Lighting"),players=Players,terrain=workspace:FindFirstChildOfClass("Terrain")},{
    setFPS=setfpscap or environment.set_fps_cap,getFPS=getfpscap or environment.get_fps_cap,
    meshPerformance=Enum.RenderFidelity.Performance,smooth=Enum.Material.SmoothPlastic,safeMode=mobileSafe,pause=task.wait,
    quality=function() return settings().Rendering,Enum.QualityLevel.Level01 end,
},saved and saved.performance)
state.performanceNote=performance.warning
local function discardOverlay(reason)
    state.overlayError=tostring(reason)
    if overlay then pcall(overlay.destroy,overlay);overlay=nil end
    if renderDisabled and pcall(RunService.Set3dRenderingEnabled,RunService,true) then renderDisabled=false end
    state.gameVisible=not renderDisabled
    state.visuals={disableRendering=renderDisabled,blackScreen=false}
    note("Overlay disabled after an error; raids continue")
end
local function applyView(disableRendering, blackScreen)
    if not overlay then disableRendering=false;blackScreen=false end
    disableRendering=disableRendering and not mobileSafe
    local ok=true
    local renderingFailed=false
    if disableRendering~=renderDisabled then
        ok=pcall(RunService.Set3dRenderingEnabled,RunService,not disableRendering)
        renderingFailed=not ok
        if ok then renderDisabled=disableRendering end
    end
    state.gameVisible = not renderDisabled and not blackScreen
    state.visuals = { disableRendering=renderDisabled, blackScreen=blackScreen }
    if overlay then
        local viewOK,reason=pcall(overlay.setView,overlay,blackScreen,state.gameVisible,renderDisabled,not mobileSafe)
        if not viewOK then discardOverlay(reason);ok=false end
    end
    if renderingFailed then note("Executor could not change 3D rendering") end
    checkpoint(true)
    return ok
end
function state.setGameVisible(visible)
    if state.stopped then return false end
    local ok = applyView(not visible, not visible)
    if ok then note(visible and "Game view restored; raids continue" or mobileSafe and "Black screen enabled; mobile safe mode" or "Black screen and GPU saving enabled") end
    return ok
end
local privateServerLink = embedded.PrivateServerLink()
local privateServerFile = "nightfall-private-server-" .. player.UserId .. ".txt"
local privateServerSettingsFile = "nightfall-private-server-settings-" .. player.UserId .. ".json"
local settingsRead, storedSettings = pcall(function()
    if isfile(privateServerSettingsFile) then return Http:JSONDecode(readfile(privateServerSettingsFile)) end
end)
local privateServerSettings = settingsRead and type(storedSettings) == "table" and storedSettings or {}
local function savePrivateServerSettings(enabled, attemptedRefillAt)
    local updated = { enabled = enabled, attemptedRefillAt = attemptedRefillAt }
    local ok = pcall(function()
        writefile(privateServerSettingsFile, Http:JSONEncode(updated))
    end)
    if ok then privateServerSettings = updated end
    return ok
end
local invite = {}
function invite.load()
    local ok, link = pcall(function()
        if isfile(privateServerFile) then return readfile(privateServerFile) end
        return ""
    end)
    if not ok then return "", "Could not read the saved link." end
    if link == "" then return "", "" end
    local normalized = privateServerLink.normalize(link)
    return normalized or "", normalized and "Link saved on this device." or "The saved link is invalid."
end
function invite.save(input)
    local link = input:match("^%s*$") and "" or privateServerLink.normalize(input)
    if not link then return nil, "Enter a Roblox private server invite URL." end
    if not pcall(writefile, privateServerFile, link) then return nil, "Could not save the link." end
    return link, link == "" and "Saved link cleared." or "Link saved on this device."
end
function invite.copy(input)
    local link = privateServerLink.normalize(input)
    if not link then return "Enter a Roblox private server invite URL." end
    if type(setclipboard) ~= "function" or not pcall(setclipboard, link) then
        return "Copy the link from the field and open it in your browser."
    end
    return "Link copied. Open it in your browser to join."
end
function invite.rejoin()
    local link = invite.load()
    if link == "" then return "Save your private server invite first." end
    local params = privateServerLink.launchParams(link)
    if not params then
        return "Automatic rejoin needs a full game invite URL with privateServerLinkCode."
    end
    local ok, result = pcall(function()
        return game:GetService("ExperienceService"):LaunchExperience(params)
    end)
    if ok and result ~= false then return "Private server launch requested.", true end
    if not ok then
        local reason = tostring(result):lower()
        if reason:find("permission", 1, true) or reason:find("identity", 1, true) or reason:find("capability", 1, true) then
            return "This client denied access to LaunchExperience."
        end
    end
    return "Roblox could not launch the saved private server invite."
end
function invite.stayEnabled()
    return privateServerSettings.enabled == true
end
function invite.setStayEnabled(enabled)
    if enabled then
        local link = invite.load()
        if not privateServerLink.launchParams(link) then
            return false, "Save a full invite with privateServerLinkCode first."
        end
    end
    if not savePrivateServerSettings(enabled, privateServerSettings.attemptedRefillAt) then
        return false, "Could not save the private server setting."
    end
    return true, enabled and "Will rejoin when the raid allowance runs out." or "Automatic private server return is off."
end
function invite.rejoinWhenCapped(refillAt)
    if not invite.stayEnabled() or privateServerSettings.attemptedRefillAt == refillAt or state.capRejoinRefillAt == refillAt then return end
    state.capRejoinRefillAt = refillAt
    local readable, privateId = pcall(function() return game.PrivateServerId end)
    if readable and type(privateId) == "string" and privateId ~= "" then return end
    -- Record the attempt before launching so a queued resume can't launch again for this refill.
    if not savePrivateServerSettings(true, refillAt) then return "Could not save the private server rejoin attempt." end
    if not checkpoint(true) then return "Could not save the raid session before rejoining." end
    return invite.rejoin()
end
local function requestTestRejoin()
    state.privateServerPrompted = true
    if not checkpoint(true) then return "Could not save test state before rejoining." end
    return invite.rejoin()
end
local overlayOK,createdOverlay=pcall(embedded.Overlay().new,player,function()state.setGameVisible(not state.gameVisible)end,config,resourceInfo,Session.rates,invite)
if overlayOK then overlay=createdOverlay else state.overlayError=tostring(createdOverlay);note("Overlay unavailable; raids continue") end
local visuals = saved and saved.visuals
local startHidden = visuals and visuals.blackScreen == true or not visuals and config.BlackScreenOverlay
applyView(startHidden,startHidden)
local function connect(signal, callback) table.insert(connections, signal:Connect(callback)) end
if config.BoostFPS then
    connect(RunService.Heartbeat,function()
        if not performance or state.stopped then return end
        local ok,message=pcall(performance.step,performance)
        if not ok then
            local failed=performance
            performance=nil
            state.performanceNote="Visual optimization disabled after an error"
            state.performanceError=tostring(message)
            pcall(failed.destroy,failed)
        end
    end)
end
connect(player.OnTeleport,function(teleportState)
    if teleportState==Enum.TeleportState.Started then
        note("Teleport started; saving session")
        checkpoint(true)
    end
end)
local virtualInput
local function movePointer()
    virtualInput = virtualInput or inputService:CreateVirtualInput()
    if not virtualInput then return false end
    virtualInput:SendMouseDelta(Vector2.new(1, 0))
end
local function clickViewport()
    local camera = workspace.CurrentCamera
    if not camera then return false end
    local virtualUser = game:GetService("VirtualUser")
    virtualUser:CaptureController()
    virtualUser:ClickButton2(camera.ViewportSize / 2, camera.CFrame)
end
local idle = embedded.IdleMonitor().new(isTouch and movePointer or clickViewport, isTouch and clickViewport or movePointer)
connect(player.Idled, function(seconds)
    if state.stopped then return end
    local previous = state.idleWarning
    state.idleWarning = idle:handle(seconds, os.clock())
    if state.idleWarning and state.idleWarning ~= previous then warn("[Nightfall] " .. state.idleWarning) end
end)
local function resetRaidState(balances)
    if state.retryThread then pcall(task.cancel,state.retryThread)end
    if state.returnThread then pcall(task.cancel,state.returnThread)end
    Cycle.reset(state,balances)
end
connect(Network.MatchResults_Snapshot.OnClientEvent, function(snapshot)
    if snapshot.gamemodeId ~= "raid" then return end
    Cycle.observeRaid(state, snapshot, workspace:GetServerTimeNow())
    if snapshot.status=="ongoing" and state.activeRunId and state.activeRunId~=snapshot.runId then
        resetRaidState(read("Items"))
    end
    state.activeRunId=snapshot.runId
    state.result = snapshot
    if snapshot.status ~= "ongoing" and state.resultRun ~= snapshot.runId then
        state.resultRun = snapshot.runId
        state.finishedAt = os.clock()
    end
end)
connect(Network.Gamemode_RunReset.OnClientEvent, function()
    resetRaidState(read("Items"))
    note("New raid started; reward baseline reset")
end)

local function perform(key, label, callback)
    local now = os.clock()
    local failure = state.failures[key]
    if state.busy or now < state.nextAction or failure and now < failure.retryAt then return end
    state.busy, state.actionAt, state.status = true, now, label
    note(label)
    task.spawn(function()
        local ok, success, reason = pcall(function()
            if state.stopped then return false, "Cancelled" end
            return callback()
        end)
        if state.stopped then return end
        state.busy = false
        if ok and success then
            state.failures[key] = nil
            state.nextAction = os.clock() + (key=="chest/batch" and 0 or 1)
            state.status = label
        else
            local attempts = (failure and failure.attempts or 0) + 1
            local delay = attempts >= 3 and 60 or 2 ^ attempts
            state.failures[key] = { attempts = attempts % 3, retryAt = os.clock() + delay }
            if key:sub(1,6)~="chest/" then state.nextAction = os.clock() + math.min(delay, 5) end
            state.status = label .. " · " .. text(ok and reason or success)
            note(string.format("%s; retry in %ds", state.status, delay))
        end
    end)
    return true
end

local Lineup = embedded.LiveLineup()
local savedTeams = embedded.TeamStore().new("NightfallRunnerTeams_"..player.UserId..".json",{
    load=function(path)
        if isfile(path) then return Http:JSONDecode(readfile(path)) end
    end,
    save=function(path,value)
        local raw=Http:JSONEncode(value)
        writefile(path,raw)
        return readfile(path)==raw
    end,
},config.RaidTeamSlot,config.ChestTeamSlot)
local function loadTeam(slot)
    local saved=savedTeams:get(slot)
    if not saved then return nil,"Open Teams and save slot "..slot end
    return saved.ids
end
local function equipped() return read("EquippedChampions") end
local function hotbarTiles()
    local hud=player.PlayerGui:FindFirstChild("HUD")
    local bar=hud and hud:FindFirstChild("Hotbar")
    local bottom=bar and bar:FindFirstChild("Bottom")
    local champions=bottom and bottom:FindFirstChild("ChampionBar")
    return champions and champions:FindFirstChild("Tiles")
end
local function validateTeam(ids)
    return Lineup.validate(ids,read("Champions"),read("EquipSlots"),require(R.Shared.ChampionRules))
end
local function switchTeam(ids)
    local block = Globals.TeamChangeBlock and F.peek(Globals.TeamChangeBlock)
    if block and block~="" then return false,"Team changes are locked" end
    local valid, reason = validateTeam(ids)
    if not valid then return false,reason end
    Network.SetEquippedChampions:FireServer(valid)
    local deadline = os.clock()+5
    repeat
        task.wait(0.1)
        if Lineup.same(equipped(),valid) then return true end
    until os.clock()>=deadline
    return false,"Team switch not confirmed"
end

if overlay and overlay.teamsButton then
    local ok,gui,show=pcall(embedded.TeamPanel().new,player:WaitForChild("PlayerGui"),savedTeams,{
        paused=state.startPaused,
        start=function()
            state.startPaused=false
            checkpoint(true)
        end,
        teamsButton=overlay.teamsButton,
        equipped=equipped, validate=validateTeam, same=Lineup.same,
        capacity=function() return read("EquipSlots") or 0 end,
        editing=function(open) state.editingTeams=open end,
        list=function()
            local list={}
            for uid,champion in pairs(read("Champions") or {}) do
                local def=Characters.get(champion.id)
                local label=string.format("%s%s · Lv %s · %s",champion.shiny and "★ " or "",
                    def.displayName or champion.id,Level.resolve(champion).level,tostring(uid):sub(-5))
                table.insert(list,{id=uid,label=label})
            end
            return list
        end,
        equip=function(ids)
            if state.busy or F.peek(Transition.Active) or F.peek(Globals.GamemodeId)~="overworld" then
                return false,"Equip while idle in the overworld"
            end
            local ok,reason=switchTeam(ids)
            if not ok then return false,reason end
            return Lineup.confirm(ids,equipped,hotbarTiles,os.clock,task.wait,function()
                return state.stopped or F.peek(Transition.Active)
            end)
        end,
    })
    if ok then
        state.teamGui=gui
        if state.startPaused then state.showTeamEditor=show end
    else warn("Nightfall Teams: "..tostring(gui)) end
end

local function currentRoster()
    local champions = read("Champions") or {}
    local weakest, fielded = math.huge, {}
    for _, uid in ipairs(read("EquippedChampions") or {}) do
        local champion = champions[uid]
        if champion then
            weakest = math.min(weakest, Level.resolve(champion).level)
            table.insert(fielded, champion.id)
        end
    end
    return #fielded > 0 and weakest or 0, fielded
end
local function holidayPanel()
    local gui = player:FindFirstChildOfClass("PlayerGui")
    local screen = gui and gui:FindFirstChild("EventRaid")
    if not screen or not screen.Enabled then return end
    local selection = screen:FindFirstChild("RaidSelectScreen", true)
    local stage = selection and selection:FindFirstChild("Stage")
    if not stage or not stage:FindFirstChild("christmas") then return end
    local bar = selection:FindFirstChild("RaidAllowanceBar")
    local left = bar and bar:FindFirstChild("Left")
    local count = left and left:FindFirstChild("Count")
    if count and count:IsA("TextLabel") then return Session.holidayWins(count.Text) end
end

local function selectRaid()
    local context = F.peek(Context)
    local access = Party.challengeAccess(context)
    local standing = read("HighestRaidTier")
    local pairsOffered = Party.challengesFor(access, F.peek(Offers.OfferedPairs))
    local weakest, fielded = currentRoster()
    if weakest == 0 then return nil, "Equip a champion before starting" end
    local function eligibleChallenge(baseId, tier)
        local plan, reason = Party.chooseChallenge(baseId, tier, context, standing, F.peek(Offers.OfferedPairs))
        if not plan then return nil, text(reason) end
        local block = Party.memberBlockReason("raid", plan.gamemodeData, { quests = context, clearedBosses = read("ClearedBosses"), fielded = fielded })
        if block and block ~= "" then return nil, text(block) end
        return plan
    end
    local now=workspace:GetServerTimeNow()
    local wins,total
    if Raid.allowanceWins then
        wins=Cycle.allowanceLeft(Raid,eventAllowance(),now,"christmas")
        total=Raid.allowanceWins("christmas")
    else
        wins,total=holidayPanel()
    end
    if wins then state.detail=string.format("Holiday wins left %d/%d",wins,total) end
    local regularCapped=Cycle.allowanceWait(Raid,read("RaidAllowance"),now)>0
    local ordered = Session.raidOrder(pairsOffered, Raid.getBase,
        config.TargetRaid, config.PreferHoliday, wins, regularCapped, config.RaidPriority)
    local maximum = Party.playableTier(access, standing)
    if config.RaidTier == "Auto" and state.tierCeiling then maximum = math.min(maximum, state.tierCeiling) end
    local refusal = wins == 0 and "Holiday win limit reached" or "Waiting for the selected raid or unlock requirements"
    for _, pair in ipairs(ordered) do
        local tier = Session.selectTier(pair.baseId, maximum, weakest, Raid.enemyLevel, function(candidate)
            return Party.isTierPlayable(access, standing, candidate)
        end, config.RaidTier)
        if tier then
            local plan, reason = eligibleChallenge(pair.baseId, tier)
            if plan then return plan end
            refusal = reason
        else
            refusal = config.RaidTier == "Auto" and "Team levels are below the selected raid's eligible tiers"
                or string.format("Tier %d is locked or unavailable for this raid", config.RaidTier)
        end
    end
    return nil, refusal
end

local function chooseCard(offered)
    local champions, members, equipped = read("Champions") or {}, {}, {}
    local mages = 0
    for _, uid in ipairs(read("EquippedChampions") or {}) do
        local champion = champions[uid]
        if champion then
            equipped[uid] = true
            table.insert(members, { characterId=champion.id, modifiers={} })
            if Characters.get(champion.id).class == "Mage" then mages += 1 end
        end
    end
    local hurt = false
    for _, uid, health, maximum in world:query(C.ChampionUID, C.CurrentHealth, C.MaxHealth) do
        if equipped[uid] and maximum > 0 and health / maximum < 0.55 then hurt = true end
    end
    local party = RaidRules.partyProfile(members)
    local base, tier = Raid.parseActivityId(F.peek(Globals.ActivityId) or "")
    local rounds = base and Raid.roundsOf(base, tier) or {}
    local nextStage = math.min(#rounds, (state.progress and state.progress.stageIndex or 0) + 1)
    local modifiers = {}
    local raw = F.peek(Globals.StageModifiers)
    if type(raw) == "string" and raw ~= "" then
        local ok, decoded = pcall(Http.JSONDecode, Http, raw)
        if ok and type(decoded) == "table" then modifiers = decoded end
    end
    local threats = RaidRules.threats(rounds, math.max(1,nextStage), modifiers)
    local enemyElements = RaidRules.enemyElements(rounds, math.max(1,nextStage), modifiers)
    local advantage = false
    for element in pairs(party.elements) do
        for _, other in ipairs(Elements.strongAgainst(element)) do
            if enemyElements[other] then advantage = true end
        end
    end
    local taken = {}
    for _, id in ipairs(Raid.decodeTakenIds(F.peek(Globals.RaidCardsTaken))) do taken[id] = true end
    return CardChoice.choose(offered, {
        party=party, threats=threats, taken=taken, hurt=hurt,
        bossNext=nextStage == #rounds, advantage=advantage,
        autoAbilities=config.AutoAbilities, mageShare=mages / math.max(1,#members),
    }, Raid.getBoon, config.PreferredCard)
end

local ChestBatch=embedded.ChestBatch()
local function buyKeyIfAvailable(baseId)
    if not ChestBatch.keysAllowed(config,baseId) then return false end
    if Weekly.keyCount(F.peek(Offers.Keys)) > 0 then return false end
    local items, purchases = read("Items") or {}, read("MerchantWeeklyBuys") or {}
    for merchantId, merchant in pairs(Merchants.getAll()) do
        if Merchants.isOpen(merchant, workspace:GetServerTimeNow()) then
            for index, offer in ipairs(merchant.offers) do
                if offer.itemId == Weekly.KEY_ITEM_ID and Merchants.isOfferUnlocked(offer, read("ClearedBosses")) then
                    local quantity = Merchants.getPackSize(offer)
                    local left = Merchants.weeklyLeft(offer, purchases[Merchants.weeklyKey(merchantId, offer.itemId)], Quests.dailyWeekOf(workspace:GetServerTimeNow()))
                    if (not left or left >= quantity) and (items[merchant.currencyId] or 0) >= Merchants.getTotalPrice(offer, quantity) then
                        return perform("buy-key", "Buying a raid chest key", function() return Network.PurchaseMerchantOffer:InvokeServer(merchantId, index, quantity) end)
                    end
                end
            end
        end
    end
    return false
end


local function collectChest(root)
    local claimed=state.chests
    local function cancelled()
        return state.stopped or state.chests~=claimed or not root.Parent or F.peek(Transition.Active)
    end
    local function eligible(model,id)
        if not model:IsDescendantOf(workspace) or model:GetAttribute("ChestId")~=id then return false end
        if not Chest.mayClaim(model:GetAttribute(Chest.ATTRIBUTE),player.UserId) then return false end
        local key=model:GetAttribute(Chest.KEY_ATTRIBUTE)
        local freeList=model:GetAttribute(Chest.FREE_ATTRIBUTE)
        if not key or Chest.opensFor(freeList,player.UserId,0) then return true,true end
        local amount=(read("Items") or {})[key] or 0
        return ChestBatch.keysAllowed(config,state.raidBaseId) and Chest.opensFor(freeList,player.UserId,amount),false
    end
    local function findNext(tried)
        local best
        for _,model in ipairs(workspace:QueryDescendants("Model.Chest, BasePart.Chest")) do
            local id=model:GetAttribute("ChestId")
            if not id or claimed[id] or tried[id] then continue end
            local failure=state.failures["chest/"..id]
            if failure and os.clock()<failure.retryAt then continue end
            local opens,free=eligible(model,id)
            if not opens then continue end
            local distance=(model:GetPivot().Position-root.Position).Magnitude
            if not best or free and not best.free or free==best.free and distance<best.distance then
                best={model=model,id=id,free=free,distance=distance}
            end
        end
        return best
    end
    local first=findNext({})
    if not first then return false end
    local expectedTeam
    local function claim(entry)
        local model,id=entry.model,entry.id
        if not eligible(model,id) then return false end
        player.Character:PivotTo(CFrame.new(model:GetPivot().Position + Vector3.new(0,3,5)))
        task.wait(0.15)
        if cancelled() or not eligible(model,id) then return false end
        if expectedTeam then
            state.status="Confirming chest team on hotbar"
            local ok,reason=Lineup.confirm(expectedTeam,equipped,hotbarTiles,os.clock,task.wait,cancelled)
            if not ok then return false,reason end
            if not eligible(model,id) then return false end
            state.status="Chest team confirmed � opening chest"
        end
        Network.OpenChest:FireServer(id)
        local deadline=os.clock()+4
        repeat
            task.wait(0.05)
            if cancelled() then return false end
            if not model:IsDescendantOf(workspace) or not Chest.mayClaim(model:GetAttribute(Chest.ATTRIBUTE),player.UserId) then
                state.lastChestAt=os.clock()
                claimed[id]=true
                state.failures["chest/"..id]=nil
                return true
            end
        until os.clock()>=deadline
        local key="chest/"..id
        local attempts=((state.failures[key] or {}).attempts or 0)+1
        state.failures[key]={attempts=attempts%3,retryAt=os.clock()+(attempts>=3 and 60 or 2^attempts)}
        note("Chest unconfirmed · retrying separately")
        return false
    end
    local function collectAll()
        return ChestBatch.run(first,findNext,claim,ChestBatch.keysAllowed(config,state.raidBaseId),os.clock,task.wait,cancelled)
    end
    return perform("chest/batch","Collecting raid chests",function()
        local slot=savedTeams:role("chest")
        if slot==0 then return collectAll() end
        local team,reason=loadTeam(slot)
        if not team then return false,reason end
        local block=Globals.TeamChangeBlock and F.peek(Globals.TeamChangeBlock)
        local locked=block and block~=""
        if not locked then expectedTeam=table.clone(team) end
        local ok,message,review=Lineup.withTeam(team,true,equipped,switchTeam,collectAll,locked)
        if review then warn("Nightfall: "..message); state.stop(message) end
        return ok,message
    end)
end

local lastFarmPack, lastFarmRoot
local function isTargetableEnemy(playerEntity, member)
    return not world:has(member, C.OtherWorld)
        and world:has(member, C.Targetable)
        and not world:has(member, C.Sealed)
        and Teams.areEntitiesHostile(playerEntity, member)
end

local function fight(root, farmWorld)
    local playerEntity
    for id, owner in world:query(C.Player) do if owner == player then playerEntity = id; break end end
    if not playerEntity then state.status = "Waiting for player replication"; return end
    local best, distance, boss, enemyPacks, bestFarmCount = nil, math.huge, false, 0, 0
    local bestPriority = 0
    for pack, summary in pairs(Packs.activeSummaries()) do
        if not summary.centroid or world:get(pack, C.PackWorld) ~= farmWorld then continue end
        local delta = (summary.centroid - root.Position).Magnitude
        if farmWorld then
            -- PackWorld already limits farming to the selected world.
            local count = 0
            for _, member in ipairs(summary.members) do
                if not isTargetableEnemy(playerEntity, member) then continue end
                local character = world:get(member, C.Character)
                local definition = character and Characters.get(character)
                if world:has(member, C.OverworldBoss) or (character and Characters.isBoss(character)) or (definition and definition.object) then
                    count = 0
                    break
                end
                count += 1
            end
            if count == 0 then continue end
            enemyPacks += 1
            if count > bestFarmCount or (count == bestFarmCount and delta < distance) then
                best, distance, bestFarmCount = { pack = pack, position = summary.centroid }, delta, count
            end
        else
            local priority = 0
            for _, member in ipairs(summary.members) do
                if not isTargetableEnemy(playerEntity, member) then continue end
                local character = world:get(member, C.Character)
                local definition = character and Characters.get(character)
                priority = math.max(priority, Session.enemyPriority(character, definition, character and Characters.isBoss(character)))
            end
            if priority == 0 then continue end
            enemyPacks += 1
            if delta < 2000 and (priority > bestPriority or priority == bestPriority and delta < distance) then
                best, distance, boss = { pack = pack, position = summary.centroid }, delta, priority >= 3
                bestPriority = priority
            end
        end
    end
    state.detail = state.detail .. string.format(" · Enemy groups %d", enemyPacks)
    if not best then
        if farmWorld then lastFarmPack, lastFarmRoot = nil, nil end
        state.status = farmWorld and "Waiting for nearby enemy groups" or "Waiting for the next enemy wave"
        return
    end
    state.status = farmWorld and ("Farming a group of " .. bestFarmCount) or boss and "Clearing raid boss" or "Clearing raid enemies"
    local shouldTeleport
    if farmWorld then
        shouldTeleport = best.pack ~= lastFarmPack or root ~= lastFarmRoot or distance > attackRange
    else
        shouldTeleport = distance > 12
    end
    if shouldTeleport then
        local destination = best.position + Vector3.new(0, 3, 8)
        player.Character:PivotTo(CFrame.lookAt(destination, best.position))
        if farmWorld then lastFarmPack, lastFarmRoot = best.pack, root end
        root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
        distance = (best.position - root.Position).Magnitude
    end
    local engaged = Focus.resolve()
    if distance <= attackRange and not (engaged and engaged.packSet[best.pack]) and os.clock() >= (state.nextOrder or 0) then
        local serverPack = Replicator:get_server_entity(best.pack)
        if serverPack then
            Network.EngagePack:FireServer(serverPack)
            state.nextOrder = os.clock() + 1
            note(boss and "Attacking the boss" or "Engaging an enemy group")
        end
    end
    local used = 0
    if AbilityGuard.allows(config,best.pack,engaged,world,C,Packs) then
        for slot, uid in ipairs(F.peek(Roster.ActiveRoster) or {}) do
            if Abilities.IsReady(uid) then Abilities.ActivateBySlotIndex(slot); used += 1 end
        end
    end
    if used > 0 then note(string.format("Activated %d champion %s", used, used == 1 and "ability" or "abilities")) end
end

local farmPreference = config.FarmWhileCapped:lower():gsub("[%W_]", "")
local farmDestination
if farmPreference ~= "" and farmPreference ~= "off" and farmPreference ~= "current" then
    for _, id in ipairs(Overworld.getTravelAreaIds()) do
        if id ~= Overworld.CITY_ID and Overworld.isWorldReleased(id)
            and (id:gsub("[%W_]", "") == farmPreference or Overworld.getAreaName(id):lower():gsub("[%W_]", "") == farmPreference) then
            farmDestination = id
            break
        end
    end
end

local function stopRefillFarming()
    session:stopFarmTracking()
    state.farmingWhileCapped = nil
    lastFarmPack, lastFarmRoot = nil, nil
end

local function farmBetweenRaids(root, now, seconds, items, capped)
    local current = player:GetAttribute("OverworldWorldId")
    local target = farmDestination or (farmPreference == "current" and current)
    local clearedBosses = read("ClearedBosses")
    if config.OneRaidFarmTest and farmPreference == "current" and (not target or target == Overworld.CITY_ID) then
        target = nil
        for _, id in ipairs(Overworld.getTravelAreaIds()) do
            if id ~= Overworld.CITY_ID and Overworld.isWorldReleased(id) and Overworld.isWorldUnlocked(clearedBosses, id) then
                target = id
                break
            end
        end
    end
    state.detail = seconds and ((capped and "Raid allowance refills in " or "Raid cooldown · ") .. Session.duration(seconds)) or "One raid test · farming mobs"
    state.raidCapDisplay = state.detail
    if farmPreference == "off" or farmPreference == "" then stopRefillFarming(); state.status = seconds and (capped and "Raid win cap reached" or "Waiting for raid cooldown") or "One raid test finished · farming disabled"; return end
    if not target or not Overworld.isWorldReleased(target) then stopRefillFarming(); state.status = "Choose a farm world outside Champion City"; return end
    if not Overworld.isWorldUnlocked(clearedBosses, target) then stopRefillFarming(); state.status = "Farm world is locked"; return end
    if current ~= target then
        stopRefillFarming()
        state.status = "Traveling to " .. Overworld.getAreaName(target)
        if now >= (state.nextFarmTravel or 0) then
            state.nextFarmTravel = now + 12
            Travel.Travel(target)
        end
        return
    end
    state.farmingWhileCapped = true
    session:trackFarmCurrencies(items, now)
    state.detail = Overworld.getAreaName(target) .. " · " .. state.detail
    fight(root, target)
end

local function completeRun(now)
    local snapshot = state.result
    if not snapshot or snapshot.status == "ongoing" then return false end
    local remainingSettle = Cycle.settleRemaining(state,now)
    if remainingSettle > 0 then
        state.status = "Settling raid rewards"
        state.detail = string.format("Result: %s · confirming drops in %ds", snapshot.status, math.ceil(remainingSettle))
        return true
    end
    if not state.settled[snapshot.runId] then
        local observed = Session.inventoryGains(state.baseline, read("Items"))
        local event = session:record(snapshot, now, workspace:GetServerTimeNow(), observed)
        if event then
            local name = state.raidName or "Raid"
            delivery:enqueue(event, name)
            state.reportWaitUntil=now+15
            note("Raid completed; session rewards updated")
            state.winStreak = (state.winStreak or 0) + 1
            if state.winStreak >= 3 then state.tierCeiling = nil end
        else
            state.winStreak = 0
            if config.RaidTier == "Auto" and state.tier and state.tier > 1 then state.tierCeiling = state.tier - 1 end
            note("Raid ended: " .. snapshot.status)
        end
        state.settled[snapshot.runId] = true
        checkpoint(true)
    end
    local function waitingForReport()
        return config.WebhookURL~="" and (delivery.busy or #delivery.queue>0) and now<(state.reportWaitUntil or 0)
    end
    if config.OneRaidFarmTest and waitingForReport() then
        state.status="Sending raid results and icons"
        return true
    end
    if config.OneRaidFarmTest then
        -- Launch from the results screen before the normal lobby vote can send us to a public server.
        if not state.privateServerPrompted then
            state.privateServerRejoinStatus = requestTestRejoin()
            note(state.privateServerRejoinStatus)
            if overlay then overlay:showPrivateServerLink(state.privateServerRejoinStatus) end
        end
        state.status = state.privateServerRejoinStatus or "Private server launch already attempted."
        return true
    end
    local action = Cycle.action(config, snapshot.status)
    local serverNow = workspace:GetServerTimeNow()
    local id = state.raidBaseId
    local holiday = id=="christmas"
    local capRemaining = Cycle.allowanceWait(Raid,read("RaidAllowance"),serverNow)
    if holiday then
        local allowance = eventAllowance()
        if Raid.allowanceWins and allowance then
            capRemaining = Cycle.allowanceWait(Raid,allowance,serverNow,id)
            if Cycle.allowanceLeft(Raid,allowance,serverNow,id)==0 then action="lobby" end
        else
            action="lobby"
        end
    end
    -- Once a vote is pending, keep handling its confirmation even if offers rotate.
    if state.retryRequestedAt then
        action="retry"
    elseif not id or capRemaining > 0 or snapshot.noRetry == true
        or (farmPreference ~= "off" and farmPreference ~= "" and Cycle.cooldownRemaining(read("RaidCooldownEndsAt"),serverNow)>0)
        or (action=="retry" and not Cycle.matchesPriority(config,id,selectRaid)) then
        action = "lobby"
    end
    if action=="retry" then
        local retry=Cycle.retryState(state.retryRequestedAt,now,state.retryFailed)
        if retry=="request" then
            local remaining, estimated = raidCooldown(snapshot, serverNow, capRemaining)
            if remaining > 0 then
                state.status = "Waiting to retry · " .. (estimated and "about " or "") .. remaining .. "s"
                return true
            end
            Cycle.prepareRetry(state,read("Items"),now)
            state.pendingRaidStart = {at = serverNow, fromRunId = snapshot.runId}
            checkpoint(true)
            note("Requesting a retry of the same raid and tier")
            state.retryThread=task.spawn(function()
                local ok=pcall(Results.SetVote,"retry")
                -- Some UI services return false while their confirmation is pending.
                if not ok then state.retryFailed=true end
            end)
        end
        if retry~="fallback" then
            if now>=(state.nextRetryConfirmationAt or 0) then
                state.nextRetryConfirmationAt=now+0.75
                state.retryPromptClicked=state.retryPromptClicked or setmetatable({},{__mode="k"})
                if RetryConfirm.accept(player:WaitForChild("PlayerGui"),function(button)
                    state.pendingRaidStart = {at = workspace:GetServerTimeNow(), fromRunId = snapshot.runId}
                    checkpoint(true)
                    return activateRetryButton(button)
                end,state.retryPromptClicked) then
                    state.retryRequestedAt=now
                    state.retryConfirmed=true
                    note("Accepted the raid retry confirmation")
                end
            end
            state.status=state.retryConfirmed and "Retry confirmed; waiting for the next run" or "Retrying the same raid and tier"
            return true
        end
        if state.retryThread then pcall(task.cancel,state.retryThread);state.retryThread=nil end
        state.pendingRaidStart = nil
        state.status="Retry did not start; returning to the world"
    elseif oneRaidTest then
        state.status = "One raid test · returning to the world"
    else
        state.status = capRemaining > 0 and "Raid win cap reached · returning to the world" or "Returning to the world to select a raid"
    end
    -- In-place retries keep the delivery worker alive. Only wait before leaving.
    if waitingForReport() then
        state.status="Sending raid results and icons"
        return true
    end
    if now >= (state.nextReturn or 0) then
        checkpoint(true)
        state.nextReturn=now+12
        state.returnThread=task.spawn(function()
            local ok,reason=pcall(Results.SetVote,"lobby")
            if not ok then note("Return vote failed: "..tostring(reason)) end
        end)
    end
    return true
end

local function step(now)
    local mode = F.peek(Globals.GamemodeId)
    local transitioning = F.peek(Transition.Active)
    state.raidCapDisplay = nil
    local items = read("Items")
    if state.farmingWhileCapped and (mode ~= "overworld" or transitioning) then
        stopRefillFarming()
    end
    if oneRaidTest then
        if mode == "raid" and not state.oneRaidEntered then
            state.oneRaidEntered = true
            checkpoint(true)
        elseif config.OneRaidPrivateServerTest and not config.OneRaidFarmTest and mode == "overworld" and state.oneRaidEntered then
            state.status = "One raid test finished"
            state.detail = state.privateServerRejoinStatus or (state.privateServerPrompted and "Rejoin already attempted for this test." or "Preparing the private server rejoin request.")
            if not state.privateServerPrompted and not transitioning then
                state.privateServerRejoinStatus = requestTestRejoin()
                state.detail = state.privateServerRejoinStatus
                if overlay then overlay:showPrivateServerLink(state.detail) end
                warn("Nightfall one raid test finished. " .. state.detail)
            end
            return
        end
    end
    if F.peek(DataService.Status) ~= "ready" or type(items) ~= "table" then
        session:stopFarmTracking()
        state.status = "Waiting for player data"
        state.detail = "Loading inventory before tracking rewards or entering raids"
        return
    end
    if mode=="raid" and Raid.allowanceWins and state.raidBaseId=="christmas" then
        state.raidWinCap=Raid.allowanceWins("christmas")
        state.raidWinsLeft=Cycle.allowanceLeft(Raid,eventAllowance(),workspace:GetServerTimeNow(),"christmas")
    else
        state.raidWinCap=Raid.ALLOWANCE_WINS
        state.raidWinsLeft=Cycle.allowanceLeft(Raid,read("RaidAllowance"),workspace:GetServerTimeNow())
    end
    if state.startPaused then
        state.status="Paused · Teams → Start raids"
        state.detail="Edit and save your lineup before starting"
        if state.showTeamEditor then
            local show=state.showTeamEditor
            state.showTeamEditor=nil
            if not state.editingTeams then show() end
        end
        return
    end
    if mode ~= state.mode then
        state.mode = mode
        if mode == "raid" then
            -- Keep the pre-departure snapshot across the raid teleport.
            resetRaidState(state.baseline or read("Items"))
            local base,tier=Raid.parseActivityId(F.peek(Globals.ActivityId) or "")
            state.raidBaseId=base and base.id
            if base then state.raidName=Raid.getTitle(base.id,tier); state.tier=tier end
            note("Raid loaded; inventory baseline ready")
        elseif mode == "overworld" then
            state.baseline = nil
        end
    end
    if mode == "raid" then
        if not state.baseline then state.baseline=table.clone(read("Items"))end
        local arena = Globals.StageCurrentArena and F.peek(Globals.StageCurrentArena)
        local maximum = Globals.StageMaxArena and F.peek(Globals.StageMaxArena)
        local stage = Globals.StageLabel and F.peek(Globals.StageLabel)
        local remaining = Globals.StageEnemiesRemaining and F.peek(Globals.StageEnemiesRemaining)
        local base, tier, round = Raid.parseActivityId(F.peek(Globals.ActivityId) or "")
        if base then state.raidBaseId=base.id end
        local stagesTotal = base and #Raid.roundsOf(base, tier) or 0
        local stageIndex = 0
        local gamemodeState = R:FindFirstChild("GamemodeState")
        local rawLabel = gamemodeState and gamemodeState:GetAttribute("StageLabel")
        if type(rawLabel) == "string" and rawLabel ~= "" then
            local ok, decoded = pcall(Http.JSONDecode, Http, rawLabel)
            if ok and type(decoded) == "table" then
                -- Read the numeric localization argument, independent of the player's language.
                stageIndex = type(decoded.args) == "table" and tonumber(decoded.args.n) or nil
                if not stageIndex and decoded.template == "{run} - Boss" then stageIndex = stagesTotal end
                stageIndex = math.clamp(stageIndex or 0, 0, stagesTotal)
            end
        end
        state.detail = string.format("Tier %s · Arena %s/%s", tostring(state.tier or "?"), tostring(arena or "?"), tostring(maximum or "?"))
        if stage then state.detail = tostring(stage) .. " · " .. state.detail end
        if remaining then state.detail ..= " · Enemies " .. tostring(remaining) end
        if round then state.detail ..= " · Round " .. tostring(round) end
        local result = state.result
        state.progress = { stage=stage, stageIndex=stageIndex, stagesTotal=stagesTotal, arena=arena, maximum=maximum, enemies=remaining }
        if result and result.startedAtServerTime then
            state.progress.runTime = Session.duration(workspace:GetServerTimeNow() - result.startedAtServerTime)
            state.detail ..= " · Run " .. state.progress.runTime
        end
    else
        state.progress = nil
        state.detail = "Checking offered raids, team levels and entry requirements"
    end
    if transitioning then state.status = "Waiting for raid transition"; return end
    if state.busy then
        if now - state.actionAt > 15 then state.status = "Waiting for the server response" end
        return
    end
    if now < state.nextAction then return end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoid or humanoid.Health <= 0 or not root then
        session:stopFarmTracking()
        state.status = "Waiting for respawn"
        return
    end
    if mode == "raid" then
        if collectChest(root) then return end
        if completeRun(now) then return end
        local raw = F.peek(Globals.RaidIntermission)
        if raw and raw ~= "" then
            local decoded, intermission = pcall(Http.JSONDecode, Http, raw)
            if decoded and intermission then
                state.status = intermission.chosen and "Starting the next raid stage" or "Voting between raid stages"
                state.detail ..= " · Card: " .. tostring(intermission.chosen or "choosing"):gsub("_", " ")
                if not intermission.chosen and state.cardVote ~= intermission.startedAt then
                    local chosen, reason = chooseCard(intermission.cards)
                    if chosen then
                        Network.Raid_VoteCard:FireServer(chosen)
                        state.cardVote = intermission.startedAt
                        local definition = Raid.getBoon(chosen)
                        state.cardDecision = { id=chosen, reason=reason }
                        state.status = "Choosing " .. definition.name
                        note("Voted for " .. definition.name .. ": " .. reason)
                    end
                elseif intermission.chosen and now >= (state.nextReady or 0) then
                    Network.Raid_ReadyNextStage:FireServer()
                    state.nextReady = now + 2
                    note("Readied the next stage")
                end
                if not intermission.chosen and state.cardVote == intermission.startedAt and state.cardDecision then
                    state.status = "Voted for " .. Raid.getBoon(state.cardDecision.id).name
                end
                return
            end
        end
        if F.peek(Globals.SceneHold) then
            if now >= (state.nextScene or 0) then Network.StageScene_Continue:FireServer(); state.nextScene = now + 2 end
            state.status = "Continuing raid scene"
            return
        end
        fight(root)
        return
    end
    if mode ~= "overworld" then state.status = "Waiting for the current activity to finish"; return end
    if state.editingTeams then
        if state.farmingWhileCapped then stopRefillFarming() end
        state.status="Editing teams · close Teams to resume"
        return
    end
    if config.OneRaidFarmTest then
        if state.oneRaidEntered then
            if not state.privateServerPrompted then
                local message, requested = requestTestRejoin()
                note(message)
                if overlay then overlay:showPrivateServerLink(message) end
                if requested then
                    state.status = message
                    return
                end
            end
            farmBetweenRaids(root, now, nil, items)
            return
        end
        if not state.testInviteReady then
            local link = invite.load()
            state.testInviteReady = privateServerLink.launchParams(link) ~= nil
            if not state.testInviteReady then
                state.status = "One raid test · waiting for a private server invite"
                local message = "Save a full game invite with privateServerLinkCode to start this test."
                if not state.testInvitePrompted then
                    state.testInvitePrompted = true
                    if overlay then overlay:showPrivateServerLink(message) end
                    warn("Nightfall: " .. message)
                end
                return
            end
        end
    end
    local serverNow = workspace:GetServerTimeNow()
    local cap, refillAt = raidCapRemaining(serverNow)
    local waiting = raidCooldown(nil, serverNow, cap)
    if waiting > 0 then
        if oneRaidTest then
            state.status = "One raid test · waiting for the raid allowance"
            state.raidCapDisplay = "Raid allowance refills in " .. Session.duration(waiting)
        else
            local message, requested
            if cap > 0 then message, requested = invite.rejoinWhenCapped(refillAt) end
            if message then
                note(message)
                if requested then
                    stopRefillFarming()
                    state.status = message
                    return
                end
                if overlay then overlay:showPrivateServerLink(message) end
            end
            farmBetweenRaids(root, now, waiting, items, cap > 0)
        end
        return
    end
    if state.farmingWhileCapped then
        session:trackFarmCurrencies(items, now)
        stopRefillFarming()
        Network.RetreatUnits:FireServer()
    end
    local raidSlot=savedTeams:role("raid")
    if raidSlot > 0 then
        local team, reason = loadTeam(raidSlot)
        if not team then state.status = reason; return end
        if not Lineup.same(team,equipped()) then
            perform("raid-team","Equipping raid team",function() return switchTeam(team) end)
            return
        end
    end

    local plan, reason = selectRaid()
    if not plan then state.status = reason; return end
    local chosen = plan.gamemodeData
    if buyKeyIfAvailable(chosen.baseId) then return end
    state.raidName = Raid.getBase(chosen.baseId).displayName .. " · tier " .. chosen.tier
    state.tier = chosen.tier
    local lobby = F.peek(Lobby.CurrentLobby)
    if not lobby or lobby.gamemodeId ~= "raid" or lobby.gamemodeData.baseId ~= chosen.baseId or lobby.gamemodeData.tier ~= chosen.tier then
        if lobby and lobby.leaderUserId ~= player.UserId then state.status = "Waiting for the lobby leader"; return end
        perform("select-raid", "Selecting " .. state.raidName, function() Lobby.SetChosenChallenge(chosen.baseId, chosen.tier); return true end)
        return
    end
    if lobby.state ~= "selecting" then state.status = "Raid lobby is starting"; return end
    local ready = F.peek(Lobby.ReadyStatus)
    if not ready then state.status = "Waiting for raid readiness"; return end
    if ready.why_not and ready.why_not ~= "" then
        state.departureAt = nil
        state.status = text(ready.why_not)
        return
    end
    if now >= (state.departureAt or 0) then
        state.status = "Entering " .. state.raidName
        state.baseline = table.clone(read("Items"))
        checkpoint(true)
        note(state.status)
        local sent = Transition.Depart({
            kind = "start",
            destination = { gamemodeId = "raid", activityId = Destination.activityOf("raid", lobby.gamemodeData), userIds = lobby.memberUserIds },
            send = function(ticket)
                if state.stopped then return end
                state.pendingRaidStart = {at = workspace:GetServerTimeNow(), fromRunId = state.cooldownRunId}
                checkpoint(true)
                Lobby.SetReady(true, ticket)
            end,
        })
        state.departureAt = now + (sent and 12 or 3)
    end
end

function state.snapshot()
    local elapsed = os.clock() - session.startedAt
    local cooldown = raidCooldown(state.mode=="raid" and state.result or nil, workspace:GetServerTimeNow())
    return { version=state.version, mobileSafe=mobileSafe, idleWarning=state.idleWarning, idleSeconds=idle.seconds, idleMethod=idle.method, raidCooldownSeconds=cooldown, overlayError=state.overlayError, performanceError=state.performanceError, status = state.status, detail = state.detail, lastAction = state.lastAction, gameVisible = state.gameVisible, raidsCompleted = session.completed, rewards = table.clone(session.rewards), rates = Session.rates(session.rewards, elapsed), runtimeSeconds = elapsed, webhook = state.webhookStatus, performance=state.performanceNote, fpsCap=performance and performance.appliedFPS, stopped = state.stopped }
end
task.spawn(function()
    local failures, nextOverlay, nextCheckpoint = 0, 0, 0
    while not state.stopped do
        if type(environment.Config) == "table" and environment.Config.Enabled == false then state.stop("Disabled in Config"); break end
        local now = os.clock()
        if now>=nextCheckpoint then checkpoint(true); nextCheckpoint=now+2 end
        delivery:tick(now)
        if now >= state.nextAction then
            local ok, message = xpcall(function() step(now) end, debug.traceback)
            if ok then failures = 0 else
                session:stopFarmTracking()
                failures += 1
                state.status = "Recovering from an error"
                state.lastError = tostring(message)
                state.nextAction = now + math.min(30, 2 ^ failures)
                if failures >= 5 then state.stop("Stopped after repeated errors"); warn("Nightfall runner stopped. Inspect getgenv().NightfallRunner.lastError"); break end
            end
        end
        if overlay and now >= nextOverlay then
            local ok,message=pcall(function()
                if overlay:isVisible() then
                    local serverNow=workspace:GetServerTimeNow()
                    state.regularRefill=Cycle.refillStats(Raid,read("RaidAllowance"),serverNow)
                    state.holidayRefill=Cycle.refillStats(Raid,eventAllowance(),serverNow,"christmas")
                    overlay:update(state,session,Session.duration(now-session.startedAt))
                end
            end)
            if not ok then
                discardOverlay(message)
                checkpoint(true)
            end
            nextOverlay = now + 1 - workspace:GetServerTimeNow()%1
        end
        local finishing = state.finishedAt and now-state.finishedAt<10
        task.wait(finishing and 0.1 or 0.35)
    end
end)
return state
