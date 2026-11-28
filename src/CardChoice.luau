-- Contextual heuristic: only rank cards actually offered by the server.
local CardChoice = {}

function CardChoice.choose(offered, context, getBoon, preferred)
    local party, threats, taken = context.party, context.threats, context.taken
    local mechanics = party.mechanics
    local abilities = context.autoAbilities
    local scores = {
        second_wind = context.hurt and 120 or (mechanics.heals and 38 or 68),
        giant_slayer = context.bossNext and 95 or 62,
        showdown = context.bossNext and 85 or 55,
        antidote = threats.dots and 88 or 8,
        grievous_wounds = threats.heals and 92 or 8,
        steady_footing = threats.control and 80 or 12,
        shackles = 18,
        double_dose = mechanics.dots and 72 or 0,
        no_respite = mechanics.debuffs and 64 or 0,
        killer_instinct = mechanics.crits and 60 or 0,
        mend = mechanics.heals and (context.hurt and 82 or 52) or 0,
        overload = abilities and (45 + 25 * context.mageShare) or 0,
        quickcast = abilities and (50 + 25 * context.mageShare) or 0,
        elemental_fury = context.advantage and 78 or 0,
    }
    local best, bestScore, reason
    for _, id in ipairs(offered) do
        local definition = getBoon(id)
        if definition and not taken[id] then
            local score = scores[id] or 10
            local combo = false
            for _, other in ipairs(definition.combosWith or {}) do
                if taken[other] and score > 0 then score += 24; combo = true; break end
            end
            if bestScore == nil or score > bestScore or score == bestScore and id == preferred then
                best, bestScore = id, score
                reason = id == "second_wind" and context.hurt and "team needs healing or revival"
                    or combo and "combines with an existing card"
                    or definition.threat and threats[definition.threat] and "counters a remaining raid threat"
                    or definition.bossOnly and context.bossNext and "boosts the upcoming boss fight"
                    or "best fit for the equipped team and remaining stages"
            end
        end
    end
    return best, reason
end

return CardChoice
