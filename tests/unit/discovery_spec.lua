local newDiscovery = require("Discovery")
local newRoster = require("Roster")

local function newClient(party)
    local function readParty() return party end
    local sent = {}
    local discovery = newDiscovery(readParty, function(payload) table.insert(sent, payload) end)
    return newRoster(readParty, discovery), discovery, sent
end

it("accepts a late reply after close until another open supersedes the request", function()
    local roster, discovery, sent = newClient({ "Vale", "Rowan" })
    roster.open()
    roster.close()
    discovery.receive("PARTY", "Rowan", "1:pong:1:Vale")
    assert.is_true(discovery.hasReply("Rowan"))
    assert.is_nil(roster.presentation())

    roster.open()
    discovery.receive("PARTY", "Rowan", "1:pong:1:Vale")
    assert.are.same({ Rowan = "Gray" }, roster.presentation().indicators)
    assert.is_true(discovery.receive("PARTY", "Rowan", "1:pong:2:Vale"))
    assert.is_nil(discovery.receive("PARTY", "Rowan", "1:pong:2:Vale"))
    assert.are.same({ Rowan = "Green" }, roster.presentation().indicators)
    assert.are.same({ "1:ping:1", "1:ping:2" }, sent)
end)

it("checks the channel, current sender, version and payload before acting", function()
    local roster, discovery, sent = newClient({ "Vale", "Rowan", "Ash" })
    roster.open()
    for _, payload in ipairs({ "1:ping:1", "1:pong:1:Vale" }) do
        discovery.receive("GUILD", "Rowan", payload)
        discovery.receive("PARTY", "Stranger", payload)
        discovery.receive("PARTY", "Vale", payload)
    end
    for _, payload in ipairs({
        {}, "2:ping:1", "1:ping:", "1:ping:01", "1:ping:1:Rowan",
        "1:ping:" .. string.rep("1", 255), "2:pong:1:Vale", "1:pong:1",
        "1:pong:1:Vale:Ash", "1:pong:1:Ash", "1:pong:2:Vale",
    }) do
        discovery.receive("PARTY", "Rowan", payload)
    end
    assert.are.same({ "1:ping:1" }, sent)
    assert.are.same({ Rowan = "Gray", Ash = "Gray" }, roster.presentation().indicators)
end)

it("validates live membership and keeps replies with the character when slots change", function()
    local party = { "Vale", "Rowan", "Ash" }
    local roster, discovery, sent = newClient(party)
    roster.open()
    party[2], party[3] = "Finch", "Rowan"
    discovery.receive("PARTY", "Ash", "1:ping:1")
    discovery.receive("PARTY", "Ash", "1:pong:1:Vale")
    discovery.receive("PARTY", "Rowan", "1:pong:1:Vale")
    assert.are.same({ Rowan = "Green", Ash = "Gray" }, roster.presentation().indicators)
    party[3] = "Wren"
    assert.is_false(discovery.hasReply("Wren"))
    assert.are.same({ "1:ping:1" }, sent)
    roster.open()
    assert.are.same({
        names = { "Finch", "Wren" }, indicators = { Finch = "Gray", Wren = "Gray" },
    }, roster.presentation())
end)

it("stays closed on joining and receiving; opening solo sends nothing and ends the check", function()
    local party = {}
    local roster, discovery, sent = newClient(party)
    party[1], party[2] = "Vale", "Rowan"
    assert.is_nil(roster.presentation())
    assert.are.same({}, sent)
    discovery.receive("PARTY", "Rowan", "1:ping:7")
    discovery.receive("PARTY", "Rowan", "1:pong:1:Vale")
    assert.is_false(discovery.hasReply("Rowan"))
    assert.is_nil(roster.presentation())

    roster.open()
    party[1], party[2] = nil, nil
    roster.open()
    assert.are.same({ message = "You are not in a party." }, roster.presentation())
    party[1], party[2] = "Vale", "Rowan"
    discovery.receive("PARTY", "Rowan", "1:pong:1:Vale")
    assert.is_false(discovery.hasReply("Rowan"))
    assert.are.same({ "1:pong:7:Rowan", "1:ping:1" }, sent)
end)
