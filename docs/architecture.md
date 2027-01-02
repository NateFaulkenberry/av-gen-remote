# Architecture (proposed)

One app for iPhone and iPad. Three layers, each knowing only the one below it.

```
App (SwiftUI, main actor)      screens, parts, adaptive layout
  └─ RemoteCore (package)      Mac store, pairing, session, commands, typed state
       └─ RemoteContract       the kit's library: bytes, code, joining. Unchanged
```

| Piece | What it does |
|---|---|
| `MacConnection` | one `NWConnection`: TLS 1.3, fingerprint, WebSocket, session value. Gives a stream of events. Nothing is sent before the fingerprint matched |
| `MacSession` (actor) | login, resume, ping, silence, commands and their answers, joined state |
| `Reconnector` | the places to try, in the handoff's order, with its waits |
| `Handshake` | pairing and login (§4.4, §4.5) over all addresses at the same time |
| `BonjourFinder` | finds a paired Mac by its id while the stored addresses are tried, for at most 5 s. What it finds is a hint: the fingerprint decides, and a wrong one at a found address is ignored |
| `DeviceKeys` (app) | login key and Face ID key (on a device with Touch ID, that guards it). Secure Enclave on a device; software keys compiled for the simulator only |
| `DeviceFace` (app), `FaceSigner` | one look at the person's face, or one touch of a finger, then one signature with the Face ID key. What went wrong with the look and what is wrong with the key are told apart |
| `Writing`, `Conversation` | writing to the orchestrator: unlock, send, answer, lock. A text stays in the field until the Mac has it |
| `Door`, `Letter` | messages of other programs: read one, approve it with the hash of the text that was shown, decline, block. It can be approved only after its end was on the screen |
| `KeychainVault` | name of the device and paired Macs in the Keychain, this device only. Never the code's secret. iOS keeps it when the app is deleted |
| `MacsModel` (`@Observable`) | from "No Mac yet" to an open connection: which page is shown, and why |
| `Failure` | the table of §2.3: mark, sentence and button for each failure |
| `ReadOut`, `Transport` | the joined JSON as typed values for the Show page, and where the song is now. What the Mac didn't say is nil |
| `ShowCheck` | the Mac's look before a show as typed values: what is ready, the ticket, whether it can be saved. `MacsModel.showStart` holds it while the sheet is open and looks again before the ticket ends |
| `Control` | one of the project's controls. A kind that isn't known, or a slider without a range, is left out |
| `Desk` | the commands on their way. It keeps the finger's value on the screen until the Mac's state has it (`done.seq`), sends at most 30 slider moves a second (10 over Bluetooth, the newest only), and knows which buttons are down |
| `Pulse` | pings, silence, busy, and the Mac's clock |
| `Needle` | how a meter moves |
| `AppModel` (`@Observable`) | what the screens read, and what they may offer |

**Connection state** is one enum: no Mac, connecting, live, busy, lost (since when), closed by the Mac (why). A screen can't show a value as live in any other state than `live`: values reach it together with that state.

**Commands** go through one door. It adds the id, `seen` and `ttl`, waits for `done` or `no`, and repeats only as §7.1 allows. A slider limits itself to 30 a second.

**Errors:** every `why` of §8 is a case of one enum, with one table from case to what the screen does. An unknown `why` shows the Mac's `say`.

**Injected:** clock, connection maker, browser, key vault, store. So every rule about time is tested without waiting.

**Logging:** message kinds and reasons only. Keys, secrets, proofs and signatures can't be logged: their types print as "hidden".
