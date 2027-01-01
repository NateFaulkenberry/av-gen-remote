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
| `Pairing` | the steps of §4.4 as explicit states |
| `KeyVault` | login key and Face ID key. Secure Enclave on a device; software keys compiled for the simulator only |
| `MacStore` | paired Macs in the Keychain, this device only. Never the code's secret |
| `MacState` | the joined JSON as typed values. The only place with field names |
| `AppModel` (`@Observable`) | what the screens read, and what they may offer |

**Connection state** is one enum: no Mac, connecting, live, busy, lost (since when), closed by the Mac (why). A screen can't show a value as live in any other state than `live`: values reach it together with that state.

**Commands** go through one door. It adds the id, `seen` and `ttl`, waits for `done` or `no`, and repeats only as §7.1 allows. A slider limits itself to 30 a second.

**Errors:** every `why` of §8 is a case of one enum, with one table from case to what the screen does. An unknown `why` shows the Mac's `say`.

**Injected:** clock, connection maker, browser, key vault, store. So every rule about time is tested without waiting.

**Logging:** message kinds and reasons only. Keys, secrets, proofs and signatures can't be logged: their types print as "hidden".
