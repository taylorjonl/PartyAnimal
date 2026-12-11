local newDiscovery = require("Discovery")
local newRoster = require("Roster")

local function simulatedParty()
    local pending = {}
    local clients = {}

    local function connect(names)
        local function readParty() return names end
        local function sendParty(payload)
            table.insert(pending, { sender = names[1], payload = payload })
        end
        local discovery = newDiscovery(readParty, sendParty)
        table.insert(clients, discovery)
        return newRoster(readParty, discovery)
    end

    local function deliverNext()
        local message = assert(table.remove(pending, 1), "no queued party message")
        for _, client in ipairs(clients) do
            client.receive("PARTY", message.sender, message.payload)
        end
    end

    return connect, deliverNext, pending
end

-- Scenario: Discover a peer whose roster stays closed
-- Given Vale and Rowan have their rosters closed and their party member Ash does not reply
-- When Vale opens the roster
-- Then only Rowan and Ash appear, each with a gray light
-- When Rowan's addon receives the request and its reply reaches Vale
-- Then Rowan's light turns green in Vale's still-open roster
-- And Rowan's roster stays closed and Ash's light stays gray
it("Discover a peer whose roster stays closed", function()
    local connect, deliverNext, pending = simulatedParty()
    local names = { "Vale Reed", "Rowan", "Ash Finch" }
    local vale = connect(names)
    local rowan = connect({ "Rowan", "Vale Reed", "Ash Finch" })
    assert.is_nil(vale.presentation())
    assert.is_nil(rowan.presentation())
    assert.are.equal(0, #pending)

    vale.open()
    local peers = { "Rowan", "Ash Finch" }
    local waiting = { Rowan = "Gray", ["Ash Finch"] = "Gray" }
    assert.are.same({ names = peers, indicators = waiting }, vale.presentation())
    assert.are.equal(1, #pending)
    deliverNext()
    assert.is_nil(rowan.presentation())
    assert.are.same(waiting, vale.presentation().indicators)
    assert.are.equal(1, #pending)
    deliverNext()
    assert.are.same({ names = peers, indicators = { Rowan = "Green", ["Ash Finch"] = "Gray" } }, vale.presentation())
    assert.is_nil(rowan.presentation())
    assert.are.equal(0, #pending)
end)
