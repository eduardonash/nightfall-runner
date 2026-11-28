local Journal = {}

function Journal.new(read, write)
    local self = {}
    function self:reserve(key)
        local records = read()
        if records[key] then return false end
        records[key] = { status="sending", at=os.time() }
        assert(write(records) ~= false, "Cannot persist webhook reservation")
        return true
    end
    function self:finish(key, status, receipt)
        local records = read()
        records[key] = status ~= "retry" and { status=status, at=os.time(), receipt=receipt } or nil
        assert(write(records) ~= false, "Cannot persist webhook result")
    end
    return self
end

return Journal
