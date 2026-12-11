-- readParty lists the player first and identifies peers by full character name.
-- sendParty broadcasts a payload; receive takes the channel and sender from transport.
local function newDiscovery(readParty, sendParty)
    local sequence = 0
    local expectedPong
    local replies = {}
    local discovery = {}

    function discovery.start(party)
        replies = {}
        expectedPong = nil
        if #party > 0 then
            sequence = sequence + 1
            expectedPong = "1:pong:" .. sequence .. ":" .. party[1]
            sendParty("1:ping:" .. sequence)
        end
    end

    function discovery.receive(channel, sender, payload)
        if channel ~= "PARTY" or type(payload) ~= "string" or #payload > 255 then
            return
        end

        -- Only a ping or the exact pong for this player's latest check can act.
        local request = payload:match("^1:ping:([1-9][0-9]*)$")
        if not request and payload ~= expectedPong then
            return
        end

        local party = readParty()
        for index = 2, #party do
            if party[index] == sender then
                if request then
                    local pong = "1:pong:" .. request .. ":" .. sender
                    if #pong <= 255 then
                        sendParty(pong)
                    end
                elseif not replies[sender] then
                    replies[sender] = true
                    return true -- A new detection can change the visible roster.
                end
                return
            end
        end
    end

    function discovery.hasReply(name)
        return replies[name] == true
    end

    return discovery
end

local _, addon = ...
if addon then
    addon.newDiscovery = newDiscovery
end
return newDiscovery
