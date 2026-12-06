local Link = require("../src/PrivateServerLink")

assert(Link.normalize(" roblox.com/share?code=abc-123 ") == "https://www.roblox.com/share?code=abc-123&type=Server")
assert(Link.normalize("https://www.roblox.com/games/123/My-Game?foo=x&privateServerLinkCode=abc_123") == "https://www.roblox.com/games/123?privateServerLinkCode=abc_123")
assert(Link.normalize("https://www.roblox.com/share?code=abc&type=Experience") == nil)
assert(Link.normalize("https://roblox.com.evil.example/share?code=abc") == nil)
assert(Link.normalize("https://www.roblox.com/share?code=abc&code=def") == nil)
assert(Link.normalize("https://www.roblox.com/games/123?privateServerLinkCode=") == nil)
local params = Link.launchParams("https://www.roblox.com/games/123/My-Game?privateServerLinkCode=abc_123")
assert(params.placeId == 123 and params.linkCode == "abc_123")
assert(Link.launchParams("https://www.roblox.com/share?code=abc&type=Server") == nil)
assert(Link.launchParams("https://www.roblox.com/games/0?privateServerLinkCode=abc") == nil)

print("Private server invite validation passed")
