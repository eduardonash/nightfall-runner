local Delivery = require("../src/Delivery")
local state = { stopped = false, webhookStatus = "" }
local describe = function() return "Gold × 10" end
local duration = function() return "00:01:00" end
local queue = Delivery.new(state, "https://discord.com/api/webhooks/1/fixture", function() error("This fixture must not send HTTP") end, {}, describe, duration)
local event = { runId = "run-1", clearSeconds = 60, completed = 1, elapsedSeconds = 60, drops = {}, totals = {} }
queue:enqueue(event, "Marines")
queue:enqueue(event, "Marines")
assert(#queue.queue == 1)
local saved = queue:checkpoint()
local restored = Delivery.new(state, "https://discord.com/api/webhooks/1/fixture", function() end, {}, describe, duration)
restored:restore(saved)
restored:enqueue(event, "Marines")
assert(#restored.queue == 1)
assert(restored.queue[1].payload.embeds[1].title == "Raid completed · Marines")
assert(#restored.queue[1].payload.allowed_mentions.parse == 0)
restored.inFlight = table.remove(restored.queue, 1)
assert(#restored:checkpoint().queue == 1)
local Session=require("../src/Session")
local gets=0
local resourceOptions={rates=Session.rates,number=Session.number,info=function(key)
    return key, key=="item/gold" and "rbxassetid://123" or nil
end}
local png="\137PNG\r\n\26\n\0\255fixture"
local http={JSONDecode=function()return {data={{targetId=123,state="Completed",imageUrl="https://tr.rbxcdn.com/fixture.png"}}}end,
    JSONEncode=function()return "fixture-json"end}
local rich=Delivery.new(state,"https://discord.com/api/webhooks/1/fixture",function(args)
    assert(args.Method=="GET")
    gets+=1
    return {StatusCode=200,Body=args.Url:find("thumbnails.roblox.com",1,true) and "fixture" or png}
end,http,describe,duration,resourceOptions)
local totals={["item/gold"]=1000,["item/gems"]=20,["item/raid_medal"]=5}
for i=1,15 do totals["item/material"..i]=i end
rich:enqueue({runId="rich",clearSeconds=60,completed=1,elapsedSeconds=1800,drops={["item/gold"]=1000},totals=totals},"Marines")
local pending=rich.queue[1]
assert(#pending.payload.embeds==10)
assert(pending.payload.embeds[1].fields[6].name=="Approximate gains per hour")
assert(pending.payload.embeds[2].description:find("2,000",1,true))
rich:resolveIcons(pending)
assert(pending.payload.embeds[2].author.icon_url=="attachment://resource_123.png")
rich:resolveIcons(pending)
assert(gets==2)
local checkpoint=rich:checkpoint()
assert(checkpoint.iconCache["123"]=="https://tr.rbxcdn.com/fixture.png")
local count=0
for _,embed in ipairs(pending.payload.embeds)do
    count+=#(embed.title or "")+#(embed.description or "")+(embed.author and #embed.author.name or 0)+(embed.footer and #embed.footer.text or 0)
    for _,field in ipairs(embed.fields or {})do assert(#field.value<=1024);count+=#field.name+#field.value end
end
assert(count<=6000)
local failing=Delivery.new(state,"https://discord.com/api/webhooks/1/fixture",function()error("thumbnail unavailable")end,http,describe,duration,resourceOptions)
failing:enqueue({runId="missing-icon",clearSeconds=1,completed=1,elapsedSeconds=1,drops={},totals={["item/gold"]=1}},"Marines")
failing:resolveIcons(failing.queue[1])
assert(failing.queue[1].payload.embeds[2].author.icon_url==nil)
local mime,body,attached=rich:requestBody(pending)
assert(mime:match("^multipart/form%-data; boundary="))
assert(attached==1 and #pending.payload.attachments==1)
assert(pending.payload.attachments[1].id==0 and pending.payload.attachments[1].filename=="resource_123.png")
assert(body:find('name="payload_json"',1,true) and body:find('name="files[0]"',1,true))
assert(body:find(png,1,true) and body:find("Content-Type: image/png",1,true))
assert(checkpoint.imageCache==nil)
local resumed=Delivery.new(state,"https://discord.com/api/webhooks/1/fixture",function(args)
    assert(args.Url=="https://tr.rbxcdn.com/fixture.png")
    return {StatusCode=200,Body=png}
end,http,describe,duration,resourceOptions)
resumed:restore(checkpoint)
local _,_,restoredFiles=resumed:requestBody(resumed.queue[1])
assert(restoredFiles==1)
local invalid=Delivery.new(state,"https://discord.com/api/webhooks/1/fixture",function()return {StatusCode=200,Body="<html>blocked</html>"}end,http,describe,duration,resourceOptions)
invalid:restore(checkpoint)
local jsonMime,_,invalidFiles=invalid:requestBody(invalid.queue[1])
assert(jsonMime=="application/json" and invalidFiles==0 and invalid.queue[1].payload.attachments==nil)
assert(invalid.queue[1].payload.embeds[2].author.icon_url==nil)
print("22 delivery checks passed")
