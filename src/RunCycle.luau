local Cycle={}
local RAID_COOLDOWN = 4 * 60
local MAX_START_DELAY = 60

function Cycle.cooldownUntil(snapshot, now, requestedAt)
    local startedAt = snapshot.startedAtServerTime
    if type(startedAt) ~= "number" or startedAt <= 0 then
        local elapsed = snapshot.clearTimeSeconds
        startedAt = type(elapsed) == "number" and elapsed > 0 and now - elapsed or nil
    end
    -- Use the departure time only when it is close enough to belong to this run.
    if type(requestedAt) == "number" and requestedAt > 0 and requestedAt <= now
        and requestedAt >= (startedAt or now) - MAX_START_DELAY then
        startedAt = math.min(startedAt or requestedAt, requestedAt)
    end
    return startedAt and startedAt + RAID_COOLDOWN
end

function Cycle.observeRaid(state, snapshot, now)
    local runId = snapshot.runId
    if runId == nil or state.cooldownRunId == runId then return end
    local pending = state.pendingRaidStart
    if pending and pending.fromRunId == runId then return end
    local deadline = Cycle.cooldownUntil(snapshot, now, pending and pending.at)
    if deadline then
        state.nextRaidAt, state.cooldownRunId = deadline, runId
        state.pendingRaidStart = nil
    end
end

function Cycle.cooldownRemaining(untilTime, now)
    return type(untilTime) == "number" and math.max(0, math.ceil(untilTime - now)) or 0
end

function Cycle.allowanceLeft(raid, allowance, now, base)
    if raid.allowanceWins then return raid.allowanceLeft(base,allowance,math.floor(now)) end
    if type(raid.allowanceLeft) == "function" and type(allowance) == "table" then
        return raid.allowanceLeft(allowance, math.floor(now))
    end
end

-- Refill time is independent of whether the player can enter right now.
function Cycle.refillStats(raid, allowance, now, base)
    now=math.floor(now)
    local cap=raid.allowanceWins and raid.allowanceWins(base) or (not base and raid.ALLOWANCE_WINS or nil)
    if not cap then return nil end
    local seconds
    if type(raid.allowanceRefillIn)=="function" then
        local ok,value=pcall(raid.allowanceRefillIn,base,now)
        if ok and type(value)=="number" then seconds=math.max(0,math.ceil(value)) end
    elseif not base and (raid.ALLOWANCE_PERIOD_SECONDS or 0)>0 then
        local period=raid.ALLOWANCE_PERIOD_SECONDS
        seconds=period-now%period
    end
    return {left=Cycle.allowanceLeft(raid,allowance,now,base),cap=cap,seconds=seconds}
end

function Cycle.allowanceWait(raid, allowance, now, base)
    if raid.allowanceWins and raid.allowanceWait then
        local seconds=raid.allowanceWait(base,allowance,math.floor(now))
        if seconds>0 then return seconds,math.floor(now)+seconds end
        return 0
    end
    local period = raid.ALLOWANCE_PERIOD_SECONDS
    if type(period) ~= "number" or period <= 0 or Cycle.allowanceLeft(raid, allowance, now) ~= 0 then
        return 0
    end
    local refillAt = (math.floor(now / period) + 1) * period
    return Cycle.cooldownRemaining(refillAt, now), refillAt
end

function Cycle.raidCooldown(endsAt, estimatedEndsAt, serverNow, startedAt)
    -- The raid place can carry over the previous deadline until results arrive.
    local earliest = type(estimatedEndsAt) == "number" and estimatedEndsAt - RAID_COOLDOWN or startedAt
    if type(endsAt) == "number" and endsAt >= 0 and endsAt < math.huge
        and (type(earliest) ~= "number" or endsAt >= earliest) then
        return Cycle.cooldownRemaining(endsAt, serverNow), false
    end
    return Cycle.cooldownRemaining(estimatedEndsAt, serverNow), true
end

-- A result deadline survives the teleport. The old four-minute estimate
-- must never create a wait on servers with an hourly allowance.
function Cycle.entryWait(now, cap, endsAt, snapshot, legacyEstimate)
    -- The results countdown belongs to the current retry vote only.
    local continueAt = snapshot and snapshot.continueReadyAt
    local wait = math.max(cap, Cycle.cooldownRemaining(endsAt, now), Cycle.cooldownRemaining(continueAt, now))
    if wait > 0 or legacyEstimate == nil then return wait, false end
    return Cycle.raidCooldown(endsAt, legacyEstimate, now)
end

function Cycle.matchesPriority(config,id,selectRaid)
    if config.HolidayOnly then return id=="christmas" end
    local ranked = config.TargetRaid:lower():gsub("[%W_]","")=="auto" and #config.RaidPriority>0
    if not ranked and not config.PreferHoliday then return true end
    local plan = selectRaid()
    return plan ~= nil and plan.gamemodeData.baseId==id
end

function Cycle.action(config, status)
    if config.OneRaidFarmTest then return "lobby" end
    if not config.AutoRetry or (status ~= "victory" and config.RaidTier == "Auto") then return "lobby" end
    return "retry"
end

function Cycle.retryState(requestedAt,now,failed)
    if not requestedAt then return "request" end
    return (failed or now-requestedAt>=30) and "fallback" or "wait"
end

function Cycle.prepareRetry(state,balances,now)
    state.pendingRetryBaseline=table.clone(balances)
    state.baseline=state.pendingRetryBaseline
    state.retryRequestedAt=now
    state.retryPromptClicked=nil
    state.retryConfirmed=nil
    state.nextRetryConfirmationAt=nil
end

function Cycle.settleRemaining(state,now)
    local ready = state.finishedAt + 2
    if state.lastChestAt then ready = math.max(ready,state.lastChestAt+0.6) end
    return math.max(0,ready-now)
end

function Cycle.reset(state,balances)
    state.lastChestAt=nil
    state.baseline=state.pendingRetryBaseline or (type(balances)=="table" and table.clone(balances) or nil)
    state.pendingRetryBaseline=nil
    state.result,state.resultRun,state.finishedAt,state.activeRunId=nil,nil,nil,nil
    state.chests={}
    state.cardVote,state.cardDecision,state.nextReady,state.departureAt=nil,nil,nil,nil
    state.nextReturn,state.nextOrder,state.reportWaitUntil=nil,nil,nil
    state.retryRequestedAt,state.retryFailed,state.retryThread=nil,nil,nil
    state.returnThread=nil
    state.retryPromptClicked,state.retryConfirmed,state.nextRetryConfirmationAt=nil,nil,nil
end

return Cycle
