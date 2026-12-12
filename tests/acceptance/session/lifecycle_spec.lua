local newSession = require("Session")

local A, B, C, D = "Player-1-AA", "Player-1-BB", "Player-1-CC", "Player-1-DD"

local function simulatedParty()
    local pending = {}
    local function connect(player, members)
        local client = newSession(player, function(payload)
            pending[#pending + 1] = { sender = player, payload = payload }
        end)
        client.setParty(members or { A, B, C }, A)
        return client
    end
    local function take(expected)
        local message = assert(table.remove(pending, 1), "no queued party message")
        if expected then assert.are.equal(expected, message.payload) end
        return function(...)
            for _, client in ipairs({ ... }) do
                client.receive("PARTY", message.sender, message.payload)
            end
        end
    end
    return connect(A), connect(B), connect(C), take, pending, connect
end

-- Scenario: Only the party leader can start a session and only once
-- Given Vale leads Rowan and Ash in a party without a session
-- When Rowan tries to start and then Vale starts
-- Then Vale participates immediately and the others learn about the session on delivery
-- And another start cannot replace the active session
it("Only the party leader can start a session and only once", function()
    local vale, rowan, ash, take, pending = simulatedParty()
    rowan.start()
    assert.are.equal(0, #pending)
    vale.start()
    assert.is_true(vale.participates(A))
    assert.is_nil(rowan.revision())
    take("1:state:Player-1-AA:1:1:-:Player-1-BB,N,1;Player-1-CC,N,1")(rowan, ash)
    vale.start()
    for _, client in ipairs({ vale, rowan, ash }) do
        assert.are.equal(1, client.revision())
        assert.is_true(client.participates(A))
        assert.is_false(client.participates(B))
        assert.is_false(client.participates(C))
    end
    assert.are.equal(0, #pending)
end)

-- Scenario: Join and leave become visible to each member on confirmation
-- Given Vale is the only participant and Ash observes the session
-- When Rowan asks to join and later asks to leave
-- Then Rowan and Ash each see the change only when Vale's confirmation reaches them
-- And Vale keeps the session after Rowan leaves
it("Join and leave become visible to each member on confirmation", function()
    local vale, rowan, ash, take, pending = simulatedParty()
    vale.start()
    take()(rowan, ash)
    rowan.join()
    local join = take("1:join:Player-1-AA:1:Player-1-AA:1")
    join(ash, vale)
    assert.is_true(vale.participates(B))
    assert.is_false(rowan.participates(B))
    assert.is_false(ash.participates(B))
    local joined = take("1:state:Player-1-AA:1:2:-:Player-1-BB,J,2;Player-1-CC,N,1")
    joined(rowan)
    assert.is_true(rowan.participates(B))
    assert.is_false(ash.participates(B))
    joined(ash)
    assert.is_true(ash.participates(B))
    vale.leave()
    assert.are.equal(0, #pending)
    assert.is_true(vale.participates(A))

    rowan.leave()
    take("1:leave:Player-1-AA:1:Player-1-AA:2")(ash, vale)
    assert.is_true(rowan.participates(B))
    assert.is_true(ash.participates(B))
    local left = take("1:state:Player-1-AA:1:3:-:Player-1-BB,N,3;Player-1-CC,N,1")
    left(ash)
    assert.is_false(ash.participates(B))
    assert.is_true(rowan.participates(B))
    left(rowan)
    for _, client in ipairs({ vale, rowan, ash }) do
        assert.is_false(client.participates(B))
        assert.is_true(client.participates(A))
    end
    assert.are.equal(0, #pending)
end)

-- Scenario: A newcomer learns the session while a passive observer catches up
-- Given Rowan joined while Ash missed the confirmation
-- When Wren enters the party
-- Then Wren and Ash learn the full session without joining
-- And Wren can join and Ash sees the confirmation
it("A newcomer learns the session while a passive observer catches up", function()
    local vale, rowan, ash, take, pending, connect = simulatedParty()
    vale.start()
    take()(rowan, ash)
    rowan.join()
    take()(vale)
    take()(rowan)
    assert.is_false(ash.participates(B))
    local members = { C, D, B, A }
    local wren = connect(D, members)
    for _, client in ipairs({ vale, rowan, ash }) do client.setParty(members, A) end
    take("1:state:Player-1-AA:1:3:-:Player-1-BB,J,2;Player-1-CC,N,1;Player-1-DD,N,3")(wren, ash, rowan)
    for _, client in ipairs({ wren, ash }) do
        assert.is_true(client.participates(B))
        assert.is_false(client.participates(C))
        assert.is_false(client.participates(D))
    end
    wren.join()
    take("1:join:Player-1-AA:1:Player-1-AA:3")(vale)
    take()(wren, ash, rowan)
    assert.is_true(wren.participates(D))
    assert.is_true(ash.participates(D))
    assert.are.equal(0, #pending)
end)

-- Scenario: A returning party member can rejoin the continuing session
-- Given Rowan participates with Vale while Ash observes
-- When Rowan leaves the party and then returns
-- Then an old announcement cannot enroll Rowan or restore the old ticket
-- And Rowan learns the continuing session and can join again with a fresh ticket
it("A returning party member can rejoin the continuing session", function()
    local vale, rowan, ash, take, pending = simulatedParty()
    vale.start()
    local start = take()
    start(rowan, ash)
    rowan.join()
    take()(vale)
    local joined = take()
    joined(rowan, ash)
    rowan.setParty({})
    assert.is_nil(rowan.revision())
    vale.setParty({ A, C }, A)
    ash.setParty({ A, C }, A)
    take()(ash)
    assert.is_false(ash.participates(B))

    for _, client in ipairs({ vale, rowan, ash }) do client.setParty({ A, B, C }, A) end
    start(rowan)
    joined(rowan)
    assert.is_nil(rowan.revision())
    take()(rowan, ash)
    assert.are.equal(4, rowan.revision())
    assert.is_false(rowan.participates(B))
    rowan.join()
    take("1:join:Player-1-AA:1:Player-1-AA:4")(vale)
    take()(rowan, ash)
    for _, client in ipairs({ vale, rowan, ash }) do assert.is_true(client.participates(B)) end
    assert.are.equal(0, #pending)
end)

-- Scenario: The final participant leaves and old messages cannot restart the session
-- Given Vale is the only participant
-- When Vale leaves and the old announcement arrives again
-- Then everyone sees the session end and only a fresh start can open another
it("The final participant leaves and old messages cannot restart the session", function()
    local vale, rowan, ash, take, pending = simulatedParty()
    vale.start()
    local start = take()
    start(rowan, ash)
    vale.leave()
    assert.is_nil(vale.revision())
    assert.is_true(ash.participates(A))
    local finish = take("1:end:Player-1-AA:1:2")
    finish(rowan, ash)
    start(rowan, ash)
    assert.is_nil(rowan.revision())
    assert.is_nil(ash.revision())
    vale.start()
    take("1:state:Player-1-AA:2:1:-:Player-1-BB,N,1;Player-1-CC,N,1")(rowan, ash)
    finish(rowan, ash)
    assert.is_true(rowan.participates(A))
    assert.is_true(ash.participates(A))
    assert.are.equal(0, #pending)
end)

-- Scenario: An early end prevents a delayed start from reopening a session
-- Given Vale starts a session and immediately leaves as its only participant
-- When Rowan receives the end before the start while Ash receives them in order
-- Then both see no session and can learn Vale's next session normally
it("An early end prevents a delayed start from reopening a session", function()
    local vale, rowan, ash, take, pending = simulatedParty()
    vale.start()
    vale.leave()
    local start, finish = take(), take()
    start(ash)
    finish(rowan, ash)
    start(rowan)
    assert.is_nil(rowan.revision())
    assert.is_nil(ash.revision())
    vale.start()
    take()(rowan, ash)
    finish(rowan, ash)
    assert.is_true(rowan.participates(A))
    assert.is_true(ash.participates(A))
    assert.are.equal(0, #pending)
end)

-- Scenario: Roster loss ends the session without a final message
-- Given Vale is the only participant
-- When the party disbands for Rowan or Ash sees Vale depart
-- Then both clear the session locally and ignore the old announcement on regrouping
it("Roster loss ends the session without a final message", function()
    local vale, rowan, ash, take, pending = simulatedParty()
    vale.start()
    local start = take()
    start(rowan, ash)
    rowan.setParty({})
    ash.setParty({ B, C }, B)
    for _, client in ipairs({ rowan, ash }) do
        assert.is_nil(client.revision())
        client.setParty({ A, B, C }, A)
        start(client)
        assert.is_nil(client.revision())
    end
    assert.are.equal(0, #pending)
end)

-- Scenario: Concurrent requests survive unrelated changes but replays cannot undo a leave
-- Given Rowan and Ash ask to join from the same session announcement
-- When Vale confirms them in turn and Rowan then leaves
-- Then the original requests and old confirmations cannot bring Rowan back
-- And Ash stays in the session
it("Concurrent requests survive unrelated changes but replays cannot undo a leave", function()
    local vale, rowan, ash, take, pending = simulatedParty()
    vale.start()
    take()(rowan, ash)
    rowan.join()
    ash.join()
    local first, second = take(), take()
    first(vale)
    second(vale)
    local early, both = take(), take()
    both(rowan, ash)
    assert.is_true(rowan.participates(B))
    assert.is_true(ash.participates(C))
    rowan.leave()
    take()(vale)
    take()(rowan, ash)
    first(vale)
    second(vale)
    early(rowan, ash)
    both(rowan, ash)
    for _, client in ipairs({ vale, rowan, ash }) do
        assert.are.equal(4, client.revision())
        assert.is_false(client.participates(B))
        assert.is_true(client.participates(C))
    end
    assert.are.equal(0, #pending)
end)
