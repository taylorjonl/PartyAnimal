# Working on PartyAnimal

- Verify API behavior in the WoW Forever client. Keep application state and transitions independent of UI frames; introduce narrow adapters only for dependencies the feature uses.
- Test frame-independent state transitions headlessly. Verify actual transport, rendering and secure-action behavior in game. Report which checks ran.
- Treat incoming messages and shared profiles as untrusted data. Validate structure, parameters, sender and authority. Never execute received code or let a remote request trigger protected gameplay actions.
- Add general-purpose extension operations only for concrete use cases. Document and version public contracts, validate operations inside the addon, and avoid handing out mutable internal state.
- Keep documentation accurate about implemented versus planned behavior. Build release artifacts from this repository alone.
