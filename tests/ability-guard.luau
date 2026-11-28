local Guard=require("../src/AbilityGuard")
local components={GuardBroken="broken",MaxGuard="maximum",CurrentGuard="current"}
local entities={shielded={maximum=100,current=75},broken={maximum=100,current=0},tagged={broken=true},plain={},unknown={maximum=100}}
local world={}
function world:get(entity,component)return entities[entity][component]end
function world:has(entity,component)return entities[entity][component]==true end
local members={target={"shielded"},other={"broken"}}
local packs={activeMembers=function(pack)return members[pack]or{}end}
local engaged={packSet={target=true}}
local config={AutoAbilities=true,AbilitiesOnGuardBreak=true}
local function allowed(focus)return Guard.allows(config,"target",focus,world,components,packs)end
assert(not allowed(engaged),"An intact shield must block casting, even if another group is broken")
members.target={"broken"}
assert(allowed(engaged),"Depleted guard must allow casting")
assert(not allowed(nil),"An unengaged target must not trigger shield-break casting")
assert(not allowed({packSet={other=true}}),"A different engaged group must not trigger casting")
members.target={"tagged"}
assert(allowed(engaged),"The native guard-break marker must allow casting")
members.target={"plain"}
assert(not allowed(engaged),"Shieldless enemies must not trigger strict guard-break mode")
members.target={"unknown"}
assert(not allowed(engaged),"Missing current guard must not be mistaken for broken guard")
members.target={"shielded","broken"}
assert(allowed(engaged),"A broken member of the engaged group must allow casting")
config.AutoAbilities=false
assert(not allowed(engaged),"The master ability switch must take precedence")
config.AutoAbilities=true
config.AbilitiesOnGuardBreak=false
assert(allowed(nil),"Disabling the guard option must preserve normal ability behavior")
print("Ability guard checks passed: shield state, engagement, mixed groups and config switches")
