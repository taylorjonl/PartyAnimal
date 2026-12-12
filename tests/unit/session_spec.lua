local newSession = require("Session")

local function client(player)
    local sent = {}
    local session = newSession(player, function(payload) sent[#sent + 1] = payload end)
    session.setParty({ "A", "B", "C" }, "A")
    return session, sent
end

local start = "1:state:A:7:1:-:B,N,1;C,N,1"
local joined = "1:state:A:7:2:-:B,J,2;C,N,1"

it("requires an unambiguous live party before starting or processing traffic", function()
    local leader, sent = client("A")
    for _, members in ipairs({
        {}, { "A" }, { "B", "C" }, { "A", "B", "B" }, { "A", "B", "C", "D", "E", "F" },
        { "A", "B!" }, { "A", string.rep("X", 33) }, { "A", [3] = "C" },
    }) do
        leader.setParty(members, "A")
        leader.start()
        assert.is_nil(leader.revision())
    end
    leader.setParty({ "B", "A", "C" }, "A")
    leader.start()
    leader.setParty({ "A", "B", "B" }, "A")
    leader.receive("PARTY", "B", "1:join:A:1:A:1")
    assert.is_false(leader.participates("B"))
    assert.are.equal(1, #sent)
end)

it("rejects invalid first publications without partially adopting a session", function()
    local observer, sent = client("C")
    observer.receive("GUILD", "A", start)
    observer.receive("PARTY", "B", "1:state:B:7:1:-:A,N,1;C,N,1")
    observer.receive("PARTY", "A", "1:state:B:7:1:-:B,N,1;C,N,1")
    for _, payload in ipairs({
        {}, "1:ping:1", "1:pong:1:C", "2:state:A:7:1:-:B,N,1;C,N,1",
        "1:state:A:07:1:-:B,N,1;C,N,1", "1:state:A:0:1:-:B,N,1;C,N,1",
        "1:state:A:1000000:1:-:B,N,1;C,N,1", "1:state:A:7:01:-:B,N,1;C,N,1",
        "1:state:A:7:1000000:-:B,N,1;C,N,1", "1:state:A:7:1:1,Y--:B,N,1;C,N,1",
        "1:state:A:7:1:-:B,J,1;C,N,1", "1:state:A:7:3:-:B,N,1;C,J,2",
        start .. ";", start .. " ", start .. "\0", start .. string.rep("X", 255),
    }) do
        observer.receive("PARTY", "A", payload)
        assert.is_nil(observer.revision())
    end
    observer.receive("PARTY", "A", joined)
    assert.is_true(observer.participates("B"))
    assert.are.equal(0, #sent)
end)

it("limits an unseen end to the current leader's exact session and a valid end revision", function()
    local observer, sent = client("C")
    observer.receive("PARTY", "B", "1:end:A:7:2")
    observer.receive("PARTY", "A", "1:end:B:7:2")
    observer.setParty({ "A", "B", "C" }, "B")
    observer.receive("PARTY", "A", "1:end:A:7:2")
    observer.setParty({ "A", "B", "C" }, "A")
    observer.receive("PARTY", "A", "1:end:A:7:1")
    observer.receive("PARTY", "A", "1:end:A:999999:2")
    observer.receive("PARTY", "A", start)
    assert.are.equal(1, observer.revision())
    observer.receive("PARTY", "A", "1:end:A:7:2")
    observer.receive("PARTY", "A", "1:state:A:999999:1:-:B,N,1;C,N,1")
    assert.is_nil(observer.revision())
    assert.are.equal(0, #sent)
end)

it("requires complete unique rows, consistent tickets and the active coordinator and key", function()
    local observer, sent = client("C")
    observer.receive("PARTY", "A", start)
    observer.receive("PARTY", "B", "1:state:A:7:2:-:A,N,1;C,N,1")
    observer.receive("PARTY", "B", "1:end:A:7:2")
    observer.receive("PARTY", "A", "1:state:A:8:2:-:B,J,2;C,N,1")
    observer.receive("PARTY", "A", "1:end:A:8:2")
    for _, rows in ipairs({
        "B,J,2", "C,N,1", "B,J,2;B,N,1;C,N,1", "B,J,2;C,N,1;A,N,1",
        "B,J,2;C,N,1;D,N,2", "B,J,2;C,N,1;;", "B,J,2;;C,N,1", "B,J,2;C,O,1",
        "B,J,2;C,N,0", "B,J,2;C,N,01", "B,J,2;C,N,3", "B,J,2;C,N,2", "B,J,2;C,J,2",
    }) do
        observer.receive("PARTY", "A", "1:state:A:7:2:-:" .. rows)
        assert.are.equal(1, observer.revision(), rows)
        assert.is_false(observer.participates("B"))
    end
    observer.receive("PARTY", "A", joined)
    observer.receive("PARTY", "A", "1:state:A:7:3:-:B,N,2;C,N,1")
    observer.receive("PARTY", "A", "1:state:A:7:3:-:B,N,1;C,N,1")
    observer.receive("PARTY", "A", "1:state:A:7:3:-:B,J,2;C,N,3")
    observer.receive("PARTY", "A", "1:end:A:7:3")
    observer.receive("PARTY", "A", "1:end:A:7:1")
    assert.are.equal(2, observer.revision())
    assert.is_true(observer.participates("B"))
    assert.are.equal(0, #sent)
end)

it("acts only on a current peer's legal request addressed to this coordinator", function()
    local leader, sent = client("A")
    leader.start()
    local join = "1:join:A:1:A:1"
    leader.receive("PARTY", "A", join)
    leader.receive("PARTY", "D", join)
    leader.receive("RAID", "B", join)
    for _, payload in ipairs({
        "1:join:A:1:C:1", "1:join:C:1:A:1", "1:join:A:2:A:1", "1:join:A:1:A:2",
        "1:join:A:1:A:01", "1:join:A:1:A:1:C", "1:leave:A:1:A:1", "1:join:A:1:A:1000000",
        "1:join:A:1:A:0", "1:join:A:1:A:", "1:Join:A:1:A:1", "1:join:A:1:A:1\n",
    }) do
        leader.receive("PARTY", "B", payload)
    end
    assert.are.equal(1, #sent)
    assert.is_false(leader.participates("B"))
    leader.receive("PARTY", "B", join)
    leader.receive("PARTY", "B", "1:join:A:1:A:2")
    leader.receive("PARTY", "B", "1:leave:A:1:A:1")
    assert.is_true(leader.participates("B"))
    assert.is_false(leader.participates("C"))
    assert.are.equal(2, #sent)
end)

it("preserves members across slot changes but renews a returning member's ticket", function()
    local leader, sent = client("A")
    local observer = client("C")
    leader.start()
    leader.receive("PARTY", "B", "1:join:A:1:A:1")
    observer.receive("PARTY", "A", sent[2])
    leader.setParty({ "C", "B", "A" }, "A")
    assert.are.equal(2, #sent)
    assert.is_true(leader.participates("B"))
    for _, session in ipairs({ leader, observer }) do
        session.setParty({ "A", "C" }, "A")
        session.setParty({ "C", "A", "B" }, "A")
        assert.is_false(session.participates("B"))
    end
    assert.are.equal("1:state:A:1:3:-:C,N,1", sent[3])
    assert.are.equal("1:state:A:1:4:-:B,N,4;C,N,1", sent[4])
    observer.receive("PARTY", "A", "1:state:A:1:4:-:B,J,2;C,N,1")
    assert.are.equal(2, observer.revision())
    observer.receive("PARTY", "A", sent[4])
    assert.are.equal(4, observer.revision())
    leader.receive("PARTY", "B", "1:join:A:1:A:1")
    assert.are.equal(4, #sent)
    leader.receive("PARTY", "B", "1:join:A:1:A:4")
    assert.are.equal("1:state:A:1:5:-:B,J,5;C,N,1", sent[5])
end)

it("keeps remaining participants when the coordinator disappears and refuses their late updates", function()
    local observer, sent = client("C")
    observer.receive("PARTY", "A", joined)
    observer.setParty({ "B", "C" }, "B")
    assert.is_false(observer.participates("A"))
    assert.is_true(observer.participates("B"))
    observer.setParty({ "A", "B", "C" }, "B")
    observer.receive("PARTY", "A", "1:state:A:7:3:-:B,N,3;C,N,1")
    observer.join()
    assert.are.equal(2, observer.revision())
    assert.are.equal(0, #sent)
    observer.setParty({ "A", "C" }, "A")
    assert.is_nil(observer.revision())
end)

it("accepts full-sized party fields without exceeding the message budget or wrapping tickets", function()
    local a, b, c, d, e = string.rep("A", 32), string.rep("B", 32), string.rep("C", 32),
        string.rep("D", 32), string.rep("E", 32)
    local peer, sent = client(b)
    peer.setParty({ a, b, c, d, e }, a)
    local header = "1:state:" .. a .. ":999999:"
    local rows = b .. ",N,999998;" .. c .. ",N,999998;" .. d .. ",N,999998;" .. e .. ",N,999998"
    peer.receive("PARTY", a, header .. "999998:-:" .. rows)
    peer.join()
    assert.are.equal("1:join:" .. a .. ":999999:" .. a .. ":999998", sent[1])
    peer.receive("PARTY", a, header .. "999999:-:" .. rows:gsub("N,999998", "J,999999", 1))
    assert.is_true(peer.participates(b))
    peer.leave()
    assert.are.equal(1, #sent)
    assert.is_true(#sent[1] <= 255)
end)
