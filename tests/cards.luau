local Choice = require("../src/CardChoice")
local defs = {
    second_wind={}, giant_slayer={bossOnly=true}, shackles={},
    antidote={threat="dots"}, grievous_wounds={threat="heals"},
    double_dose={combosWith={"no_respite"}}, no_respite={},
    quickcast={}, overload={}, killer_instinct={}, elemental_fury={},
}
local function get(id) return defs[id] end
local function context()
    return { party={mechanics={heals=true,crits=true}}, threats={}, taken={}, hurt=false, bossNext=false,
        autoAbilities=true, mageShare=0, advantage=false }
end
local c=context()
assert(Choice.choose({"shackles","giant_slayer"},c,get)=="giant_slayer")
assert(Choice.choose({"second_wind","killer_instinct"},c,get,"second_wind")=="killer_instinct")
c.hurt=true
assert(Choice.choose({"giant_slayer","second_wind"},c,get)=="second_wind")
c=context();c.bossNext=true
assert(Choice.choose({"antidote","giant_slayer"},c,get)=="giant_slayer")
c=context();c.threats.heals=true
assert(Choice.choose({"shackles","grievous_wounds"},c,get)=="grievous_wounds")
c=context();c.party.mechanics.dots=true;c.taken.no_respite=true
assert(Choice.choose({"killer_instinct","double_dose"},c,get)=="double_dose")
c=context();c.autoAbilities=false
assert(Choice.choose({"quickcast","killer_instinct"},c,get)=="killer_instinct")
c=context();c.taken.giant_slayer=true
assert(Choice.choose({"giant_slayer","shackles"},c,get)=="shackles")
assert(Choice.choose({},c,get)==nil)
print("9 card selection checks passed")
