local Batch={}

-- Re-read the inventory and nearby chests after every claim. The small
-- chest can supply the key for a chest that was initially unavailable.
function Batch.run(first, findNext, claim, useKeys, clock, pause, cancelled)
    local tried={}
    local current=first
    local deadline=0
    while current do
        if cancelled() then return false,"Cancelled" end
        tried[current.id]=true
        local opened=claim(current)
        deadline=opened and current.free and useKeys and clock()+0.6 or 0
        repeat
            if cancelled() then return false,"Cancelled" end
            current=findNext(tried)
            if current or clock()>=deadline then break end
            pause(0.1)
        until false
    end
    return true
end

return Batch
