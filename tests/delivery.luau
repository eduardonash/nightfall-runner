local Delivery=require("../src/Delivery")
local Journal=require("../src/SendJournal")
local Session=require("../src/Session")
local records={}
local function copy(source)
    local result={}
    for key,value in pairs(source)do result[key]=table.clone(value)end
    return result
end
local journal=Journal.new(function()return copy(records)end,function(value)records=copy(value);return true end)
local event={runId="run-1",clearSeconds=60,completed=1,elapsedSeconds=1800,
    drops={["item/gold"]=1000,["item/gems"]=20,["item/raid_medal"]=5},
    totals={["item/gold"]=1000,["item/gems"]=20,["item/raid_medal"]=5}}
local names={["item/gold"]="Gold",["item/gems"]="Gems",["item/raid_medal"]="Raid Medals"}
local options={rates=Session.rates,number=Session.number,info=function(key)return names[key] or key end,
    emojis={gold="<:gold:123456789012345678>",gems="bad emoji",raid_medal="<a:medals:987654321098765432>"}}
local http={JSONEncode=function()return "fixture-json"end,JSONDecode=function()return {retry_after=1}end}
local function make(request,sendJournal,destination)
    local state={stopped=false,webhookStatus="",version="0.6.0"}
    local delivery=Delivery.new(state,"https://discord.com/api/webhooks/"..(destination or "1").."/fixture",request,http,
        function()return "fallback"end,Session.duration,options,{journal=sendJournal or journal})
    return delivery,state
end
local calls=0
local inFlightCheckpoint
local queue
queue=make(function(args)
    calls+=1
    assert(records["1/run-1"].status=="sending")
    assert(args.Url:match("%?wait=true$"))
    inFlightCheckpoint=queue:checkpoint()
    return {StatusCode=200,Body="{}"}
end)
queue:enqueue(event,"Marines")
queue:enqueue(event,"Marines")
assert(#queue.queue==1)
local item=table.remove(queue.queue,1)
queue.inFlight=item
local embeds=item.payload.embeds
assert(#embeds==1 and #embeds[1].fields==3)
assert(embeds[1].title=="Marines" and embeds[1].description=="Cleared in **00:01:00** · Raid **#1** · Session **00:30:00**")
local fields=embeds[1].fields
assert(fields[1].name=="<:gold:123456789012345678> Gold")
assert(fields[1].value=="**+1,000** this raid · 1,000 total · ~2,000/hr")
assert(fields[2].name=="💎 Gems" and fields[2].value=="**+20** this raid · 20 total · ~40/hr")
assert(fields[3].name=="<a:medals:987654321098765432> Raid Medals")
assert(embeds[1].footer.text:find("v0.6.0",1,true))
queue:send(item)
assert(calls==1 and records["1/run-1"].status=="delivered")
local resumed=make(function()calls+=1;error("Duplicate POST")end)
resumed:restore(inFlightCheckpoint)
resumed:send(table.remove(resumed.queue,1))
assert(calls==1)
local manual=make(function()calls+=1;error("Manual restart duplicate")end)
manual:enqueue(event,"Marines")
manual:send(table.remove(manual.queue,1))
assert(calls==1)

-- Lost acknowledgement after Discord may have accepted the message: do not replay.
local lostEvent=table.clone(event);lostEvent.runId="lost"
local lostCalls=0
local lost,lostState=make(function()lostCalls+=1;error("network timeout")end)
lost:enqueue(lostEvent,"Marines")
lost:send(table.remove(lost.queue,1))
assert(records["1/lost"].status=="uncertain" and #lost.queue==0)
local lostResume=make(function()lostCalls+=1;error("Uncertain replay")end)
lostResume:enqueue(lostEvent,"Marines")
lostResume:send(table.remove(lostResume.queue,1))
assert(lostCalls==1 and lostState.webhookStatus:find("unconfirmed",1,true))

-- A crash after POST but before the response is processed leaves a durable reservation.
local crashEvent=table.clone(event);crashEvent.runId="crash"
local crashing,crashState
local crashCalls=0
crashing,crashState=make(function()crashCalls+=1;crashState.stopped=true;return {StatusCode=200}end)
crashing:enqueue(crashEvent,"Marines")
crashing:send(table.remove(crashing.queue,1))
assert(records["1/crash"].status=="sending")
local crashResume=make(function()crashCalls+=1;error("Crash replay")end)
crashResume:enqueue(crashEvent,"Marines")
crashResume:send(table.remove(crashResume.queue,1))
assert(crashCalls==1)

-- Only explicit rate-limit rejection is retried.
local limitedEvent=table.clone(event);limitedEvent.runId="limited"
local limitedCalls=0
local limited=make(function()
    limitedCalls+=1
    return {StatusCode=limitedCalls==1 and 429 or 200,Body="fixture"}
end)
limited:enqueue(limitedEvent,"Marines")
limited:send(table.remove(limited.queue,1))
assert(#limited.queue==1 and records["1/limited"]==nil)
limited:send(table.remove(limited.queue,1))
assert(limitedCalls==2 and records["1/limited"].status=="delivered")
local failing=Journal.new(function()return {}end,function()return false end)
local storageCalls=0
local paused,pausedState=make(function()storageCalls+=1 end,failing)
paused:enqueue(event,"Marines")
paused:send(table.remove(paused.queue,1))
assert(storageCalls==0 and #paused.queue==1 and pausedState.webhookStatus:find("unavailable",1,true))
local other=make(function()calls+=1;return {StatusCode=200}end,nil,"2")
other:enqueue(event,"Marines")
other:send(table.remove(other.queue,1))
assert(calls==2)
local legacy=make(function()error("Unidentifiable old report must not be sent")end)
legacy:restore({queue={{attempts=0,payload={embeds={{title="Old report"}}}}},seen={}})
assert(#legacy.queue==0)
local many=table.clone(event)
many.runId="many"
many.drops={["item/gold"]=500}
many.totals={["item/gems"]=200}
for i=1,27 do many.totals[string.format("item/resource_%02d",i)]=1 end
local compact=make(function()error("Layout fixture must never send")end)
compact:enqueue(many,"Marines")
local compactFields=compact.queue[1].payload.embeds[1].fields
assert(compactFields[1].value=="**+500** this raid · 0 total · ~0/hr")
assert(compactFields[2].value=="**+0** this raid · 200 total · ~400/hr")
assert(#compactFields==25 and compactFields[25].value=="5 more resource types")
print("Compact webhook layout, custom emoji and fallback, deduplication, crash, timeout, restart and rate-limit checks passed")
