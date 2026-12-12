# Party session protocol (v1)

A session tracks which members of a party have chosen to participate. Only the party leader can start one, and only when there is no active session. The leader immediately becomes the first participant and coordinates all updates. One participant is enough to keep the session active.

This protocol runs only in [headless simulations](../tests/acceptance/session/lifecycle_spec.lua). It has no in-game controls, WoW message transport or public API. Discovery replies indicate addon presence, not participation.

## What confirms participation?

Each client keeps its own copy of the latest accepted session state, even if the player is not participating. A Join or Leave request concerns only its sender. The coordinator validates the request, applies the change locally and publishes a complete snapshot without waiting for an echo. The requester and each observer learn the result separately, when they receive a valid snapshot. Hearing a request is not confirmation.

Two numbers distinguish a new update from a replay:

- The **revision** starts at 1 and advances once per publication. A client can skip missed revisions because each snapshot describes the entire party.
- A member's **ticket** is the revision that added or last changed their row. A request must carry the sender's current ticket. Confirming one member's request does not invalidate another member's ticket.

## Messages

The simulation supplies a roster of two to five distinct character GUIDs, including the local player and the current leader. It delivers the channel and sender GUID separately from the payload. Receivers accept messages only on `PARTY` and only from another current party member.

`K` stands for `<creator GUID>:<session number>`. The creator uses increasing session numbers. GUIDs are 1–32 ASCII letters, digits or hyphens. Counters run from 1 to 999999 in decimal, without leading zeroes or wraparound. Payloads use ASCII with no whitespace or trailing separators and must fit within 255 bytes.

| Payload | Sender and effect |
|---|---|
| `1:state:K:<revision>:-:<rows>` | The coordinator publishes a snapshot. Revision 1 starts the session with everyone else outside. The `-` field is mandatory and is the only supported ballot value. |
| `1:join:K:<coordinator GUID>:<ticket>` | A nonparticipant asks to join. Only the addressed coordinator can change the sender's row from `N` to `J`. |
| `1:leave:K:<coordinator GUID>:<ticket>` | A participant other than the coordinator asks to leave. Only the addressed coordinator can change the sender's row from `J` to `N`. |
| `1:end:K:<revision>` | The coordinator leaves as the last participant and publishes the next revision instead of a snapshot. |

The sender of `state` is the participating coordinator, so there is no row for that GUID. Separate rows with `;`. Each row is `<GUID>,<status>,<ticket>`, where `J` means joined and `N` means outside. Include every other current party member exactly once. A ticket cannot exceed the snapshot revision. Only new `N` rows can share a ticket; each Join or Leave gets its own revision.

## Worked exchange

Vale (`Player-1-AA`) leads a party with Rowan (`Player-1-BB`) and Ash (`Player-1-CC`). Each line is one simulated broadcast.

| From | Payload | Effect on delivery |
|---|---|---|
| Vale | `1:state:Player-1-AA:1:1:-:Player-1-BB,N,1;Player-1-CC,N,1` | Rowan and Ash learn that Vale alone participates. |
| Rowan | `1:join:Player-1-AA:1:Player-1-AA:1` | Vale accepts Rowan's request. In Ash's copy, Vale is still the only participant. |
| Vale | `1:state:Player-1-AA:1:2:-:Player-1-BB,J,2;Player-1-CC,N,1` | If Rowan receives this first, Rowan knows they joined while Ash still has revision 1. Replaying the request with ticket 1 does nothing. |
| Rowan | `1:leave:Player-1-AA:1:Player-1-AA:2` | Vale accepts. Rowan's own copy still lists both Vale and Rowan as participants. |
| Vale | `1:state:Player-1-AA:1:3:-:Player-1-BB,N,3;Player-1-CC,N,1` | Rowan is out. Vale keeps the session active. Ash can go directly from revision 1 to 3. |
| Vale | `1:state:Player-1-AA:1:4:-:Player-1-BB,N,3;Player-1-CC,N,1;Player-1-DD,N,4` | Wren (`Player-1-DD`) entered the party. Wren learns the session without joining and can request Join with ticket 4. |
| Vale | `1:end:Player-1-AA:1:5` | Vale leaves as the only participant. Each recipient clears the session. |

## Accepting updates and handling departures

- **First snapshot:** A client can learn a session at revision 1 or later. The sender must be both the current party leader and the creator, and the receiver's own row must be `N`.
- **Active session:** Only a newer publication from the known coordinator for the same key can advance the session. The receiver checks the entire snapshot against the current roster and known tickets before adopting it. An `end` at the very next revision is invalid if another participant remains in the receiver's copy. After a revision gap, a missed snapshot may have confirmed their departure.
- **Roster changes:** Clients discard departed members' rows. The coordinator publishes a new snapshot with fresh `N` rows for newcomers and returning members. Reordering the roster does not affect membership or tickets.
- **Coordinator departure:** The coordinator cannot voluntarily leave while others participate. If the coordinator disappears from the roster while participants remain, clients retain those participants but stop processing session messages. There is no coordinator transfer, recovery or cancellation.

### Can a session be learned again?

**Going solo clears the local session, but the party may continue.** Suppose Rowan leaves the party while Vale still coordinates. On returning, Rowan can learn the same session if the snapshot passes the first snapshot checks and Rowan's `N` ticket exceeds the last revision Rowan saw before leaving. A newer snapshot with an old ticket is not enough. Rowan must request Join again to participate. This return rule does not apply to the coordinator or to anyone who already saw the coordinator depart.

**A valid `end` is final.** For an active session, either accepting `end` or seeing the roster lose all participants closes the session. The client rejects further announcements for that session number and earlier ones from the same creator.

**End can arrive before Start.** When a client has no active session, it accepts `end` only from the current party leader named as creator, at revision 2 or later. For a session the client left and could otherwise learn again, the revision must also exceed the last revision seen before leaving. This `end` blocks only the exact creator and session number. For example, if Rowan receives Vale's `end` for session 7 before any snapshot, a late Start for session 7 cannot reopen it. That `end` alone does not block session 6 or 8.
