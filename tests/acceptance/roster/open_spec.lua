local newRoster = require("Roster")

-- Scenario: Open the roster while solo
-- Given I am not in a party
-- When I open the roster
-- Then I see "You are not in a party."
it("Open the roster while solo", function()
    local roster = newRoster(function() return {} end)
    assert.is_nil(roster.presentation())
    roster.open()
    assert.are.same({ message = "You are not in a party." }, roster.presentation())
end)

-- Scenario: Reopen the roster after a party change
-- Given I am in a party with Rowan
-- When I open the roster
-- Then I see only Rowan's name
-- When I close the roster and Ash replaces Rowan
-- Then the roster stays closed
-- When I open it again
-- Then I see only Ash's name
it("Reopen the roster after a party change", function()
    local party = { "Vale", "Rowan" }
    local roster = newRoster(function() return party end)
    roster.open()
    assert.are.same({ "Rowan" }, roster.presentation().names)

    roster.close()
    party[2] = "Ash"
    assert.is_nil(roster.presentation())
    roster.open()
    assert.are.same({ "Ash" }, roster.presentation().names)
end)
