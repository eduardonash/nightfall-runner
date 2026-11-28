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

function Delivery.new(state, url, requestFunction, http, describe, duration, resources)
    local self = { queue = {}, busy = false, nextAt = 0, seen = {} }
    local valid = url == "" or url:match("^https://discord%.com/api/webhooks/%d+/[%w_-]+$") or url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_-]+$")
    if not valid then state.webhookStatus = "Webhook URL is invalid" end
    if url ~= "" and type(requestFunction) ~= "function" then state.webhookStatus = "Executor HTTP requests unavailable" end
    function self:checkpoint()
        local pending = {}
        if self.inFlight then table.insert(pending, self.inFlight) end
        for _, item in ipairs(self.queue) do table.insert(pending, item) end
        return { queue = pending, seen = self.seen }
    end
    function self:restore(saved)
        self.queue = type(saved.queue)=="table" and saved.queue or {}
        self.seen = type(saved.seen)=="table" and saved.seen or {}
    end

    function self:enqueue(event, name)
        if url == "" or not valid or type(requestFunction) ~= "function" or self.seen[event.runId] then return end
        if #self.queue >= 20 then state.webhookStatus = "Webhook queue full"; return end
        self.seen[event.runId] = true
        local item = {
            attempts = 0, emojiVersion = 1,
            payload = {
                allowed_mentions = { parse = {} },
                embeds = {{
                    title = "Raid completed · " .. name, color = 16748312,
                    fields = {
                        { name = "Clear time", value = duration(event.clearSeconds), inline = true },
                        { name = "Raids completed", value = tostring(event.completed), inline = true },
                        { name = "Session runtime", value = duration(event.elapsedSeconds), inline = true },
                        { name = "Drops earned", value = describe(event.drops, 700), inline = false },
                        { name = "Session totals", value = describe(event.totals, 700), inline = false },
                    },
                }},
            },
        }
        if resources then
            local rates = resources.rates(event.totals, event.elapsedSeconds)
            local main = item.payload.embeds[1]
            table.insert(main.fields, { name="Approximate gains per hour", value=describe(rates,700), inline=false })
            main.footer = { text="Session raid gains / elapsed time × 3600. Early estimates vary; includes teleport and waiting time." }
            local priority = { ["item/gold"]=1, ["item/gems"]=2, ["item/raid_medal"]=3 }
            local keys = {}
            for key in pairs(event.totals) do table.insert(keys,key) end
            table.sort(keys, function(a,b)
                local pa,pb=priority[a] or 4,priority[b] or 4
                return pa~=pb and pa<pb or pa==pb and a<b
            end)
            for index,key in ipairs(keys) do
                if index>9 then break end
                local label=resources.info(key)
                table.insert(item.payload.embeds, {
                    author={name=resourceIcon(key).." "..label:sub(1,80)}, color=16748312,
                    description=string.format("This raid: **%s**\nSession: **%s**\nApprox. per hour: **%s**",
                        resources.number(event.drops[key] or 0), resources.number(event.totals[key]), resources.number(rates[key] or 0)),
                })
            end
        end
        table.insert(self.queue,item)
    end

    function self:requestBody(item)
        local count=0
        local legacyIcons={ ["118427931217119"]="🪙", ["89926685231657"]="💎", ["107925201532487"]="🏅" }
        for index,embed in ipairs(item.payload.embeds) do
            if embed.author then
                if not item.emojiVersion then
                    local assetId=item.icons and (item.icons[tostring(index)] or item.icons[index])
                    local icon=legacyIcons[assetId] or "📦"
                    embed.author.name=icon.." "..embed.author.name
                end
                embed.author.icon_url=nil
                count+=1
            end
        end
        -- Repair queued reports from older releases; never restore broken image references.
        item.emojiVersion=1
        item.icons=nil
        item.payload.attachments=nil
        return "application/json",http:JSONEncode(item.payload),count
    end

    function self:tick(now)
        if self.busy or state.stopped or now < self.nextAt or #self.queue == 0 then return end
        local item = table.remove(self.queue, 1)
        self.busy = true
        self.inFlight = item
        task.spawn(function()
            if state.stopped then return end
            local contentType,body=self:requestBody(item)
            local ok, result = pcall(requestFunction, {
                Url = url .. "?wait=true", Method = "POST", Headers = { ["Content-Type"] = contentType }, Body = body,
            })
            if state.stopped then return end
            self.busy = false
            self.inFlight = nil
            local code = ok and type(result)=="table" and tonumber(result.StatusCode)
            if code and code >= 200 and code < 300 then
                state.webhookStatus = "Webhook delivered"
                state.webhookIconMode = "discord-emoji"
                self.nextAt = os.clock() + 1
                return
            end
            item.attempts += 1
            if item.attempts < 3 and (not ok or not code or code == 429 or code and code >= 500) then
                local delay = 2 ^ item.attempts
                if code == 429 then
                    local decoded, response = pcall(http.JSONDecode, http, result.Body or "")
                    if decoded and type(response)=="table" and type(response.retry_after) == "number" then delay = math.clamp(response.retry_after, 1, 300) end
                end
                self.nextAt = os.clock() + delay
                table.insert(self.queue, 1, item)
                state.webhookStatus = "Webhook retry queued"
            else
                state.webhookStatus = "Webhook failed · " .. tostring(code or "request error")
            end
        end)
    end
    return self
end

return Delivery
