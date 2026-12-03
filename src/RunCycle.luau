local Cycle={}
local RAID_COOLDOWN = 4 * 60

function Cycle.cooldownUntil(snapshot, now)
    local startedAt = snapshot.startedAtServerTime
    if type(startedAt) ~= "number" or startedAt <= 0 then
        local elapsed = snapshot.clearTimeSeconds
        if type(elapsed) ~= "number" or elapsed <= 0 then return nil end
        startedAt = now - elapsed
    end
    return startedAt + RAID_COOLDOWN
end

function Cycle.cooldownRemaining(untilTime, now)
    return type(untilTime) == "number" and math.max(0, math.ceil(untilTime - now)) or 0
end

function Cycle.action(config, status, returningForRetry, estimatedRemaining)
    if not config.AutoRetry or (status ~= "victory" and config.RaidTier == "Auto") then return "lobby" end
    -- The results screen has no verified cooldown-ready field. Use the lobby's native ready state for short clears.
    if returningForRetry or (estimatedRemaining or 0) > 0 then return "lobby_retry" end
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

function Cycle.reset(state,balances)
    state.baseline=state.pendingRetryBaseline or (type(balances)=="table" and table.clone(balances) or nil)
    state.pendingRetryBaseline=nil
    state.result,state.resultRun,state.finishedAt,state.activeRunId=nil,nil,nil,nil
    state.chests={}
    state.cardVote,state.cardDecision,state.nextReady,state.departureAt=nil,nil,nil,nil
    state.nextReturn,state.nextOrder,state.reportWaitUntil=nil,nil,nil
    state.retryRequestedAt,state.retryFailed,state.retryThread=nil,nil,nil
    state.returnThread=nil
    state.retryPromptClicked,state.retryConfirmed,state.nextRetryConfirmationAt=nil,nil,nil
    state.cooldownReturn = nil
end

return Cycle
