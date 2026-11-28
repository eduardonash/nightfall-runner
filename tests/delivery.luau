local Delivery = require("../src/Delivery")
local Session = require("../src/Session")
local state = { stopped=false, webhookStatus="" }
local describe=function()return "Gold × 10"end
local duration=function()return "00:01:00"end
local noHttp=function()error("Payload construction must not make HTTP requests")end
local http={JSONEncode=function()return "fixture-json"end}
local options={rates=Session.rates,number=Session.number,info=function(key)return key,"rbxassetid://123"end}
local url="https://discord.com/api/webhooks/1/fixture"
local event={runId="run-1",clearSeconds=60,completed=1,elapsedSeconds=1800,drops={},totals={}}
local queue=Delivery.new(state,url,noHttp,http,describe,duration)
queue:enqueue(event,"Marines")
queue:enqueue(event,"Marines")
assert(#queue.queue==1)
local restored=Delivery.new(state,url,noHttp,http,describe,duration)
restored:restore(queue:checkpoint())
restored:enqueue(event,"Marines")
assert(#restored.queue==1)
assert(restored.queue[1].payload.embeds[1].title=="Raid completed · Marines")
assert(#restored.queue[1].payload.allowed_mentions.parse==0)
restored.inFlight=table.remove(restored.queue,1)
assert(#restored:checkpoint().queue==1)

local rich=Delivery.new(state,url,noHttp,http,describe,duration,options)
local totals={["item/gold"]=1000,["item/gems"]=20,["item/raid_medal"]=5}
for i=1,15 do totals["item/material"..i]=i end
rich:enqueue({runId="rich",clearSeconds=60,completed=1,elapsedSeconds=1800,drops={["item/gold"]=1000},totals=totals},"Marines")
local item=rich.queue[1]
assert(#item.payload.embeds==10)
assert(item.payload.embeds[1].fields[6].name=="Approximate gains per hour")
assert(item.payload.embeds[2].description:find("2,000",1,true))
assert(item.payload.embeds[2].author.name=="🪙 item/gold")
assert(item.payload.embeds[3].author.name=="💎 item/gems")
assert(item.payload.embeds[4].author.name=="🏅 item/raid_medal")
local mime,body,count=rich:requestBody(item)
assert(mime=="application/json" and body=="fixture-json" and count==9)
assert(item.payload.attachments==nil and item.icons==nil)
local textSize=0
for _,embed in ipairs(item.payload.embeds) do
    assert(not embed.author or embed.author.icon_url==nil)
    textSize+=#(embed.title or "")+#(embed.description or "")+(embed.author and #embed.author.name or 0)+(embed.footer and #embed.footer.text or 0)
    for _,field in ipairs(embed.fields or {})do assert(#field.value<=1024);textSize+=#field.name+#field.value end
end
assert(textSize<=6000)

local legacy={attempts=0,icons={["1"]="118427931217119",["2"]="89926685231657",["3"]="107925201532487"},payload={
    attachments={{id=0,filename="resource_118427931217119.png"}},
    embeds={{author={name="Gold",icon_url="https://tr.rbxcdn.com/placeholder.png"}},
        {author={name="Gems",icon_url="attachment://resource_89926685231657.png"}},
        {author={name="Raid Medals",icon_url="https://tr.rbxcdn.com/placeholder.png"}}},
}}
rich:requestBody(legacy)
assert(legacy.payload.embeds[1].author.name=="🪙 Gold")
assert(legacy.payload.embeds[2].author.name=="💎 Gems")
assert(legacy.payload.embeds[3].author.name=="🏅 Raid Medals")
assert(legacy.payload.attachments==nil and legacy.icons==nil and legacy.emojiVersion==1)
for _,embed in ipairs(legacy.payload.embeds) do assert(embed.author.icon_url==nil) end
rich:requestBody(legacy)
assert(legacy.payload.embeds[1].author.name=="🪙 Gold")
print("Webhook queue, rates, emoji icons and legacy migration checks passed")
