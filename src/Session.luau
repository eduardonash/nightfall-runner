local Session = {}

function Session.enemyPriority(id, definition, boss)
    local name = tostring(id or "") .. " " .. tostring(definition and definition.displayName or "")
    if name:lower():gsub("[%W_]", ""):find("evilsanta", 1, true) then return 4 end
    if boss then return 3 end
    if definition and (definition.ranged == true or definition.class == "Ranged") then return 2 end
    return 1
end

function Session.holidayWins(label)
    if type(label) ~= "string" then return nil end
    local remaining, total = label:match("^%s*(%d+)%s*/%s*(%d+)%s*$")
    if remaining and tonumber(total)>0 and tonumber(remaining)<=tonumber(total) then
        return tonumber(remaining), tonumber(total)
    end
end

function Session.raidOrder(offers, getBase, target, preferHoliday, eventWins, regularCapped, preferences, holidayOnly)
    if holidayOnly then
        target,preferHoliday,regularCapped="christmas",true,true
    end
    local function normalize(value)
        return (value:lower():gsub("[%W_]", ""))
    end
    local desired = normalize(target)
    local ranked = desired=="auto" and preferences and #preferences>0
    local buckets={}
    if ranked then
        for i=1,#preferences do buckets[i]={} end
    end
    local priority, regular = {}, {}
    local present = false
    for _, pair in ipairs(offers) do
        local id = normalize(pair.baseId)
        local name = normalize(getBase(pair.baseId).displayName)
        local holiday = id == "christmas" or id:find("holiday", 1, true) or name:find("holiday", 1, true)
        if holiday and eventWins == 0 or not holiday and regularCapped then continue end
        if ranked then
            local bucket=regular
            for index,label in ipairs(preferences) do
                local key=normalize(label)
                if key==id or key==name or holiday and (key=="holiday" or key=="holidayraid" or key=="christmas") then
                    bucket=buckets[index]
                    break
                end
            end
            table.insert(bucket,pair)
            if holiday then present=true end
        elseif holiday and (preferHoliday or desired == id or desired == name or desired=="holiday" or desired=="holidayraid" or desired=="christmas") then
            present = true
            table.insert(priority, pair)
        elseif desired == "auto" or desired == id or desired == name then
            table.insert(regular, pair)
        end
    end
    for _,bucket in ipairs(buckets) do
        for _,pair in ipairs(bucket) do table.insert(priority,pair) end
    end
    local count = #priority
    for _, pair in ipairs(regular) do table.insert(priority, pair) end
    return priority, count, present
end
-- Check the locked pack first. Only rank the world when it has cleared.
function Session.pickFarmPack(groups,locked,countLiving,distanceTo,skip)
    local current=locked and groups[locked]
    if current and locked~=skip and current.centroid then
        local count=countLiving(locked,current)
        if count>0 then return locked,count,distanceTo(current.centroid) end
    end
    local best,size,distance=nil,0,math.huge
    for id,group in pairs(groups) do
        if id==skip or not group.centroid or #group.members<size then continue end
        local count=countLiving(id,group)
        if count==0 or count<size then continue end
        local delta=distanceTo(group.centroid)
        if count>size or delta<distance or (delta==distance and id<best) then
            best,size,distance=id,count,delta
        end
    end
    return best,size,distance
end

local farmCurrencies = { "gold", "gems", "raid_medal" }

function Session.rates(rewards, elapsedSeconds, buffer)
    local result = buffer or {}
    if buffer then table.clear(result) end
    local scale = elapsedSeconds > 0 and 3600 / elapsedSeconds or 0
    for key, value in pairs(rewards) do result[key] = math.max(0, value) * scale end
    return result
end

function Session.number(value)
    return string.format("%.0f", value):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

function Session.inventoryGains(baseline, balances)
    local gained = {}
    -- A missing snapshot means unknown, not an empty inventory.
    if type(baseline) ~= "table" or type(balances) ~= "table" then return gained end
    for id, balance in pairs(balances) do
        local before = baseline[id] or 0
        if type(balance) == "number" and type(before) == "number" and balance > before then
            gained[id] = balance - before
        end
    end
    return gained
end

function Session.duration(seconds)
    seconds = math.max(0, math.floor(seconds))
    return string.format("%02d:%02d:%02d", seconds // 3600, seconds // 60 % 60, seconds % 60)
end

function Session.selectTier(baseId, maximum, weakestLevel, enemyLevel, playable, requested)
    if type(requested) == "number" then
        return requested >= 0 and requested % 1 == 0 and playable(requested) and requested or nil
    end
    for tier = maximum, 0, -1 do
        if playable(tier) and enemyLevel(baseId, tier) <= weakestLevel then return tier end
    end
    return nil
end

function Session.new(now)
    local self = { startedAt = now, completed = 0, rewards = {}, seen = {}, farmRewards = {}, farmSeconds = 0 }

    function self:trackFarmCurrencies(items, now)
        local previous = self.farmBalances
        local current = previous or {}
        for _, id in ipairs(farmCurrencies) do
            local balance = items[id] or 0
            if type(balance) == "number" then
                local before = current[id]
                current[id] = balance
                if before and balance > before then
                    local key = "item/" .. id
                    self.farmRewards[key] = (self.farmRewards[key] or 0) + balance - before
                end
            end
        end
        if self.farmSampleAt then self.farmSeconds += math.max(0, now - self.farmSampleAt) end
        self.farmBalances, self.farmSampleAt = current, now
    end

    function self:stopFarmTracking()
        self.farmBalances, self.farmSampleAt = nil, nil
    end

    function self:record(snapshot, now, serverNow, observed)
        if snapshot.gamemodeId ~= "raid" or snapshot.status ~= "victory" or snapshot.runId == nil then return nil end
        local runKey = tostring(snapshot.runId)
        if self.seen[runKey] then return nil end
        self.seen[runKey] = true
        self.completed += 1
        local drops = {}
        for _, reward in ipairs(snapshot.rewards or {}) do
            if type(reward.amount) == "number" and reward.amount > 0 then
                local key = reward.kind == "Item" and "item/" .. tostring(reward.itemId) or "reward/" .. tostring(reward.kind)
                drops[key] = (drops[key] or 0) + reward.amount
            end
        end
        for id, amount in pairs(observed or {}) do
            if type(amount) == "number" and amount > 0 then
                local key = "item/" .. id
                drops[key] = math.max(drops[key] or 0, amount)
            end
        end
        for key, amount in pairs(drops) do self.rewards[key] = (self.rewards[key] or 0) + amount end
        return {
            runId = tostring(snapshot.runId),
            activityId = snapshot.activityId,
            clearSeconds = snapshot.clearTimeSeconds or (serverNow and snapshot.startedAtServerTime and math.max(0, serverNow - snapshot.startedAtServerTime)) or 0,
            drops = drops,
            completed = self.completed,
            totals = table.clone(self.rewards),
            elapsedSeconds = now - self.startedAt,
        }
    end

    return self
end

return Session
