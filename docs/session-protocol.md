# Proposed party session protocol (v1)

**Status: proposed for review; only discovery is implemented.** Start invites the other party members to a session and makes the starter its leader. The leader publishes the answers. Accepting the prompt (even with the main view closed) and choosing Join later send exactly the same request. Neither action shows an accepted check until the leader confirms it.

## Who can send what?

Use the existing `PartyAnimal` addon prefix and `PARTY` channel. Everybody can hear each message. As in [the discovery adapter](../src/Game.lua), resolve the event sender to **one current party peer**; ignore self, unknown or ambiguous senders. Discovery's `1:ping` and `1:pong` remain separate: a green discovery light says nothing about participation. Opening the main view does not propose a session.

| Payload | Author and recipient | Effect |
|---|---|---|
| `1:state:<session>:<revision>:<phase>:<rows>` | The starter broadcasts; all current peers may read. The event sender is the leader of **this** session. | A complete snapshot: install it as a unit. A leader applies its own published state locally without waiting for an echo. |
| `1:join:<leader>:<session>:<ticket>` | Any invited or informed peer; only the named leader may act. | Change the sender's own row to joined. The first accepted join changes the proposal to active, keeping its session ID. |
| `1:decline:<leader>:<session>:<ticket>` | An invited peer; only the named leader may act. | Change the sender's waiting row to declined. The player can still Join while this session exists. |
| `1:leave:<leader>:<session>:<ticket>` | A joined peer; only the named leader may act. | Remove the sender from participation. Keep a blank row if they are still in the party. Leave does not mean decline. |

The starter is a participant throughout. Session leadership does not require or change WoW party leadership. There is no request field for “on behalf of”; an observer never updates a row on hearing someone else's request. Peers trust the session leader to report the choices it received. No message invokes a gameplay action.

## Reading and validating a snapshot

- **Identity.** Key the session by `(leader, session)`. For wire identities this draft proposes the unit's `UnitGUID`, read locally *after* resolving the sender. Match each wire ID by exact equality to a unique current party unit, including the player; never use a local party index, nickname or truncated ID. For this encoding allow 1–32 ASCII letters, digits or hyphens per ID. If IDs are unavailable, ambiguous or unencodable, do not start or apply a partial snapshot. This is a new client dependency; discovery only needs names.
- **Numbers.** Session IDs, revisions and tickets are decimal `1` through `999999`, without leading zeroes. The starter takes the next unused increasing session number each Start during this addon load. Revisions start at 1 and advance once per published change. Never wrap or reuse a number within its scope. This ordering does not establish freshness across a reload.
- **Rows.** Separate rows with `;`. Each is `<id>,<answer>,<ticket>`. Include one row per other party member at publication, at most four; the leader is implicit. Row order has no meaning. `W` = invited, awaiting reply (`ReadyCheck-Waiting`); `J` = joined (`ReadyCheck-Ready`); `D` = explicitly declined (`ReadyCheck-NotReady`); `N` = no outstanding invitation or participation (blank). The leader's own choice to start counts as joined on peers' lists. With no session, all response icons are blank. Discovery lights are independent.
- **Phases.** `P` = proposal, with no joined peer yet. `A` = active, with at least one joined peer under the proposed last-leave rule below. `E` = ended, with `-` instead of rows. Only the starter publishes these phases. A newcomer may first hear `A` at any revision; it need not reconstruct earlier messages. Learning state never sends a request.
- **Validate before changing anything.** Check prefix, channel, sender, grammar and byte bound. Require a complete match, recognized phase and answers, distinct nonleader rows, and tickets no greater than the revision. For a live snapshot require the listed identities to agree with the current party excluding its leader. Reject the whole malformed or mismatched message, retaining the last accepted state. A party event and a snapshot can arrive in different orders; the client check must establish whether the newcomer announcement arrives with a usable roster.
- **Ordering.** For a known session accept only a higher revision from its leader; a full snapshot may skip revisions. Keep the latest session number seen per leader during the party association and remember when a session ends: old snapshots cannot reopen it. An announcement for another session cannot replace an established active one. Reject requests for any session other than the leader's current live one.

**Why the ticket?** It is the revision at which this particular row was added or last changed. A request must echo the sender's current row ticket. On a legal change the leader advances the revision, sets that row's ticket to it, preserves the other tickets, and broadcasts the full result. Join is legal from `W`, `D` or `N`; decline only from `W`; leave only from `J`. Ignore stale tickets, duplicates and illegal transitions. A departed party member loses their row; if they return, they get a new ticket. This lets two players answer the same proposal independently while preventing an old decline from undoing a later join. Sending a request leaves the visible answer unchanged until a fresh snapshot confirms the new value and ticket.

**Wire size.** Use ASCII throughout, with no whitespace, newlines or trailing delimiters. The longest state header (`1:state:999999:999999:A:`) is 24 bytes. Four rows of at most 41 bytes plus three separators give **191 bytes** total. The longest request is **56 bytes**. Character and realm display names, including spaces or multibyte text, add zero wire bytes. Both maxima fit [discovery's 255-byte payload guard](../src/Discovery.lua); that guard is not a measurement of the client transport. Check actual GUID availability, spelling, length and consistency across clients, and delivery of a full five-person snapshot in WoW Forever before relying on this encoding.

## Worked exchanges

Vale (`Player-1-AA`) starts session 7 with Rowan (`Player-1-BB`) and Ash (`Player-1-CC`) in the party. These are illustrative wire IDs. Each payload below is one broadcast. Follow one session through all three exchanges.

### 1. Rowan declines, then joins later

| From | Payload | Result on delivery |
|---|---|---|
| Vale | `1:state:7:1:P:Player-1-BB,W,1;Player-1-CC,W,1` | From no session to a proposal. Rowan and Ash can answer a prompt with their main views closed. Both answers are waiting. |
| Rowan | `1:decline:Player-1-AA:7:1` | Vale can record Rowan's choice. Ash ignores the request; neither peer treats it as confirmation. |
| Vale | `1:state:7:2:P:Player-1-BB,D,2;Player-1-CC,W,1` | Vale and Ash now have a red X for Rowan. Rowan learns the decline was recorded and can choose Join later. Ash's silence remains waiting. |
| Rowan | `1:join:Player-1-AA:7:2` | Only Vale acts. Until the next snapshot reaches Ash, Rowan's red X stays visible there. |
| Vale | `1:state:7:3:A:Player-1-BB,J,3;Player-1-CC,W,1` | Session 7 is active. Rowan knows they joined; Ash sees Rowan's check and is still not a participant. Replaying revision 2 or the decline with ticket 1 changes nothing. |

### 2. Rowan leaves while Ash stays

| From | Payload | Result on delivery |
|---|---|---|
| Ash | `1:join:Player-1-AA:7:1` | Ash's own ticket is still 1. Only Vale acts; Rowan still sees Ash waiting. |
| Vale | `1:state:7:4:A:Player-1-BB,J,3;Player-1-CC,J,4` | Both peers are now confirmed participants. |
| Rowan | `1:leave:Player-1-AA:7:3` | Vale processes the leave. On Ash's client Rowan is still joined until confirmation arrives. |
| Vale | `1:state:7:5:A:Player-1-BB,N,5;Player-1-CC,J,4` | Rowan learns they left. Ash remains joined and sees a blank response for Rowan, who is still in the WoW party. |

### 3. Wren enters the WoW party

| From | Payload | Result on delivery |
|---|---|---|
| Vale | `1:state:7:6:A:Player-1-BB,N,5;Player-1-CC,J,4;Player-1-DD,N,6` | On seeing Wren in the party, Vale publishes current state. Wren learns about session 7, sees Ash joined and may choose Join. Rowan and Ash retain their answers; Wren is blank. |
| Wren | `1:join:Player-1-AA:7:6` | Only Vale acts. Wren is not yet confirmed on any receiving peer. |
| Vale | `1:state:7:7:A:Player-1-BB,N,5;Player-1-CC,J,4;Player-1-DD,J,7` | Wren learns they joined. Rowan and Ash see Wren's check. |

## Lifecycle choices for review

These proposed rules affect which messages are legal. They need agreement before implementation.

- **Two starters:** ignore a foreign proposal once active. For two overlapping pending proposals, the simplest safe outcome to present to players is to withdraw both and let one player start again. Delivery might let either leader accept a join before learning of the collision; how to guarantee a single winner under that ordering is still open. First message seen locally is not a party-wide tie-break.
- **Cancellation, silence and all declines:** propose keeping the proposal open until the starter explicitly ends it or leaves the party. A declined peer can then join later; silence changes no row. A leader cancellation/end would publish the next revision with phase `E` (for example `1:state:7:8:E:-` after the last example). Clear that session's rows on receipt; later requests for it have no effect.
- **Last joined peer leaves:** propose that the leader acknowledge by publishing `E` instead of an active snapshot with no joined peers. Apply the same rule when the last joined peer leaves the WoW party. Ending the session this way would require a fresh Start to invite again.
- **Leader leaves the party:** propose clearing the session as soon as local party membership shows its leader gone, even without an end broadcast. No successor is selected. Roster timing, message loss and reload can interrupt delivery; this draft specifies no timeout, automatic retry, transfer or reload recovery.
