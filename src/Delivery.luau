local Delivery = {}

function Delivery.new(state, url, requestFunction, http, describe, duration, resources)
    local self = { queue = {}, busy = false, nextAt = 0, seen = {}, iconCache = {}, imageCache = {} }
    local valid = url == "" or url:match("^https://discord%.com/api/webhooks/%d+/[%w_-]+$") or url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_-]+$")
    if not valid then state.webhookStatus = "Webhook URL is invalid" end
    if url ~= "" and type(requestFunction) ~= "function" then state.webhookStatus = "Executor HTTP requests unavailable" end
    function self:checkpoint()
        local pending = {}
        if self.inFlight then table.insert(pending, self.inFlight) end
        for _, item in ipairs(self.queue) do table.insert(pending, item) end
        return { queue = pending, seen = self.seen, iconCache = self.iconCache }
    end
    function self:restore(saved)
        self.queue = type(saved.queue)=="table" and saved.queue or {}
        self.seen = type(saved.seen)=="table" and saved.seen or {}
        self.iconCache = type(saved.iconCache)=="table" and saved.iconCache or {}
    end

    function self:enqueue(event, name)
        if url == "" or not valid or type(requestFunction) ~= "function" or self.seen[event.runId] then return end
        if #self.queue >= 20 then state.webhookStatus = "Webhook queue full"; return end
        self.seen[event.runId] = true
        local item = {
            attempts = 0,
            icons = {},
            payload = {
                allowed_mentions = { parse = {} },
                embeds = {{
                    title = "Raid completed · " .. name,
                    color = 16748312,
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
                if index>9 then break end -- Discord permits ten embeds including the summary.
                local label,icon=resources.info(key)
                local embed = {
                    author={name=label:sub(1,80)}, color=16748312,
                    description=string.format("This raid: **%s**\nSession: **%s**\nApprox. per hour: **%s**",
                        resources.number(event.drops[key] or 0), resources.number(event.totals[key]), resources.number(rates[key] or 0)),
                }
                table.insert(item.payload.embeds,embed)
                local assetId=type(icon)=="string" and icon:match("^rbxassetid://(%d+)$")
                if assetId then item.icons[tostring(#item.payload.embeds)] = assetId end
            end
        end
        table.insert(self.queue,item)
    end

    function self:resolveIcons(item)
        local ids,unique = {},{}
        for _,id in pairs(item.icons or {}) do
            if not self.iconCache[id] and not unique[id] then
                table.insert(ids,id); unique[id]=true
            end
        end
        if #ids>0 then
            local ok,response = pcall(requestFunction, {
                Url="https://thumbnails.roblox.com/v1/assets?assetIds=" .. table.concat(ids,",") .. "&size=150x150&format=Png&isCircular=false",
                Method="GET",
            })
            if ok and type(response)=="table" and tonumber(response.StatusCode)==200 then
                local decoded,body=pcall(http.JSONDecode,http,response.Body or "")
                if decoded and type(body)=="table" and type(body.data)=="table" then
                    for _,entry in ipairs(body.data) do
                        if entry.state=="Completed" and type(entry.imageUrl)=="string" and entry.imageUrl:match("^https://") then
                            self.iconCache[tostring(entry.targetId)] = entry.imageUrl
                        end
                    end
                end
            end
        end
        local files,byAsset = {},{}
        for index,id in pairs(item.icons or {}) do
            local embed = item.payload.embeds[tonumber(index)]
            if embed and embed.author then
                -- Discard old CDN URLs and attachment references restored from checkpoints.
                embed.author.icon_url=nil
                if not self.imageCache[id] and self.iconCache[id] then
                    local ok,response=pcall(requestFunction,{Url=self.iconCache[id],Method="GET"})
                    local body=ok and type(response)=="table" and response.Body
                    if ok and type(response)=="table" and tonumber(response.StatusCode)==200 and type(body)=="string"
                        and #body<=512000 and body:sub(1,8)=="\137PNG\r\n\26\n" then
                        self.imageCache[id]=body
                    end
                end
                if self.imageCache[id] then
                    local filename="resource_" .. id .. ".png"
                    if not byAsset[id] then
                        table.insert(files,{filename=filename,body=self.imageCache[id]})
                        byAsset[id]=true
                    end
                    embed.author.icon_url="attachment://" .. filename
                end
            end
        end
        return files
    end

    function self:requestBody(item)
        local ok,files=pcall(self.resolveIcons,self,item)
        if not ok then
            files={}
            for _,embed in ipairs(item.payload.embeds) do
                if embed.author then embed.author.icon_url=nil end
            end
        end
        item.payload.attachments=nil
        if #files==0 then return "application/json",http:JSONEncode(item.payload),0 end
        local attachments={}
        for index,file in ipairs(files) do table.insert(attachments,{id=index-1,filename=file.filename}) end
        item.payload.attachments=attachments
        local boundary="NightfallRaid_" .. string.format("%.0f",os.clock()*1000000) .. "_" .. item.attempts
        local parts={"--"..boundary..'\r\nContent-Disposition: form-data; name="payload_json"\r\nContent-Type: application/json\r\n\r\n'..http:JSONEncode(item.payload).."\r\n"}
        for index,file in ipairs(files) do
            table.insert(parts,"--"..boundary..'\r\nContent-Disposition: form-data; name="files['..(index-1)..']"; filename="'..file.filename..'"\r\nContent-Type: image/png\r\n\r\n'..file.body.."\r\n")
        end
        table.insert(parts,"--"..boundary.."--\r\n")
        return "multipart/form-data; boundary="..boundary,table.concat(parts),#files
    end

    function self:tick(now)
        if self.busy or state.stopped or now < self.nextAt or #self.queue == 0 then return end
        local item = table.remove(self.queue, 1)
        self.busy = true
        self.inFlight = item
        task.spawn(function()
            if state.stopped then return end
            local contentType,body,iconCount=self:requestBody(item)
            if state.stopped then return end
            local ok, result = pcall(requestFunction, {
                Url = url .. "?wait=true", Method = "POST", Headers = { ["Content-Type"] = contentType }, Body = body,
            })
            if state.stopped then return end
            self.busy = false
            self.inFlight = nil
            local code = ok and type(result)=="table" and tonumber(result.StatusCode)
            if code and code >= 200 and code < 300 then
                state.webhookStatus = "Webhook delivered"
                state.webhookIconCount = iconCount
                state.webhookConfirmedIcons=nil
                if code==200 and type(result.Body)=="string" then
                    local decoded,message=pcall(http.JSONDecode,http,result.Body)
                    if decoded and type(message)=="table" and type(message.attachments)=="table" then
                        local confirmed=0
                        for _,attachment in ipairs(message.attachments) do
                            if type(attachment.filename)=="string" and attachment.filename:match("^resource_%d+%.png$") then confirmed+=1 end
                        end
                        state.webhookConfirmedIcons=confirmed
                    end
                end
                if iconCount==0 and next(item.icons or {}) then state.webhookStatus="Webhook delivered · icons unavailable" end
                self.nextAt = os.clock() + 1
                return
            end
            item.attempts += 1
            if item.attempts < 3 and (not ok or not code or code == 429 or code and code >= 500) then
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
