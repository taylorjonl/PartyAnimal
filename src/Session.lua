local wire = require("SessionWire")

local function hasJoinedRow(rows)
    for _, row in pairs(rows) do
        if row.joined then return true end
    end
    return false
end

local function validSnapshot(message, party, previous)
    for guid in pairs(party) do
        if guid ~= message.coordinator and not message.rows[guid] then return false end
    end
    local tickets = {}
    for guid, row in pairs(message.rows) do
        if not party[guid] or guid == message.coordinator then return false end
        -- Only new outside rows can share a revision. A Join or Leave acts alone.
        local single = row.joined
        if previous then
            local old = previous.rows[guid]
            if row.ticket <= previous.revision then
                if not old or row.ticket ~= old.ticket or row.joined ~= old.joined then return false end
            elseif row.ticket == previous.revision + 1 then
                if not old and row.joined then return false end
                if old and old.joined == row.joined then return false end
                single = old ~= nil
            end
        end
        if tickets[row.ticket] or (single and tickets[row.ticket] ~= nil) then return false end
        tickets[row.ticket] = single
    end
    return true
end

-- Each client owns its copy. The transport supplies the resolved peer GUID;
-- setParty supplies the entire current roster, including this player.
local function newSession(player, sendParty)
    local party, leader, state
    local sequence = 0
    local history = {}
    local earlyEnds = {}
    local session = {}

    local function clear(leftParty)
        local record = { id = state.id }
        -- Going solo doesn't tell a peer whether the rest of the party disbanded.
        -- Re-entry requires a fresh outside row, not just a newer publication.
        if leftParty and player ~= state.coordinator and not state.departed then
            record.leftAt = state.revision
        end
        history[state.creator] = record
        state = nil
    end

    function session.revision()
        return state and state.revision
    end

    function session.participates(guid)
        if not state then return false end
        if guid == state.coordinator then return not state.departed end
        local row = state.rows[guid]
        return row ~= nil and row.joined
    end

    local function publish()
        state.revision = state.revision + 1
        sendParty(wire.snapshot(state))
    end

    function session.setParty(guids, currentLeader)
        party, leader = nil, nil
        if type(guids) ~= "table" then return end
        local members = {}
        local count = 0
        for index, guid in pairs(guids) do
            if type(index) ~= "number" or index < 1 or index > #guids or index % 1 ~= 0
                or not wire.validGuid(guid) or members[guid] then return end
            count = count + 1
            members[guid] = true
        end
        if count ~= #guids then return end
        if #guids == 0 or (#guids == 1 and members[player]) then
            if state then clear(true) end
            return
        end
        if #guids > 5 or not members[player] or not members[currentLeader] then return end
        party, leader = members, currentLeader
        if not state then return end

        -- Forget departed rows even on observers: returning GUIDs need fresh tickets.
        local changed = false
        for guid in pairs(state.rows) do
            if not party[guid] then
                state.rows[guid] = nil
                changed = true
            end
        end
        if not party[state.coordinator] then state.departed = true end
        if state.departed then
            if not hasJoinedRow(state.rows) then clear() end
            return
        end
        if player ~= state.coordinator or state.revision == wire.limit then return end
        for guid in pairs(party) do
            if guid ~= player and not state.rows[guid] then
                state.rows[guid] = { joined = false, ticket = state.revision + 1 }
                changed = true
            end
        end
        if changed then publish() end
    end

    function session.start()
        if not party or player ~= leader or state or sequence == wire.limit then return end
        sequence = sequence + 1
        state = { creator = player, id = sequence, coordinator = player, revision = 0, rows = {} }
        for guid in pairs(party) do
            if guid ~= player then state.rows[guid] = { joined = false, ticket = 1 } end
        end
        publish()
    end

    local function request(kind)
        if not party or not state or state.departed or state.revision == wire.limit then return end
        if player == state.coordinator then
            if kind == "leave" and not hasJoinedRow(state.rows) then
                local payload = wire.finish(state)
                clear()
                sendParty(payload)
            end
            return
        end
        local row = state.rows[player]
        if row.joined == (kind == "leave") then
            sendParty(wire.request(kind, state, row.ticket))
        end
    end

    function session.join() request("join") end
    function session.leave() request("leave") end

    local function applyRequest(sender, message)
        if player ~= state.coordinator or message.coordinator ~= player or state.revision == wire.limit then
            return
        end
        local row = state.rows[sender]
        local joined = message.kind == "join"
        if row and row.ticket == message.ticket and row.joined ~= joined then
            row.joined, row.ticket = joined, state.revision + 1
            publish()
        end
    end

    local function firstContact(sender, message)
        if sender ~= leader or sender ~= message.creator then return false end
        local last = history[sender]
        if last and message.id < last.id then return false end
        local returning = last and message.id == last.id
        if returning and not last.leftAt then return false end

        -- End can arrive before Start. Without a snapshot the leader can close
        -- this exact key, but the number says nothing about other sessions.
        local closed = earlyEnds[sender]
        if closed and closed[message.id] then return false end
        if message.kind == "end" then
            if message.revision > 1 and (not returning or message.revision > last.leftAt) then
                earlyEnds[sender] = closed or {}
                earlyEnds[sender][message.id] = true
            end
            return false
        end
        if message.kind ~= "state" then return false end
        local own = message.rows[player]
        return own and not own.joined and (not returning or own.ticket > last.leftAt)
    end

    function session.receive(channel, sender, payload)
        if channel ~= "PARTY" or not party or sender == player or not party[sender] then return end
        local message = wire.decode(payload)
        if not message then return end
        if state then
            if state.departed or state.creator ~= message.creator or state.id ~= message.id then return end
            if message.kind == "join" or message.kind == "leave" then
                applyRequest(sender, message)
                return
            end
            if sender ~= state.coordinator or message.revision <= state.revision then return end
            if message.kind == "end" then
                -- A skipped publication may have confirmed the other participants' departures.
                if message.revision > state.revision + 1 or not hasJoinedRow(state.rows) then clear() end
                return
            end
        elseif not firstContact(sender, message) then
            return
        end
        message.coordinator = sender
        if validSnapshot(message, party, state) then state = message end
    end

    return session
end

return newSession
