from pathlib import Path
import subprocess
import shutil
import sys
import tempfile

root = Path(__file__).resolve().parent.parent
runner = (root / 'src/Runner.luau').read_text(encoding='utf-8',errors='replace')
overlay = (root / 'src/Overlay.luau').read_text(encoding='utf-8',errors='replace')
view = runner[runner.index('local function discardOverlay'):runner.index('local overlayOK,createdOverlay')]
refresh = runner[runner.index('        if overlay and now >= nextOverlay then'):runner.index('        local finishing =')]
source = r'''
local function setup(safe,view)
 local mobileSafe=safe
 local overlay=view
 local renderDisabled=false
 local state={}
 local calls={}
 local RunService={Set3dRenderingEnabled=function(_,enabled)table.insert(calls,enabled)end}
 local checkpoint=function()end
 local note=function()end
 local workspace={GetServerTimeNow=function()return 1 end}
 local Cycle={refillStats=function()return {}end}
 local read,eventAllowance=function()end,function()end
 local now,nextOverlay=1,0
 local session={startedAt=0}
 local Session={duration=function()return '00:00:01'end}
 __VIEW__
 local function refresh()
 __REFRESH__
 end
 return state,calls,applyView,refresh
end
local function widget()
 return {visible=true,updates=0,
  setView=function(self,black,_,disabled,allowed)self.visible=black;self.disabled=disabled;self.allowed=allowed end,
  isVisible=function(self)return self.visible end,
  update=function(self)self.updates+=1 end,
  destroy=function(self)self.destroyed=true end}
end
local m=widget()
local state,calls,apply,refresh=setup(true,m)
assert(apply(true,true) and #calls==0 and not state.visuals.disableRendering and state.visuals.blackScreen)
assert(not m.allowed and not m.disabled)
assert(state.setGameVisible(true) and #calls==0 and state.gameVisible)
refresh()
assert(m.updates==0,'Hidden overlays must not refresh')
assert(state.setGameVisible(false) and #calls==0)
local d=widget()
local desktop,desktopCalls,desktopApply=setup(false,d)
assert(desktopApply(true,true) and #desktopCalls==1 and desktopCalls[1]==false)
assert(desktopApply(true,true) and #desktopCalls==1,'Duplicate rendering calls must be skipped')
assert(desktop.setGameVisible(true) and desktopCalls[2]==true)
local faulty=widget()
faulty.update=function()error('fixture overlay failure')end
local failed,failedCalls,failedApply,failedRefresh=setup(false,faulty)
failedApply(true,true)
assert(pcall(failedRefresh),'Overlay errors must not escape into the raid loop')
assert(faulty.destroyed and failed.overlayError and failed.gameVisible)
assert(failedCalls[1]==false and failedCalls[2]==true,'A broken overlay must restore disabled rendering')
local badView=widget()
badView.setView=function()error('fixture view failure')end
local viewFailed,viewCalls,viewApply=setup(false,badView)
assert(pcall(viewApply,true,true) and badView.destroyed and viewFailed.overlayError)
assert(viewCalls[1]==false and viewCalls[2]==true)
print('Actual runner view code passed mobile hook exclusion, hidden refresh and overlay error recovery checks')

local instances,writes,disconnected=0,0,0
local named={}
local function signal()
 return {Connect=function()return {Disconnect=function()disconnected+=1 end}end}
end
local function mockInstance(class)
 instances+=1
 local values={ClassName=class,Enabled=true,Visible=true,Activated=signal()}
 values.Destroy=function(self)self.Parent=nil end
 return setmetatable({}, {__index=values,__newindex=function(self,key,value)
  writes+=1
  values[key]=value
  if key=='Name' then named[value]=self end
 end})
end
local Instance={new=mockInstance}
local Color3={fromRGB=function(r,g,b)return r..','..g..','..b end,new=function(r,g,b)return r..','..g..','..b end}
local UDim2={fromOffset=function(...)return {...}end,fromScale=function(...)return {...}end,new=function(...)return {...}end}
local UDim={new=function(...)return {...}end}
local Vector2={new=function(x,y)return {X=x,Y=y}end}
local Enum={ZIndexBehavior={Sibling='sibling'},Font={GothamMedium='font'},TextXAlignment={Center='center',Left='left',Right='right'},
 AutomaticSize={Y='y'},ScaleType={Fit='fit'},TextTruncate={AtEnd='at-end'},SortOrder={LayoutOrder='layout'}}
local workspace={CurrentCamera={ViewportSize={X=700,Y=550},GetPropertyChangedSignal=function()return signal()end}}
local os={clock=function()return 60 end}
local Overlay=(function()
__OVERLAY__
end)()
local ratesCalls=0
local gui=Overlay.new({WaitForChild=function()return {}end},function()end,{},function(key)return key,'icon'end,function()
 ratesCalls+=1
 return {['item/gold']=3600}
end)
assert(gui.teamsButton==named.OpenTeams and named.OpenTeams.Position[4]==102)
local summary={status='Clearing raid enemies',webhookStatus='',progress={stageIndex=1,stagesTotal=3,enemies=4}}
local session={startedAt=0,completed=1,rewards={['item/gold']=100}}
gui:update(summary,session,'00:00:01')
local beforeWrites,beforeInstances=writes,instances
gui:update(summary,session,'00:00:01')
assert(writes==beforeWrites and instances==beforeInstances,'Unchanged summaries must not rewrite or recreate UI elements')
summary.progress=nil
summary.regularRefill={left=0,cap=15,seconds=754}
summary.raidCapDisplay = 'Raid allowance refills in 00:12:34'
gui:update(summary,session,'00:00:01')
assert(named.RegularWins.Text=='0/15')
assert(named.Progress.Text == summary.raidCapDisplay)
summary.regularRefill.left, summary.raidCapDisplay = 15, nil
gui:update(summary,session,'00:00:01')
assert(named.RegularWins.Text=='15/15')
gui:setView(false,true,false,false)
beforeWrites=writes
local beforeRates=ratesCalls
gui:update(nil,nil,nil)
assert(writes==beforeWrites and ratesCalls==beforeRates,'Hidden overlays must do no formatting or reward work')
gui:setView(true,false,false,false)
session.rewards['item/fruit']=3
gui:update(summary,session,'00:00:02')
beforeInstances=instances
gui:update(summary,session,'00:00:02')
assert(instances==beforeInstances,'Each new reward type must reuse its row after creation')
local low, high = math.huge, 0
session.farmRewards={}
for tick=1,86400 do
    summary.farmingWhileCapped=tick%7200<3600
    session.farmSeconds=tick
    session.farmRewards['item/gold']=tick
    session.rewards['item/gold']=tick
    gui:update(summary,session,tostring(tick))
    if tick%3600==0 then
        local kb=gcinfo()
        low, high=math.min(low,kb),math.max(high,kb)
    end
end
assert(instances==beforeInstances,'Steady-state rewards must not allocate more UI instances')
print(string.format('86400 simulated updates, hourly Luau heap %.1f to %.1f KiB, final %.1f KiB',low,high,gcinfo()))
gui:destroy()
gui:destroy()
assert(not gui:isVisible() and disconnected==2,'Cleanup must disconnect events once')
gui:update(nil,nil,nil)
print('Actual overlay code passed hidden no-work, unchanged UI, row reuse and idempotent cleanup checks')
'''.replace('__VIEW__', view).replace('__REFRESH__', refresh).replace('__OVERLAY__', overlay)
exe = sys.argv[1] if len(sys.argv) > 1 else shutil.which('luau')
if not exe:
    raise SystemExit('Pass the Luau executable path or put luau on PATH')
with tempfile.TemporaryDirectory(prefix='.nightfall-view-test-', dir=root) as directory:
    assert Path(directory).resolve().parent == root
    output = Path(directory) / 'views.luau'
    output.write_text(source, encoding='utf-8')
    subprocess.run([str(exe), str(output)], check=True)
