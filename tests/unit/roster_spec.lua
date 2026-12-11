local newRoster = require("Roster")

it("keeps the presented membership until the roster is opened again", function()
    local party = { "Vale", "Rowan" }
    local roster = newRoster(function() return party end)
    roster.open()
    table.remove(party)
    assert.are.same({ "Rowan" }, roster.presentation().names)
    roster.close()
    assert.is_nil(roster.presentation())
end)

it("keeps presentations independent across two roster instances", function()
    local firstParty = { "Vale", "Rowan" }
    local first = newRoster(function() return firstParty end)
    local second = newRoster(function() return { "Ash", "Finch" } end)
    first.open()
    second.open()
    local secondNames = { unpack(second.presentation().names) }
    first.close()
    assert.is_not_nil(second.presentation())

    firstParty = {}
    first.open()
    assert.are.equal("You are not in a party.", first.presentation().message)
    assert.are.same(secondNames, second.presentation().names)
end)
