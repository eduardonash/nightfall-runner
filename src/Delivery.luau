local Delivery = {}

function Delivery.new(state, url, requestFunction, http, describe, duration)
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
        table.insert(self.queue, {
            attempts = 0,
            payload = {
                allowed_mentions = { parse = {} },
                embeds = {{
                    title = "Raid completed · " .. name,
                    color = 16748312,
                    fields = {
                        { name = "Clear time", value = duration(event.clearSeconds), inline = true },
                        { name = "Raids completed", value = tostring(event.completed), inline = true },
                        { name = "Session runtime", value = duration(event.elapsedSeconds), inline = true },
                        { name = "Drops earned", value = describe(event.drops, 950), inline = false },
                        { name = "Session totals", value = describe(event.totals, 950), inline = false },
                    },
                }},
            },
        })
    end

    function self:tick(now)
        if self.busy or state.stopped or now < self.nextAt or #self.queue == 0 then return end
        local item = table.remove(self.queue, 1)
        self.busy = true
        self.inFlight = item
        task.spawn(function()
            if state.stopped then return end
            local ok, result = pcall(requestFunction, {
                Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = http:JSONEncode(item.payload),
            })
            if state.stopped then return end
            self.busy = false
            self.inFlight = nil
            local code = ok and result.StatusCode
            if code and code >= 200 and code < 300 then
                state.webhookStatus = "Webhook delivered"
                self.nextAt = os.clock() + 1
                return
            end
            item.attempts += 1
            if item.attempts < 3 and (not ok or code == 429 or code and code >= 500) then
                local delay = 2 ^ item.attempts
                if code == 429 then
                    local decoded, body = pcall(http.JSONDecode, http, result.Body or "")
                    if decoded and type(body.retry_after) == "number" then delay = math.clamp(body.retry_after, 1, 300) end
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
