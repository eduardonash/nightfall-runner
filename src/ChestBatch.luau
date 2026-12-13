local Batch={}

function Batch.keysAllowed(config,baseId)
    return config.UseChestKeys and (not config.PreserveKeysForHoliday or baseId=="christmas")
end

-- Re-read the inventory and nearby chests after every claim. The small
-- chest can supply the key for a chest that was initially unavailable.
function Batch.run(first, findNext, claim, useKeys, clock, pause, cancelled)
    local tried={}
    local current=first
    local deadline=0
    while current do
        if cancelled() then return false,"Cancelled" end
        tried[current.id]=true
        local opened,reason=claim(current)
        if not opened and reason then return false,reason end
        deadline=opened and current.free and useKeys and clock()+0.6 or 0
        repeat
            if cancelled() then return false,"Cancelled" end
            current=findNext(tried)
            local remaining=deadline-clock()
            if current or remaining<=0 then break end
            pause(math.min(0.05,remaining))
        until false
    end
    return true
end

return Batch
