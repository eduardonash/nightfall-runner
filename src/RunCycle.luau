local Cycle={}

function Cycle.action(config,status)
    return config.AutoRetry and (status=="victory" or config.RaidTier~="Auto") and "retry" or "lobby"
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
end

return Cycle
