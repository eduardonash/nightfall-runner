local AbilityGuard={}

function AbilityGuard.allows(config,pack,engaged,world,components,packs)
    if not config.AutoAbilities then return false end
    if not config.AbilitiesOnGuardBreak then return true end
    if not engaged or not engaged.packSet or not engaged.packSet[pack] then return false end
    for _,member in ipairs(packs.activeMembers(pack))do
        if world:has(member,components.GuardBroken) then return true end
        local maximum=world:get(member,components.MaxGuard)
        local current=world:get(member,components.CurrentGuard)
        if type(maximum)=="number" and maximum>0 and type(current)=="number" and current<=0 then return true end
    end
    return false
end

return AbilityGuard
