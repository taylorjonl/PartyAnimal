local newRoster = require("Roster")

local function sortedNames(presentation)
    local names = {}
    for index, name in ipairs(presentation.names) do
        names[index] = name
    end
    table.sort(names)
    return names
end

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
-- Then I see my name and Rowan's name
-- When I close the roster and Ash replaces Rowan
-- Then the roster stays closed
-- When I open it again
-- Then I see only my name and Ash's name, once each
it("Reopen the roster after a party change", function()
    local party = { "Vale", "Rowan" }
    local roster = newRoster(function() return party end)
    roster.open()
    assert.are.same({ "Rowan", "Vale" }, sortedNames(roster.presentation()))

    roster.close()
    party[2] = "Ash"
    assert.is_nil(roster.presentation())
    roster.open()
    assert.are.same({ "Ash", "Vale" }, sortedNames(roster.presentation()))
end)
