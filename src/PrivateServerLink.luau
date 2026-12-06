local PrivateServerLink = {}

function PrivateServerLink.normalize(input)
    if type(input) ~= "string" then return nil end
    local url = input:match("^%s*(.-)%s*$")
    if #url > 2048 or url:find("[%s%c\\]") then return nil end
    url = url:gsub("^https?://", "")
    local host, path, query = url:match("^([^/]+)(/[^?#]*)%?([^#]+)")
    if not host then return nil end
    host = host:lower()
    if host ~= "roblox.com" and host ~= "www.roblox.com" then return nil end

    local fields = {}
    for key, value in query:gmatch("([^&=]+)=([^&]*)") do
        if fields[key] ~= nil then return nil end
        fields[key] = value
    end
    if path == "/share" then
        local code = fields.code
        if code and code:match("^[%w_%-]+$") and (not fields.type or fields.type == "Server") then
            return "https://www.roblox.com/share?code=" .. code .. "&type=Server"
        end
    elseif path:match("^/games/%d+$") or path:match("^/games/%d+/") then
        local place = path:match("^/games/(%d+)")
        local code = fields.privateServerLinkCode
        if code and code:match("^[%w_%-]+$") then
            return "https://www.roblox.com/games/" .. place .. "?privateServerLinkCode=" .. code
        end
    end
    return nil
end

function PrivateServerLink.launchParams(link)
    local normalized = PrivateServerLink.normalize(link)
    if not normalized then return nil end
    local placeId, linkCode = normalized:match("^https://www%.roblox%.com/games/(%d+)%?privateServerLinkCode=([%w_%-]+)$")
    local place = tonumber(placeId)
    if not place or place < 1 or place > 9007199254740991 then return nil end
    return { placeId = place, linkCode = linkCode }
end

return PrivateServerLink
