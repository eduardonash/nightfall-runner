local Delivery = {}

local coreRewards = {
    ["item/gold"] = {order = 1, icon = "🪙"},
    ["item/gems"] = {order = 2, icon = "💎"},
    ["item/raid_medal"] = {order = 3, icon = "🏅"},
}

local function isCustomEmoji(value)
    return type(value) == "string" and value:match("^<a?:[%w_]+:%d+>$") ~= nil and #value <= 64
end

local function rewardFields(event, resources)
    local keys, seen, fields = {}, {}, {}
    for _, amounts in ipairs({event.drops, event.totals}) do
        for key in pairs(amounts) do
            if not seen[key] then
                table.insert(keys, key)
                seen[key] = true
            end
        end
    end
    table.sort(keys, function(a, b)
        local ap = coreRewards[a] and coreRewards[a].order or 4
        local bp = coreRewards[b] and coreRewards[b].order or 4
        if ap == bp then return a < b end
        return ap < bp
    end)

    local rates = resources.rates(event.totals, event.elapsedSeconds)
    local number = resources.number
    local remaining = 4800
    for index, key in ipairs(keys) do
        local name = resources.info(key)
        local itemId = key:match("^item/(.+)$")
        local emoji = itemId and resources.emojis and resources.emojis[itemId]
        if not isCustomEmoji(emoji) then emoji = coreRewards[key] and coreRewards[key].icon end
        if emoji then name = emoji .. " " .. name end
        local value = string.format("**+%s** this raid · %s total · ~%s/hr",
            number(event.drops[key] or 0), number(event.totals[key] or 0), number(rates[key] or 0))
        if index > 24 or #name > 256 or #name + #value > remaining then
            table.insert(fields, {name = "More rewards", value = string.format("%d more resource types", #keys - index + 1)})
            break
        end
        table.insert(fields, {name = name, value = value})
        remaining -= #name + #value
    end
    return fields
end

function Delivery.new(state, url, requestFunction, http, describe, duration, resources, persistence)
    local self={queue={},busy=false,nextAt=0,seen={}}
    persistence=persistence or {}
    local memory={}
    local journal=persistence.journal or {
        reserve=function(_,key)if memory[key] then return false end;memory[key]=true;return true end,
        finish=function(_,key,status)if status=="retry" then memory[key]=nil end end,
    }
    local destination=url:match("/webhooks/(%d+)/") or "disabled"
    local valid=url=="" or url:match("^https://discord%.com/api/webhooks/%d+/[%w_-]+$") or url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_-]+$")
    if not valid then state.webhookStatus="Webhook URL is invalid" end
    if url~="" and type(requestFunction)~="function" then state.webhookStatus="Executor HTTP requests unavailable" end
    local function changed()
        if persistence.changed then pcall(persistence.changed) end
    end
    function self:checkpoint()
        local pending={}
        if self.inFlight then table.insert(pending,self.inFlight) end
        for _,item in ipairs(self.queue)do table.insert(pending,item)end
        return {version=2,queue=pending,seen=self.seen}
    end
    function self:restore(saved)
        self.seen=type(saved.seen)=="table" and saved.seen or {}
        local queued={}
        for _,item in ipairs(saved.queue or {})do
            -- Old reports have no run identity and cannot be safely replayed.
            if type(item.runId)=="string" and not queued[item.runId] then
                table.insert(self.queue,item);queued[item.runId]=true
            end
        end
    end
    function self:enqueue(event,name)
        local id=tostring(event.runId)
        if url=="" or not valid or type(requestFunction)~="function" or self.seen[id] then return end
        if #self.queue>=20 then state.webhookStatus="Webhook queue full";return end
        self.seen[id]=true
        local fields = resources and rewardFields(event, resources) or {
            {name = "This raid", value = describe(event.drops, 700)},
            {name = "Session rewards", value = describe(event.totals, 700)},
        }
        if #fields == 0 then fields[1] = {name = "Rewards", value = "None recorded"} end
        table.insert(self.queue,{runId=id,attempts=0,payload={allowed_mentions={parse={}},embeds={{
            title = name,
            description = string.format("Cleared in **%s** · Raid **#%d** · Session **%s**",
                duration(event.clearSeconds), event.completed, duration(event.elapsedSeconds)),
            color = 0xC99451,
            fields = fields,
            footer = {text = "Nightfall v" .. (state.version or "dev")},
        }}}})
        changed()
    end
    function self:requestBody(item)
        -- Preserve one embed when resuming a report queued by an earlier version.
        item.payload.embeds={item.payload.embeds[1]}
        item.payload.attachments=nil
        return "application/json",http:JSONEncode(item.payload)
    end
    function self:send(item)
        if state.stopped then return end
        local key=destination.."/"..item.runId
        local ok,reserved=pcall(journal.reserve,journal,key)
        if not ok then
            table.insert(self.queue,1,item)
            state.webhookStatus="Webhook paused: send-record storage unavailable"
            self.busy,self.inFlight,self.nextAt=false,nil,os.clock()+10
            changed();return
        end
        if not reserved then
            state.webhookStatus="Webhook already handled; duplicate skipped"
            self.busy,self.inFlight=false,nil
            changed();return
        end
        -- Reservation is durable before HTTP. A lost response must never cause a replay.
        changed()
        local encoded,contentType,body=pcall(self.requestBody,self,item)
        local sent,response=false,nil
        if encoded then
            sent,response=pcall(requestFunction,{Url=url.."?wait=true",Method="POST",Headers={["Content-Type"]=contentType},Body=body})
        end
        if state.stopped then return end
        local code=sent and type(response)=="table" and tonumber(response.StatusCode)
        local outcome,receipt
        if code and code>=200 and code<300 then
            outcome="delivered"
            state.webhookStatus="Webhook delivered"
            local decoded,message=pcall(http.JSONDecode,http,response.Body or "")
            if decoded and type(message)=="table" and type(message.embeds)=="table" then
                local hasEmoji=false
                for _,embed in ipairs(message.embeds)do
                    for _,field in ipairs(embed.fields or {})do
                        local label = field.name or ""
                        local value = field.value or ""
                        if isCustomEmoji(label:match("^(<[^>]+>)")) then hasEmoji = true end
                        for _, reward in pairs(coreRewards) do
                            if label:find(reward.icon, 1, true) or value:find(reward.icon, 1, true) then hasEmoji = true end
                        end
                    end
                end
                receipt={version=state.version,embeds=#message.embeds,hasEmoji=hasEmoji}
                state.webhookReceipt=receipt
            end
        elseif code==429 and item.attempts<2 then
            outcome="retry"
            item.attempts+=1
            local delay=2^item.attempts
            local decoded,rate=pcall(http.JSONDecode,http,response.Body or "")
            if decoded and type(rate)=="table" and type(rate.retry_after)=="number" then delay=math.clamp(rate.retry_after,1,300)end
            self.nextAt=os.clock()+delay
            state.webhookStatus="Webhook rate limited; retry queued"
        elseif not encoded or code and code>=400 and code<500 then
            outcome="rejected"
            state.webhookStatus="Webhook failed · "..tostring(code or "invalid payload")
        else
            outcome="uncertain"
            state.webhookStatus="Webhook delivery unconfirmed; not resent"
        end
        local saved=pcall(journal.finish,journal,key,outcome,receipt)
        if outcome=="retry" and saved then table.insert(self.queue,1,item)end
        self.busy,self.inFlight=false,nil
        changed()
    end
    function self:tick(now)
        if self.busy or state.stopped or now<self.nextAt or #self.queue==0 then return end
        local item=table.remove(self.queue,1)
        self.busy,self.inFlight=true,item
        task.spawn(function()self:send(item)end)
    end
    return self
end

return Delivery
