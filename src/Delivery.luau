local Delivery = {}

local function resourceIcon(key)
    if key=="item/gold" then return "🪙" end
    if key=="item/gems" then return "💎" end
    if key=="item/raid_medal" then return "🏅" end
    if key:find("fruit",1,true) then return "🍎" end
    if key:find("key",1,true) then return "🗝️" end
    if key:find("shard",1,true) then return "🔹" end
    if key:find("token",1,true) or key:find("voucher",1,true) then return "🎟️" end
    return "📦"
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
    local function formatRewards(values)
        if not resources then return describe(values,700) end
        local keys,lines,size={},{},0
        for key in pairs(values)do table.insert(keys,key)end
        table.sort(keys)
        for _,key in ipairs(keys)do
            local label=resources.info(key)
            local line=resourceIcon(key).." "..label.." × "..resources.number(values[key])
            if size+#line+1>700 then table.insert(lines,"...");break end
            table.insert(lines,line);size+=#line+1
        end
        return #lines>0 and table.concat(lines,"\n") or "None recorded"
    end
    function self:enqueue(event,name)
        local id=tostring(event.runId)
        if url=="" or not valid or type(requestFunction)~="function" or self.seen[id] then return end
        if #self.queue>=20 then state.webhookStatus="Webhook queue full";return end
        self.seen[id]=true
        local fields={
            {name="Clear time",value=duration(event.clearSeconds),inline=true},
            {name="Raids completed",value=tostring(event.completed),inline=true},
            {name="Session runtime",value=duration(event.elapsedSeconds),inline=true},
            {name="Drops earned",value=formatRewards(event.drops),inline=false},
            {name="Session totals",value=formatRewards(event.totals),inline=false},
        }
        if resources then
            table.insert(fields,{name="Approximate gains per hour",value=formatRewards(resources.rates(event.totals,event.elapsedSeconds)),inline=false})
        end
        table.insert(self.queue,{runId=id,attempts=0,payload={allowed_mentions={parse={}},embeds={{
            title="Raid completed · "..name,color=16748312,fields=fields,
            footer={text="Nightfall v"..(state.version or "dev").." · Hourly estimates include waits and teleports."},
        }}}})
        changed()
    end
    function self:requestBody(item)
        -- Exactly one summary embed, including emojis in the resource text itself.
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
                        if type(field.value)=="string" and (field.value:find("🪙",1,true) or field.value:find("💎",1,true) or field.value:find("🏅",1,true)) then hasEmoji=true end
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
