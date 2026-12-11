# Discovery scenarios

[Source spec](../../../tests/acceptance/roster/discovery_spec.lua)

## Discover a peer whose roster stays closed

- Given Vale and Rowan have their rosters closed and their party member Ash does not reply
- When Vale opens the roster
- Then only Rowan and Ash appear, each with a gray light
- When Rowan's addon receives the request and its reply reaches Vale
- Then Rowan's light turns green in Vale's still-open roster
- And Rowan's roster stays closed and Ash's light stays gray
