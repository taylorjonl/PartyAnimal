# Working on PartyAnimal

- Verify API behavior in the WoW Forever client. Keep application state and transitions independent of UI frames; introduce narrow adapters only for dependencies the feature uses.
- Test frame-independent state transitions headlessly. Verify actual transport, rendering and secure-action behavior in game. Report which checks ran.
- Group related acceptance scenarios in `tests/acceptance/<path>_spec.lua`. Above each Lua acceptance test, write a `Scenario:` title and Given/When/Then comments describing the player-visible outcome. The Lua test executes the scenario; ordinary unit and integration tests need no scenario block.
- Keep each `Scenario:` title unique across the acceptance suite and identical to its `it` title. Run `python scripts/verify.py` to check the descriptions and run the tests.
- Treat incoming messages and shared profiles as untrusted data. Validate structure, parameters, sender and authority. Never execute received code or let a remote request trigger protected gameplay actions.
- Add general-purpose extension operations only for concrete use cases. Document and version public contracts, validate operations inside the addon, and avoid handing out mutable internal state.
- Document implemented behavior, not proposals. Build release artifacts from this repository alone.
