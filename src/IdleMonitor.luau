local IdleMonitor = {}

function IdleMonitor.new(primary, fallback)
    local self = {}

    function self:handle(seconds, now)
        local continuing = type(seconds) == "number" and self.seconds ~= nil
            and seconds > self.seconds and self.at ~= nil and now - self.at < 90
        local first, second = primary, fallback
        if continuing and self.method == "primary" then first, second = fallback, primary end

        local ok, result = pcall(first)
        if ok and result ~= false then
            self.method = first == primary and "primary" or "fallback"
        else
            ok, result = pcall(second)
            self.method = ok and result ~= false and (second == primary and "primary" or "fallback") or nil
        end
        self.seconds = type(seconds) == "number" and seconds or nil
        self.at = now
        if not self.method then
            self.warning = "Anti-AFK input unavailable · tap Show Game and interact"
        elseif continuing then
            self.warning = "Roblox still reports idle · tap Show Game and interact if it persists"
        else
            self.warning = nil
        end
        return self.warning
    end

    return self
end

return IdleMonitor
