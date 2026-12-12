local wire = {}
wire.limit = 999999

function wire.validGuid(value)
    return type(value) == "string" and #value <= 32 and value:match("^[A-Za-z0-9%-]+$") ~= nil
end

local function counter(text)
    if text and #text <= 6 and text:match("^[1-9][0-9]*$") then
        return tonumber(text)
    end
end

local function decodeRows(text, revision)
    local rows = {}
    -- Append the separator so empty rows, including a trailing one, fail too.
    for row in (text .. ";"):gmatch("([^;]*);") do
        local guid, status, number = row:match("^([^,]+),([JN]),([0-9]+)$")
        local ticket = counter(number)
        if not wire.validGuid(guid) or rows[guid] or not ticket or ticket > revision
            or (status == "J" and ticket == 1) then
            return
        end
        rows[guid] = { joined = status == "J", ticket = ticket }
    end
    return rows
end

function wire.decode(payload)
    if type(payload) ~= "string" or #payload > 255 then return end
    local kind, creator, number, body = payload:match("^1:([a-z]+):([^:]+):([0-9]+):(.+)$")
    local id = counter(number)
    if not wire.validGuid(creator) or not id then return end

    local message = { kind = kind, creator = creator, id = id }
    if kind == "state" then
        local revision, rows = body:match("^([0-9]+):%-:(.+)$")
        message.revision = counter(revision)
        if not message.revision then return end
        message.rows = decodeRows(rows, message.revision)
        if not message.rows then return end
    elseif kind == "end" then
        message.revision = counter(body)
        if not message.revision then return end
    elseif kind == "join" or kind == "leave" then
        local coordinator, ticket = body:match("^([^:]+):([0-9]+)$")
        message.coordinator = coordinator
        message.ticket = counter(ticket)
        if not wire.validGuid(coordinator) or not message.ticket then return end
    else
        return
    end
    return message
end

local function header(kind, state)
    return "1:" .. kind .. ":" .. state.creator .. ":" .. state.id .. ":"
end

function wire.request(kind, state, ticket)
    return header(kind, state) .. state.coordinator .. ":" .. ticket
end

function wire.finish(state)
    return header("end", state) .. (state.revision + 1)
end

function wire.snapshot(state)
    local rows = {}
    for guid, row in pairs(state.rows) do
        rows[#rows + 1] = guid .. (row.joined and ",J," or ",N,") .. row.ticket
    end
    table.sort(rows)
    return header("state", state) .. state.revision .. ":-:" .. table.concat(rows, ";")
end

return wire
