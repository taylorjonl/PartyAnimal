# Open scenarios

[Source spec](../../../tests/acceptance/roster/open_spec.lua)

## Open the roster while solo

- Given I am not in a party
- When I open the roster
- Then I see "You are not in a party."

## Reopen the roster after a party change

- Given I am in a party with Rowan
- When I open the roster
- Then I see my name and Rowan's name
- When I close the roster and Ash replaces Rowan
- Then the roster stays closed
- When I open it again
- Then I see only my name and Ash's name, once each
