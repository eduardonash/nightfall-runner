local Lineup={}
function Lineup.same(a,b)
    if not a or not b or #a ~= #b then return false end
    for index, uid in ipairs(a) do
        if uid ~= b[index] then return false end
    end
    return true
end

function Lineup.withTeam(target, temporary, current, equip, action, locked)
    if temporary and locked then return action() end
    local previous = current()
    if not previous or #previous == 0 then return false, "Waiting for equipped team" end
    if Lineup.same(previous,target) then return action() end
    previous = table.clone(previous)
    local ok, reason = equip(target)
    if not ok then return false, reason end
    local result = table.pack(pcall(action))
    -- Respect a manual team change made while the chest was opening.
    if temporary and Lineup.same(current(),target) then
        local restored, message = equip(previous)
        if not restored then
            return result[1] and result[2] == true, "Team restore failed: " .. tostring(message), true
        end
    end
    if not result[1] then return false, tostring(result[2]) end
    return table.unpack(result,2,result.n)
end
function Lineup.validate(team, champions, capacity, rules)
    if type(team) ~= "table" or #team == 0 then return nil, "No champions in this team" end
    if not champions or not capacity then return nil, "Waiting for champion data" end
    if #team > capacity then return nil, "Not enough equip slots" end
    local result, seen = {}, {}
    for _, uid in ipairs(team) do
        if not champions[uid] then return nil, "A saved champion is missing" end
        if seen[uid] then return nil, "Duplicate champion in saved team" end
        seen[uid] = true
        table.insert(result, uid)
    end
    if rules.teamBlock(champions, result) then return nil, "Team blocked by game rules" end
    return result
end
return Lineup
